// Spin Mower iOS shell: runs the web game (one self-contained index.html) from the app bundle in a WKWebView.
// A loopback HTTP server on a fixed port serves it, so the origin (and the localStorage save) is the same on every launch.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'play_orders.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

const int _port = 47331;
// Store products created in App Store Connect. Anything else is refused.
const String _pid = 'com.laura.spinmower.';
const Set<String> _consumableIds = {'${_pid}coins1', '${_pid}coins2', '${_pid}coins3', '${_pid}revive5', '${_pid}revive20', '${_pid}starter', '${_pid}books3', '${_pid}books10', '${_pid}xbooks5', '${_pid}xbooks20'};
const Set<String> _productIds = {'${_pid}hero.baby', '${_pid}hero.earl', '${_pid}hero.santa', '${_pid}hero.all', ..._consumableIds};
final Uri _home = Uri.parse('http://127.0.0.1:$_port/index.html?shell=app');
// App feel inside WKWebView: no long-press callout or text selection, no pinch zoom of the whole page.
const String _appFeel = """
(() => {
  if (document.getElementById('app-shell-style')) return;
  const s = document.createElement('style');
  s.id = 'app-shell-style';
  s.textContent = 'html,body{-webkit-touch-callout:none;-webkit-user-select:none;user-select:none;-webkit-text-size-adjust:100%;overscroll-behavior:none}';
  document.head.append(s);
})();
""";
const Color _night = Color(0xFF0A0E26);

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
      if (path != '/index.html') {
        response.statusCode = HttpStatus.notFound;
      } else {
        final data = await rootBundle.load('assets/www/index.html');
        response.headers.set(HttpHeaders.contentTypeHeader, 'text/html; charset=utf-8');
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
  // Landscape only; hide the status bar and let iOS auto-hide the home indicator so it does not sit on the game's buttons.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final ok = Platform.isAndroid || await _LocalServer.start();
  runApp(ok ? const SpinMowerApp() : const _StartFailed());
}

class SpinMowerApp extends StatefulWidget {
  const SpinMowerApp({super.key});

  @override
  State<SpinMowerApp> createState() => _SpinMowerAppState();
}

class _SpinMowerAppState extends State<SpinMowerApp> with WidgetsBindingObserver {
  late final WebViewController _controller;

  // ---- Store bridge. Messages from the game: {id, action, ...} on SpinNative.
  // Replies: 'spin-native-result' {id, ok, code?, data?}; paid or restored purchases: 'spin-native-purchase'.
  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  final Map<String, ProductDetails> _products = {};
  // Paid, waiting for the game to grant the content; finished only after the game confirms.
  final Map<String, PurchaseDetails> _undelivered = {};
  String? _buyRequest;
  bool _gameReady = false;
  // Start-up watchdog: the game sends 'products' once it has booted. Until then a loading cover is shown;
  // if it never arrives (page failed to load, server raced, WebContent died) the page is reloaded.
  bool _shown = false;
  bool _failed = false;
  int _tries = 0;
  bool _recovering = false;
  Timer? _watch;

  void _load() {
    _gameReady = false;
    _watch?.cancel();
    _watch = Timer(Duration(seconds: Platform.isAndroid ? 90 : 25), () { if (!_shown) unawaited(_recover()); });
    if (Platform.isAndroid) {
      _controller.loadFlutterAsset('assets/www/index.html');
    } else {
      _controller.loadRequest(_home);
    }
  }

  static Future<void> _ensureServer() async {
    if (Platform.isAndroid) return;
    try {
      final socket = await Socket.connect(InternetAddress.loopbackIPv4, _port, timeout: const Duration(seconds: 1));
      socket.destroy();
    } catch (_) {
      await _LocalServer.start();
    }
  }

  Future<void> _recover() async {
    if (_recovering || !mounted) return;
    _recovering = true;
    try {
      if (_tries >= 3) { setState(() => _failed = true); return; }
      _tries++;
      setState(() { _shown = false; _failed = false; });
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await _ensureServer();
      _load();
    } finally {
      _recovering = false;
    }
  }

  // Back from the background: make sure the server still answers and the page is still alive.
  Future<void> _checkAlive() async {
    await _ensureServer();
    try {
      await _controller.runJavaScriptReturningResult('1').timeout(const Duration(seconds: 3));
    } catch (_) {
      _tries = 0;
      await _recover();
      return;
    }
    // Restart the game's Web Audio after the native audio session is active again (no tap needed).
    await Future<void>.delayed(const Duration(milliseconds: 350));
    try {
      await _controller.runJavaScript('try{AU.init()}catch(e){}');
    } catch (_) {}
  }

  Future<void> _nativeReply(String id, bool ok, {String code = 'ok', Object? data}) async {
    if (!mounted) return;
    try {
      await _controller.runJavaScript(
        "window.dispatchEvent(new CustomEvent('spin-native-result',{detail:${jsonEncode({'id': id, 'ok': ok, 'code': code, 'data': data})}}));",
      );
    } catch (_) {}
  }

  Future<void> _announcePurchase(PurchaseDetails purchase) async {
    final transactionId = Platform.isAndroid
        ? purchase.verificationData.serverVerificationData
        : purchase.purchaseID;
    if (!mounted || !_gameReady || transactionId == null || transactionId.isEmpty) return;
    try {
      await _controller.runJavaScript(
        "window.dispatchEvent(new CustomEvent('spin-native-purchase',{detail:${jsonEncode({'productId': purchase.productID, 'transactionId': transactionId})}}));",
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
          final transactionId = Platform.isAndroid
        ? purchase.verificationData.serverVerificationData
        : purchase.purchaseID;
          if (transactionId == null || transactionId.isEmpty || !_productIds.contains(purchase.productID)) {
            if (purchase.pendingCompletePurchase) await _iap.completePurchase(purchase);
            break;
          }
          _undelivered[transactionId] = purchase;
          await _announcePurchase(purchase);
          if (request != null && purchase.status == PurchaseStatus.purchased) { _buyRequest = null; await _nativeReply(request, true); }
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
      switch (request['action']) {
        case 'products':
          _gameReady = true;
          _watch?.cancel();
          if (!_shown && mounted) setState(() { _shown = true; _failed = false; _tries = 0; });
          if (!await _iap.isAvailable()) { await _nativeReply(id, false, code: 'storeUnavailable'); break; }
          if (Platform.isAndroid && _products.isEmpty) await _iap.restorePurchases();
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
            final param = PurchaseParam(productDetails: product);
            final started = _consumableIds.contains(product.id)
                ? await _iap.buyConsumable(purchaseParam: param, autoConsume: !Platform.isAndroid)
                : await _iap.buyNonConsumable(purchaseParam: param);
            if (!started && _buyRequest == id) { _buyRequest = null; await _nativeReply(id, false, code: 'failed'); }
          } catch (_) {
            if (_buyRequest == id) { _buyRequest = null; await _nativeReply(id, false, code: 'failed'); }
          }
          break;
        case 'finish':
          final key = request['transactionId'];
          final purchase = _undelivered[key];
          if (purchase != null) {
            await finishDelivered(purchase, consumable: _consumableIds.contains(purchase.productID));
            _undelivered.remove(key);
          }
          await _nativeReply(id, true);
          break;
        case 'restore':
          if (!await _iap.isAvailable()) { await _nativeReply(id, false, code: 'storeUnavailable'); break; }
          await _iap.restorePurchases();
          await _nativeReply(id, true);
          break;
        case 'review':
          // System review prompt (Apple decides whether it actually appears; never shown in TestFlight).
          final review = InAppReview.instance;
          if (await review.isAvailable()) { await review.requestReview(); await _nativeReply(id, true); } else { await _nativeReply(id, false, code: 'unavailable'); }
          break;
        case 'rate':
          // Settings button: open the App Store write-review page instead of calling the prompt API.
          await InAppReview.instance.openStoreListing(appStoreId: '6841904131');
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _purchaseSub = _iap.purchaseStream.listen(_onPurchases, onError: (Object _) {});
    final params = Platform.isIOS ? WebKitWebViewControllerCreationParams(
      allowsInlineMediaPlayback: true,
      mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
    ) : const PlatformWebViewControllerCreationParams();
    _controller = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(_night)
      ..addJavaScriptChannel('SpinNative', onMessageReceived: _handleNative)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          if (Platform.isAndroid) {
            return request.url == 'file:///android_asset/flutter_assets/assets/www/index.html'
                ? NavigationDecision.navigate : NavigationDecision.prevent;
          }
          final uri = Uri.tryParse(request.url);
          return uri?.scheme == 'http' && uri?.host == '127.0.0.1' && uri?.port == _port
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
        onPageFinished: (_) => _controller.runJavaScript(_appFeel),
        onWebResourceError: (error) {
          // iOS may kill the WebContent process in the background (WebGL), or the first request can race the
          // loopback server: reload instead of leaving a black page.
          if (error.errorType == WebResourceErrorType.webContentProcessTerminated) { _tries = 0; unawaited(_recover()); return; }
          if (error.isForMainFrame ?? true) unawaited(_recover());
        },
      ));
    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      unawaited(platform.setMediaPlaybackRequiresUserGesture(false).then((_) => _load()));
    } else {
      _load();
    }
    if (platform is WebKitWebViewController) {
      platform.setAllowsBackForwardNavigationGestures(false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // iOS may reclaim the listening socket while the app is in the background; bind again on return.
    if (state == AppLifecycleState.resumed) unawaited(_checkAlive());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watch?.cancel();
    _purchaseSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spin Mower: Blade Clash',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: _night,
        // The game handles the safe area itself (env(safe-area-inset-*)), so the WebView fills the screen.
        body: Stack(children: [
          WebViewWidget(controller: _controller),
          if (!_shown)
            Positioned.fill(
              child: GestureDetector(
                onTap: _failed ? () { _tries = 0; unawaited(_recover()); } : null,
                child: Container(
                  color: _night,
                  alignment: Alignment.center,
                  child: _failed
                      ? const Text('Tap to try again', style: TextStyle(color: Colors.white, fontSize: 18))
                      : const SizedBox(width: 36, height: 36, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFD24A))),
                ),
              ),
            ),
        ]),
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
        backgroundColor: _night,
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              'Spin Mower could not start. Please close the app and open it again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
