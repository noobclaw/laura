// Cozy Days iOS shell (Claude, 2026-11-28): runs the web game from the app bundle in a WKWebView.
// assets/www is filled at build time by prepare_assets.sh (web build of apps/cozy-days, runtime files only).
// A loopback HTTP server on a fixed port serves the files: ES modules need an http origin, and a fixed port keeps
// the same origin across launches so the game's localStorage save survives.
import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

const int _port = 47321;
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
    final params = WebKitWebViewControllerCreationParams(
      allowsInlineMediaPlayback: true,
      mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
    );
    _controller = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('CozyGameCenter',onMessageReceived:_handleGameCenter)
      ..setBackgroundColor(_paper)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest:(request) {
          final uri=Uri.tryParse(request.url);
          return uri?.scheme=='http' && uri?.host=='127.0.0.1' && uri?.port==_port
            ? NavigationDecision.navigate : NavigationDecision.prevent;
        },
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
