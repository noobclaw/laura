// Spin Mower iOS shell: runs the web game (one self-contained index.html) from the app bundle in a WKWebView.
// A loopback HTTP server on a fixed port serves it, so the origin (and the localStorage save) is the same on every launch.
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

const int _port = 47331;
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
  final ok = await _LocalServer.start();
  runApp(ok ? const SpinMowerApp() : const _StartFailed());
}

class SpinMowerApp extends StatefulWidget {
  const SpinMowerApp({super.key});

  @override
  State<SpinMowerApp> createState() => _SpinMowerAppState();
}

class _SpinMowerAppState extends State<SpinMowerApp> with WidgetsBindingObserver {
  late final WebViewController _controller;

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
      ..setBackgroundColor(_night)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          return uri?.scheme == 'http' && uri?.host == '127.0.0.1' && uri?.port == _port
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
        onPageFinished: (_) => _controller.runJavaScript(_appFeel),
        onWebResourceError: (error) {
          // iOS may kill the WebContent process in the background (WebGL); reload instead of a blank page.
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
      unawaited(_LocalServer.start().then((ok) {
        if (!ok) debugPrint('Spin Mower: local server could not rebind on port $_port');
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
      title: 'Spin Mower',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: _night,
        // The game handles the safe area itself (env(safe-area-inset-*)), so the WebView fills the screen.
        body: WebViewWidget(controller: _controller),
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
