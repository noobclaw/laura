// Cozy Days iOS shell (Claude, 2026-11-28): runs the web game from the app bundle in a WKWebView.
// assets/www is filled at build time by prepare_assets.sh (web build of apps/cozy-days, runtime files only).
// A loopback HTTP server on a fixed port serves the files: ES modules need an http origin, and a fixed port keeps
// the same origin across launches so the game's localStorage save survives.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

const int _port = 47321;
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

  static Future<void> start() async {
    await _server?.close(force: true);
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, _port, shared: true);
    _server!.listen(_handle);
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
  await _LocalServer.start();
  runApp(const CozyDaysApp());
}

class CozyDaysApp extends StatefulWidget {
  const CozyDaysApp({super.key});

  @override
  State<CozyDaysApp> createState() => _CozyDaysAppState();
}

class _CozyDaysAppState extends State<CozyDaysApp> with WidgetsBindingObserver {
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
      ..setBackgroundColor(_paper)
      ..loadRequest(Uri.parse('http://127.0.0.1:$_port/index.html'));
    final platform = _controller.platform;
    if (platform is WebKitWebViewController) {
      platform.setAllowsBackForwardNavigationGestures(false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // iOS may reclaim the listening socket while the app is in the background; bind again on return.
    if (state == AppLifecycleState.resumed) unawaited(_LocalServer.start());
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
