import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The `photolift/media` channel: system photo picker in, Photos/MediaStore
/// out. Kotlin (MediaBridge.kt) and Swift (MediaBridge.swift) share the
/// contract; nothing here branches on the platform.
class PickedPhoto {
  const PickedPhoto({required this.path, required this.width, required this.height});
  final String path;
  final int width;
  final int height;
}

class MediaException implements Exception {
  const MediaException(this.code, [this.message]);
  /// picker_unavailable | copy_failed | permission_denied | save_failed
  final String code;
  final String? message;
  @override
  String toString() => 'MediaException($code${message == null ? '' : ': $message'})';
}

class MediaBridge {
  MediaBridge._();
  static const MethodChannel _channel = MethodChannel('photolift/media');

  static final StreamController<PickedPhoto> _incoming = StreamController<PickedPhoto>.broadcast();
  static bool _listening = false;

  static PickedPhoto? _fromMap(Map<dynamic, dynamic>? map) {
    final path = map?['path'] as String?;
    if (path == null) return null;
    return PickedPhoto(
      path: path,
      width: (map!['width'] as num?)?.toInt() ?? 0,
      height: (map['height'] as num?)?.toInt() ?? 0,
    );
  }

  /// Photos handed to the app from outside (the Shortcuts action, the share
  /// sheet) while it is running.
  static Stream<PickedPhoto> get incoming {
    if (!_listening) {
      _listening = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'incoming') {
          final p = _fromMap(call.arguments as Map<dynamic, dynamic>?);
          if (p != null) _incoming.add(p);
        }
        return null;
      });
    }
    return _incoming.stream;
  }

  /// A photo that arrived before the app was ready for it (cold start).
  static Future<PickedPhoto?> takeIncoming() async {
    try {
      return _fromMap(await _channel.invokeMapMethod<String, dynamic>('takeIncoming'));
    } catch (e) {
      debugPrint('takeIncoming failed: $e');
      return null;
    }
  }

  /// Opens the system picker. Null when the user backs out.
  static Future<PickedPhoto?> pick() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('pick');
      if (map == null) return null;
      final path = map['path'] as String?;
      if (path == null) return null;
      return PickedPhoto(
        path: path,
        width: (map['width'] as num?)?.toInt() ?? 0,
        height: (map['height'] as num?)?.toInt() ?? 0,
      );
    } on PlatformException catch (e) {
      throw MediaException(e.code, e.message);
    } on MissingPluginException catch (e) {
      throw MediaException('picker_unavailable', e.message);
    }
  }

  /// Several photos for batch restore (iOS). Empty when the user backs out.
  static Future<List<PickedPhoto>> pickMany({int limit = 20}) async {
    try {
      final list = await _channel.invokeListMethod<dynamic>('pickMany', {'limit': limit});
      return [
        for (final m in list ?? const [])
          if (m is Map && _fromMap(m) != null) _fromMap(m)!,
      ];
    } on PlatformException catch (e) {
      throw MediaException(e.code, e.message);
    } on MissingPluginException catch (e) {
      throw MediaException('picker_unavailable', e.message);
    }
  }

  /// Copies the image at [path] into the system photo library.
  static Future<void> saveToGallery(String path, {required String displayName}) async {
    try {
      await _channel.invokeMethod<void>('saveToGallery', {
        'path': path,
        'displayName': displayName,
      });
    } on PlatformException catch (e) {
      throw MediaException(e.code, e.message);
    } on MissingPluginException catch (e) {
      throw MediaException('save_failed', e.message);
    }
  }

  /// Shares the Pro state with the Photos and share extensions (App Group).
  /// Best effort: no-op where there is no native side (tests, Android).
  static Future<void> syncShared({required bool pro}) async {
    try {
      await _channel.invokeMethod<void>('syncShared', {'pro': pro});
    } catch (_) {}
  }

  /// Deep link to this app's page in system Settings (permission recovery).
  static Future<void> openSettings() async {
    try {
      await _channel.invokeMethod<void>('openSettings');
    } catch (e) {
      debugPrint('openSettings failed: $e');
    }
  }
}
