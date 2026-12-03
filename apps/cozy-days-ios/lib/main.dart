// Cozy Days iOS shell (Claude, 2026-11-28): runs the web game from the app bundle in a WKWebView.
// assets/www is filled at build time by prepare_assets.sh (web build of apps/cozy-days, runtime files only).
// A loopback HTTP server on a fixed port serves the files: ES modules need an http origin, and a fixed port keeps
// the same origin across launches so the game's localStorage save survives.
import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:share_plus/share_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

const int _port = 47321;
// Store products created in App Store Connect (all consumable). Anything else is refused.
const Set<String> _productIds = {'cozy.toolbox.welcome', 'cozy.toolbox.helpers', 'cozy.space.bundle', 'cozy.energy.refill'};
const String _appStoreId = '6840346021';
// TapTap international Android build (taptap.io): flutter build apk --dart-define=COZY_STORE=tapio
// --dart-define=TAPIO_CLIENT_ID=... --dart-define=TAPIO_CLIENT_TOKEN=... (CI, .github/workflows/build-cozy-tapio.yml).
// Purchases then go through TapTap Payments (android/app/src/tapio/java/.../TapIapBridge.java) instead of the platform store.
const String _store = String.fromEnvironment('COZY_STORE');
const String _tapClientId = String.fromEnvironment('TAPIO_CLIENT_ID');
const String _tapClientToken = String.fromEnvironment('TAPIO_CLIENT_TOKEN');
const bool _tapio = _store == 'tapio';
// ?shell=app hides web-preview-only controls (the level sandbox) in the game.
final Uri _home = Uri.parse('http://127.0.0.1:$_port/index.html?shell=app');
// App feel inside WKWebView: no long-press callout or text selection, no pinch zoom of the whole page.
const String _appFeel = '''
(() => {
  if (document.getElementById('app-shell-style')) return;
  const s = document.createElement('style');
  s.id = 'app-shell-style';
  s.textContent = 'html,body{-webkit-touch-callout:none;-webkit-user-select:none;user-select:none;-webkit-text-size-adjust:100%}input,select,textarea{-webkit-user-select:auto;user-select:auto}';
  document.head.append(s);
  const v = document.querySelector('meta[name=viewport]');
  if (v) v.content = 'width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover';
})();
''';
const Color _paper = Color(0xFFF6E7C8);
const Map<String, String> _types = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'mjs': 'text/javascript; charset=utf-8',
  'css': 'text/css; charset=utf-8',
  'json': 'application/json; charset=utf-8',
  'svg': 'image/svg+xml',
  'webp': 'image/webp',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'wasm': 'application/wasm',
  'txt': 'text/plain; charset=utf-8',
  'woff2': 'font/woff2',
  'mp3': 'audio/mpeg',
  'ogg': 'audio/ogg',
  'wav': 'audio/wav',
};

class _LocalServer {
  static HttpServer? _server;

  // Retries a few times: the port must stay fixed (it is part of the save's origin).
  static Future<bool> start() async {
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        await _server?.close(force: true);
        _server = await HttpServer.bind(InternetAddress.loopbackIPv4, _port, shared: true);
        _server!.listen(_handle);
        return true;
      } catch (_) {
        _server = null;
        await Future<void>.delayed(Duration(milliseconds: 200 * (attempt + 1)));
      }
    }
    return false;
  }

  static Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    try {
      var path = Uri.decodeComponent(request.uri.path);
      if (path == '/' || path.isEmpty) path = '/index.html';
      if (path.contains('..')) {
        response.statusCode = HttpStatus.forbidden;
      } else {
        final data = await rootBundle.load('assets/www$path');
        final ext = path.split('.').last.toLowerCase();
        response.headers.set(HttpHeaders.contentTypeHeader, _types[ext] ?? 'application/octet-stream');
        response.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
        response.add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      }
    } catch (_) {
      response.statusCode = HttpStatus.notFound;
    }
    await response.close();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final ok = await _LocalServer.start();
  runApp(ok ? const CozyDaysApp() : const _StartFailed());
}

class CozyDaysApp extends StatefulWidget {
  const CozyDaysApp({super.key});

  @override
  State<CozyDaysApp> createState() => _CozyDaysAppState();
}

class _CozyDaysAppState extends State<CozyDaysApp> with WidgetsBindingObserver {
  late final WebViewController _controller;
  static const _gameCenter=MethodChannel('com.laura.cozydays/game-center');
  bool _rankingBusy=false;

  // ---- Store, review prompt and share sheet (C-19). Messages: {id, action, ...} on CozyNative;
  // replies: 'cozy-native-result' {id, ok, code?, data?}; finished purchases: 'cozy-native-purchase'.
  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  final Map<String, ProductDetails> _products = {};
  // Paid, waiting for the game to grant the items; finished only after the game confirms.
  final Map<String, PurchaseDetails> _undelivered = {};
  String? _buyRequest;
  bool _gameReady = false;
  // TapTap Payments (taptap.io build): paid orders waiting for the game, orderId -> purchaseToken.
  static const _tapIap = MethodChannel('com.laura.cozydays/tapiap');
  final Map<String, String> _tapUndelivered = {};
  final Map<String, String> _tapProductOf = {};
  bool _tapReady = false;

  Future<bool> _tapInit() async {
    if (_tapReady) return true;
    try { _tapReady = await _tapIap.invokeMethod<bool>('init', {'clientId': _tapClientId, 'clientToken': _tapClientToken}) ?? false; } catch (_) { _tapReady = false; }
    return _tapReady;
  }

  Future<void> _announceTap(String productId, String orderId) async {
    if (!mounted || !_gameReady || orderId.isEmpty) return;
    try {
      await _controller.runJavaScript(
        "window.dispatchEvent(new CustomEvent('cozy-native-purchase',{detail:${jsonEncode({'productId': productId, 'transactionId': orderId})}}));",
      );
    } catch (_) {}
  }

  // TapIapBridge -> Dart: {state, productId?, orderId?, purchaseToken?}
  Future<dynamic> _onTapCall(MethodCall call) async {
    if (call.method != 'purchase') return null;
    final m = Map<String, dynamic>.from(call.arguments as Map);
    final request = _buyRequest;
    switch (m['state']) {
      case 'purchased':
        final productId = '${m['productId'] ?? ''}', orderId = '${m['orderId'] ?? ''}', token = '${m['purchaseToken'] ?? ''}';
        if (orderId.isEmpty || !_productIds.contains(productId)) break;
        _tapUndelivered[orderId] = token; _tapProductOf[orderId] = productId;
        await _announceTap(productId, orderId);
        if (request != null) { _buyRequest = null; await _nativeReply(request, true); }
        break;
      case 'pending':
        if (request != null) { _buyRequest = null; await _nativeReply(request, false, code: 'pending'); }
        break;
      case 'cancelled':
        if (request != null) { _buyRequest = null; await _nativeReply(request, false, code: 'cancelled'); }
        break;
      default:
        if (request != null) { _buyRequest = null; await _nativeReply(request, false, code: 'failed'); }
    }
    return null;
  }

  Future<bool> _tapNative(String id, Map<String, dynamic> request) async {
    switch (request['action']) {
      case 'products':
        _gameReady = true;
        if (!await _tapInit()) { await _nativeReply(id, false, code: 'storeUnavailable'); return true; }
        final list = await _tapIap.invokeListMethod<dynamic>('products', {'ids': _productIds.toList()}) ?? const [];
        final data = [for (final p in list) {'id': '${(p as Map)['id']}', 'price': '${p['price'] ?? ''}'}];
        await _nativeReply(id, true, data: data);
        // Paid earlier but not granted yet (TapTap refunds unfinished orders after 3 days).
        for (final e in _tapUndelivered.entries.toList()) { await _announceTap(_tapProductOf[e.key] ?? '', e.key); }
        unawaited(_tapIap.invokeMethod('unfinished').catchError((Object _) => null));
        return true;
      case 'buy':
        if (!await _tapInit()) { await _nativeReply(id, false, code: 'storeUnavailable'); return true; }
        if (_buyRequest != null) { await _nativeReply(id, false, code: 'busy'); return true; }
        _buyRequest = id;
        try {
          await _tapIap.invokeMethod('buy', {'id': request['productId']});
        } catch (_) {
          if (_buyRequest == id) { _buyRequest = null; await _nativeReply(id, false, code: 'failed'); }
        }
        return true;
      case 'finish':
        final orderId = '${request['transactionId'] ?? ''}';
        final token = _tapUndelivered.remove(orderId);
        _tapProductOf.remove(orderId);
        if (token != null) { try { await _tapIap.invokeMethod('finish', {'orderId': orderId, 'purchaseToken': token}); } catch (_) {} }
        await _nativeReply(id, true);
        return true;
    }
    return false;
  }

  Future<void> _nativeReply(String id, bool ok, {String code = 'ok', Object? data}) async {
    if (!mounted) return;
    try {
      await _controller.runJavaScript(
        "window.dispatchEvent(new CustomEvent('cozy-native-result',{detail:${jsonEncode({'id': id, 'ok': ok, 'code': code, 'data': data})}}));",
      );
    } catch (_) {}
  }

  Future<void> _announcePurchase(PurchaseDetails purchase) async {
    final transactionId = purchase.purchaseID;
    if (!mounted || !_gameReady || transactionId == null || transactionId.isEmpty) return;
    try {
      await _controller.runJavaScript(
        "window.dispatchEvent(new CustomEvent('cozy-native-purchase',{detail:${jsonEncode({'productId': purchase.productID, 'transactionId': transactionId})}}));",
      );
    } catch (_) {}
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      final request = _buyRequest;
      switch (purchase.status) {
        case PurchaseStatus.pending:
          if (request != null) { _buyRequest = null; await _nativeReply(request, false, code: 'pending'); }
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          final transactionId = purchase.purchaseID;
          if (transactionId == null || transactionId.isEmpty || !_productIds.contains(purchase.productID)) {
            if (purchase.pendingCompletePurchase) await _iap.completePurchase(purchase);
            break;
          }
          _undelivered[transactionId] = purchase;
          await _announcePurchase(purchase);
          if (request != null) { _buyRequest = null; await _nativeReply(request, true); }
          break;
        case PurchaseStatus.canceled:
          if (purchase.pendingCompletePurchase) await _iap.completePurchase(purchase);
          if (request != null) { _buyRequest = null; await _nativeReply(request, false, code: 'cancelled'); }
          break;
        case PurchaseStatus.error:
          if (purchase.pendingCompletePurchase) await _iap.completePurchase(purchase);
          if (request != null) { _buyRequest = null; await _nativeReply(request, false, code: 'failed'); }
          break;
      }
    }
  }

  Future<void> _handleNative(JavaScriptMessage message) async {
    String? id;
    try {
      final request = jsonDecode(message.message) as Map<String, dynamic>;
      id = request['id'] as String?;
      if (id == null || id.length > 32) return;
      if (_tapio && await _tapNative(id, request)) return;
      switch (request['action']) {
        case 'products':
          _gameReady = true;
          if (!await _iap.isAvailable()) { await _nativeReply(id, false, code: 'storeUnavailable'); break; }
          final response = await _iap.queryProductDetails(_productIds);
          for (final product in response.productDetails) { _products[product.id] = product; }
          await _nativeReply(id, true, data: [for (final product in response.productDetails) {'id': product.id, 'price': product.price}]);
          // Purchases that were paid earlier but not yet granted by the game.
          for (final purchase in _undelivered.values.toList()) { await _announcePurchase(purchase); }
          break;
        case 'buy':
          final product = _products[request['productId']];
          if (product == null) { await _nativeReply(id, false, code: 'unknownProduct'); break; }
          if (_buyRequest != null) { await _nativeReply(id, false, code: 'busy'); break; }
          _buyRequest = id;
          try {
            final started = await _iap.buyConsumable(purchaseParam: PurchaseParam(productDetails: product));
            if (!started && _buyRequest == id) { _buyRequest = null; await _nativeReply(id, false, code: 'failed'); }
          } catch (_) {
            if (_buyRequest == id) { _buyRequest = null; await _nativeReply(id, false, code: 'failed'); }
          }
          break;
        case 'finish':
          final purchase = _undelivered.remove(request['transactionId']);
          if (purchase != null && purchase.pendingCompletePurchase) await _iap.completePurchase(purchase);
          await _nativeReply(id, true);
          break;
        case 'review':
          final review = InAppReview.instance;
          if (await review.isAvailable()) await review.requestReview();
          await _nativeReply(id, true);
          break;
        case 'storePage':
          await InAppReview.instance.openStoreListing(appStoreId: _appStoreId);
          await _nativeReply(id, true);
          break;
        case 'share':
          final text = request['text'];
          if (text is! String || text.isEmpty || text.length > 600) { await _nativeReply(id, false, code: 'invalid'); break; }
          await Share.share(text);
          await _nativeReply(id, true);
          break;
        default:
          await _nativeReply(id, false, code: 'unknownAction');
      }
    } catch (_) {
      if (id != null) {
        if (_buyRequest == id) _buyRequest = null;
        await _nativeReply(id, false, code: 'failed');
      }
    }
  }

  Future<void> _handleGameCenter(JavaScriptMessage message) async {
    String? id;
    try {
      final request=jsonDecode(message.message) as Map<String,dynamic>;
      id=request['id'] as String?;
      final score=request['score'];
      if(id==null || id.length>32 || request['action']!='open' || score is! int || score<0 || score>480) return;
      if(_rankingBusy) { await _rankingReply(id,false,'busy'); return; }
      _rankingBusy=true;
      try {
        await _gameCenter.invokeMethod<void>('open',{'score':score});
        await _rankingReply(id,true,'ok');
      } on PlatformException catch(error) {
        await _rankingReply(id,false,error.code);
      } finally { _rankingBusy=false; }
    } catch (_) { if(id!=null) await _rankingReply(id,false,'unavailable'); }
  }

  Future<void> _rankingReply(String id,bool ok,String code) async {
    if(!mounted) return;
    try {
      await _controller.runJavaScript(
        "window.dispatchEvent(new CustomEvent('cozy-game-center-result',{detail:${jsonEncode({'id':id,'ok':ok,'code':code})}}));",
      );
    } catch (_) { /* A navigation must not break the native shell. */ }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_tapio) {
      _tapIap.setMethodCallHandler(_onTapCall);
    } else {
      _purchaseSub = _iap.purchaseStream.listen(_onPurchases, onError: (Object _) {});
    }
    final params = WebKitWebViewControllerCreationParams(
      allowsInlineMediaPlayback: true,
      mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
    );
    _controller = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('CozyGameCenter',onMessageReceived:_handleGameCenter)
      ..addJavaScriptChannel('CozyNative', onMessageReceived: _handleNative)
      ..setBackgroundColor(_paper)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest:(request) {
          final uri=Uri.tryParse(request.url);
          return uri?.scheme=='http' && uri?.host=='127.0.0.1' && uri?.port==_port
            ? NavigationDecision.navigate : NavigationDecision.prevent;
        },
        // A reload starts a new page: wait for it to ask for products before re-sending purchases.
        onPageStarted: (_) { _gameReady = false; },
        onPageFinished: (_) => _controller.runJavaScript(_appFeel),
        onWebResourceError: (error) {
          // iOS may kill the WebContent process in the background (WebGL + many images); reload instead of a white page.
          if (error.errorType == WebResourceErrorType.webContentProcessTerminated) _controller.reload();
        },
      ))
      ..loadRequest(_home);
    final platform = _controller.platform;
    if (platform is WebKitWebViewController) {
      platform.setAllowsBackForwardNavigationGestures(false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // iOS may reclaim the listening socket while the app is in the background; bind again on return.
    if (state == AppLifecycleState.resumed) {
      // TapTap: re-deliver paid orders that were not finished (checkout in another app, killed mid-purchase).
      if (_tapio && _tapReady) unawaited(_tapIap.invokeMethod('unfinished').catchError((Object _) => null));
      // WebKit does not always dispatch a visibility change after an audio interruption.
      unawaited(_controller.runJavaScript(
        "window.dispatchEvent(new Event('cozy-resume'));",
      ).catchError((Object _) {}));
      unawaited(_LocalServer.start().then((ok) {
        if (!ok) debugPrint('Cozy Days: local server could not rebind on port $_port');
      }));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _purchaseSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cozy Days',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: _paper,
        body: SafeArea(child: WebViewWidget(controller: _controller)),
      ),
    );
  }
}

// Shown only if the loopback port stays unavailable after retries.
class _StartFailed extends StatelessWidget {
  const _StartFailed();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: _paper,
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              'Cozy Days could not start. Please close the app and open it again.\n\nCozy Days 无法启动，请关闭后重新打开。',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
