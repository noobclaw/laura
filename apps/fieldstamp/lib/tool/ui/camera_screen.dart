import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../geo_format.dart';
import '../models.dart';
import '../sensors.dart';
import '../store.dart';
import '../watermark.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'gallery_screen.dart';
import 'photo_screens.dart';
import 'projects_screen.dart';
import 'settings_screen.dart';
import 'stamp_band.dart';

/// The stamp band's data for a live reading in the current project.
StampData stampFor(FieldStampStore store, StampReading r) => StampData.from(
      r,
      project: store.projectName(store.currentProjectId),
      fmt: store.coordFormat,
      unit: store.altUnit,
      pro: store.pro,
    );

/// Home: the viewfinder with the live stamp band, the shutter, the newest
/// photo and the gallery. Capture burns exactly that band into the pixels.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.store, required this.sensors});

  final FieldStampStore store;
  final SensorHub sensors;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with WidgetsBindingObserver {
  CameraController? _controller;
  String? _cameraError;

  /// A permission refusal gets a "Settings" button instead of a pointless
  /// "Retry".
  bool _cameraDenied = false;
  bool _capturing = false;
  bool _whiteFlash = false;
  bool _torch = false;

  /// Only one initialisation may be in flight: the permission prompt that
  /// `initialize()` raises sends the app inactive → resumed while the first
  /// call is pending, and two controllers then raced for the device
  /// (2026-09-02 audit R2).
  Future<void>? _initFuture;
  int _initGen = 0;

  FieldStampStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.sensors.start();
    _initCamera();
  }

  Future<void> _initCamera() {
    final inFlight = _initFuture;
    if (inFlight != null) return inFlight;
    final f = _doInitCamera();
    _initFuture = f;
    return f.whenComplete(() {
      if (identical(_initFuture, f)) _initFuture = null;
    });
  }

  Future<void> _doInitCamera() async {
    final gen = ++_initGen;
    final old = _controller;
    _controller = null;
    if (old != null) await old.dispose();
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        _fail(tr(zh: '此设备上未找到相机', en: 'No camera found on this device'));
        return;
      }
      final back = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      final controller = CameraController(
        back,
        // camera_avfoundation maps veryHigh to 1080p while camera_android
        // gives 2160p; ultraHigh brings iOS up to the same 4K evidence frame.
        Platform.isIOS ? ResolutionPreset.ultraHigh : ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (gen != _initGen || !mounted) {
        await controller.dispose();
        return;
      }
      try {
        await controller.setFlashMode(_torch ? FlashMode.always : FlashMode.off);
      } catch (_) {}
      setState(() {
        _controller = controller;
        _cameraError = null;
        _cameraDenied = false;
      });
    } on CameraException catch (e) {
      if (gen != _initGen) return;
      const denied = {'CameraAccessDenied', 'CameraAccessDeniedWithoutPrompt', 'CameraAccessRestricted', 'cameraPermission'};
      if (denied.contains(e.code)) {
        _fail(
          tr(zh: '没有相机权限。SiteStamp 需要相机才能拍摄带水印的照片。', en: 'Camera permission not granted. SiteStamp needs the camera to take stamped photos.'),
          denied: true,
        );
      } else {
        _fail(tr(zh: '相机不可用：${e.description ?? e.code}', en: 'Camera unavailable: ${e.description ?? e.code}'));
      }
    } catch (e) {
      if (gen != _initGen) return;
      _fail(tr(zh: '相机不可用：$e', en: 'Camera unavailable: $e'));
    }
  }

  void _fail(String message, {bool denied = false}) {
    if (!mounted) return;
    setState(() {
      _cameraError = message;
      _cameraDenied = denied;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `inactive` also fires for the permission dialog and the notification
    // shade; only a real trip to the background releases the device.
    if (state == AppLifecycleState.paused) {
      _initGen++;
      _initFuture = null;
      final c = _controller;
      _controller = null;
      c?.dispose();
      widget.sensors.pause();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed) {
      if (_controller == null) _initCamera();
      // Restarts GPS and compass after a trip to the background; otherwise
      // re-checks a location switch the user may have just flipped.
      if (!widget.sensors.started) {
        widget.sensors.start();
      } else if (!widget.sensors.locationReady) {
        widget.sensors.retryLocation();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    setState(() => _torch = !_torch);
    try {
      await _controller?.setFlashMode(_torch ? FlashMode.always : FlashMode.off);
    } catch (_) {}
  }

  Future<void> _capture() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _capturing) return;
    setState(() => _capturing = true);
    unawaited(HapticFeedback.mediumImpact());
    try {
      final reading = widget.sensors.snapshot();
      final data = stampFor(store, reading);
      final xfile = await c.takePicture();
      _flashScreen();
      final bytes = await xfile.readAsBytes();
      final StampPhoto? photo;
      try {
        final stamped = await burnWatermark(bytes, data, reading: reading);
        photo = await store.saveCapture(stamped, reading, store.currentProjectId);
      } finally {
        // The plugin leaves the unstamped original in the cache directory; an
        // evidence camera must not keep a second, un-stamped copy of every
        // photo. Removed only once the stamped copy had its chance to land.
        unawaited(File(xfile.path).delete().catchError((_) => File(xfile.path)));
      }
      if (!mounted) return;
      if (photo != null) {
        // G8b-7: a stamped photo that reached storage is the core action.
        unawaited(ReviewPrompt.noteCoreAction());
        dsToast(context, reading.hasFix ? tr(zh: '已保存，含 GPS 水印', en: 'Saved with GPS stamp') : tr(zh: '已保存，还没有 GPS 定位', en: 'Saved, no GPS fix yet'));
      } else {
        dsToast(context, tr(zh: '照片没能保存，请检查手机空间后再拍。', en: 'The photo could not be saved. Check free space and try again.'), long: true);
      }
    } catch (e) {
      if (mounted) dsToast(context, tr(zh: '拍摄失败：$e', en: 'Capture failed: $e'), long: true);
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  /// 80 ms of white over the viewfinder on capture (skipped with Reduce Motion).
  void _flashScreen() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    setState(() => _whiteFlash = true);
    Future<void>.delayed(const Duration(milliseconds: 80), () {
      if (mounted) setState(() => _whiteFlash = false);
    });
  }

  void _push(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final photos = store.photosForProject(store.currentProjectId);
            final last = photos.firstOrNull;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _projectHeader(c),
              const SizedBox(height: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DsRadius.card),
                    child: ColoredBox(
                      color: const Color(0xFF0E1410),
                      child: Stack(fit: StackFit.expand, children: [
                        _preview(),
                        if (_cameraError == null) ...[
                          const Positioned.fill(child: IgnorePointer(child: _Brackets())),
                          Positioned(top: 0, left: 0, right: 0, child: ListenableBuilder(listenable: widget.sensors, builder: (context, _) => _topStrip())),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: ListenableBuilder(
                              listenable: widget.sensors,
                              builder: (context, _) => StampBand(data: stampFor(store, widget.sensors.snapshot())),
                            ),
                          ),
                        ],
                        IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: _whiteFlash ? 1 : 0,
                            duration: const Duration(milliseconds: 80),
                            child: const ColoredBox(color: Colors.white),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: ListenableBuilder(
                  listenable: widget.sensors,
                  builder: (context, _) => widget.sensors.locationError != null
                    ? _LocationIssue(sensors: widget.sensors)
                    : Text(tr(zh: '实时水印会在拍摄时烧进照片像素。', en: 'The live stamp is burned into the photo at capture.'),
                        style: sys(12, FontWeight.w400, color: c.muted)),
                ),
              ),
              _controls(c, last, photos.length),
            ]);
          },
        ),
      ),
    );
  }

  Widget _projectHeader(DsColors c) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 8, 0),
        child: Row(children: [
          Expanded(
            child: Semantics(
              button: true,
              label: tr(zh: '切换项目', en: 'Switch project'),
              child: InkWell(
                onTap: () => pickProject(context, store),
                borderRadius: BorderRadius.circular(DsRadius.control),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(zh: '当前项目', en: 'Current project'), style: sys(12, FontWeight.w400, color: c.muted)),
                    Row(children: [
                      Flexible(
                        child: Text(store.projectName(store.currentProjectId),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: display(19, FontWeight.w700, color: c.ink)),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.keyboard_arrow_down, color: c.ink, size: 22),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: tr(zh: '设置', en: 'Settings'),
            onPressed: () => _push(SettingsScreen(store: store)),
            icon: Icon(Icons.more_horiz, color: c.muted),
          ),
        ]),
      );

  Widget _topStrip() {
    final r = widget.sensors.snapshot();
    final acc = formatAccuracy(r.accuracy);
    final label = r.hasFix
        ? (acc == null ? tr(zh: 'GPS 已定位', en: 'GPS fix') : tr(zh: '定位精度 $acc', en: 'GPS fix $acc'))
        : widget.sensors.locationError != null
            ? tr(zh: '定位不可用', en: 'Location unavailable')
            : tr(zh: '正在搜索 GPS…', en: 'Searching for GPS…');
    return Container(
      color: const Color(0x8C16201A),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      child: Row(children: [
        Icon(r.hasFix ? Icons.location_on_outlined : Icons.location_searching, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: narrow(14, FontWeight.w500, color: Colors.white))),
        TextButton(
          onPressed: () => newProject(context, store),
          style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(44, 40)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(tr(zh: '新项目', en: 'New project'), style: sys(14, FontWeight.w500, color: Colors.white)),
            const SizedBox(width: 4),
            const Icon(Icons.add, size: 18),
          ]),
        ),
      ]),
    );
  }

  Widget _preview() {
    final ctl = _controller;
    if (_cameraError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 48),
            const SizedBox(height: 12),
            Text(_cameraError!, textAlign: TextAlign.center, style: sys(15, FontWeight.w400, color: Colors.white)),
            const SizedBox(height: 16),
            Wrap(spacing: 12, runSpacing: 8, alignment: WrapAlignment.center, children: [
              if (_cameraDenied)
                SizedBox(
                  width: 180,
                  child: DsButton(label: tr(zh: '去系统设置', en: 'Open Settings'), height: 48, onPressed: SensorHub.openAppSettings),
                ),
              SizedBox(width: 140, child: DsButton(secondary: true, label: tr(zh: '重试', en: 'Retry'), height: 48, onPressed: _initCamera)),
            ]),
          ]),
        ),
      );
    }
    if (ctl == null || !ctl.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2));
    }
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: ctl.value.previewSize?.height ?? 1,
        height: ctl.value.previewSize?.width ?? 1,
        child: CameraPreview(ctl),
      ),
    );
  }

  Widget _controls(DsColors c, StampPhoto? last, int count) {
    final ready = (_controller?.value.isInitialized ?? false) && !_capturing;
    final lastFile = last == null ? null : File(store.photoPath(last.fileName));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(
            width: 64,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                button: true,
                label: tr(zh: '查看刚拍的照片', en: 'Open the latest photo'),
                child: GestureDetector(
                  onTap: last == null ? null : () => _push(StampedPhotoScreen(store: store, photo: last)),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: c.paper,
                      borderRadius: BorderRadius.circular(DsRadius.control),
                      border: Border.all(color: c.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: lastFile != null && lastFile.existsSync()
                        ? Image.file(lastFile, fit: BoxFit.cover, cacheWidth: 180, gaplessPlayback: true, excludeFromSemantics: true)
                        : Icon(Icons.photo_outlined, color: c.muted),
                  ),
                ),
              ),
            ),
          ),
          const Spacer(),
          _Shutter(ready: ready, busy: _capturing, onTap: _capture),
          const Spacer(),
          SizedBox(
            width: 64,
            child: Align(
              alignment: Alignment.centerRight,
              child: Semantics(
                button: true,
                toggled: _torch,
                label: tr(zh: '闪光灯', en: 'Flash'),
                child: InkWell(
                  onTap: _toggleFlash,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _torch ? c.soft : c.paper,
                      borderRadius: BorderRadius.circular(DsRadius.control),
                      border: Border.all(color: _torch ? c.accent : c.line),
                    ),
                    child: Icon(_torch ? Icons.flash_on : Icons.wb_sunny_outlined, color: c.ink, size: 22),
                  ),
                ),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          DsLink(
            label: tr(zh: '相册 · $count 张', en: 'Gallery · $count ${count == 1 ? 'photo' : 'photos'}'),
            onPressed: () => _push(GalleryScreen(store: store)),
          ),
          const Spacer(),
          Text(_torch ? tr(zh: '闪光灯开', en: 'Flash on') : tr(zh: '闪光灯关', en: 'Flash off'), style: sys(13, FontWeight.w400, color: c.muted)),
          const SizedBox(width: 6),
        ]),
      ]),
    );
  }
}

/// Square shutter: ink frame, ink key with a camera glyph; dims while busy.
class _Shutter extends StatefulWidget {
  const _Shutter({required this.ready, required this.busy, required this.onTap});
  final bool ready;
  final bool busy;
  final VoidCallback onTap;

  @override
  State<_Shutter> createState() => _ShutterState();
}

class _ShutterState extends State<_Shutter> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Semantics(
      button: true,
      enabled: widget.ready,
      label: tr(zh: '拍照', en: 'Take photo'),
      child: GestureDetector(
        onTapDown: widget.ready ? (_) => setState(() => _down = true) : null,
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.ready ? widget.onTap : null,
        child: AnimatedScale(
          scale: _down ? .94 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            width: 80,
            height: 80,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(DsRadius.sheet),
              border: Border.all(color: c.ink, width: 3),
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: widget.ready || widget.busy ? c.ink : c.line,
                borderRadius: BorderRadius.circular(DsRadius.card),
              ),
              child: widget.busy
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: CircularProgressIndicator(color: c.bg, strokeWidth: 2.5),
                    )
                  : Icon(Icons.photo_camera_outlined, color: c.bg, size: 30),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thin white frame corners inside the viewfinder.
class _Brackets extends StatelessWidget {
  const _Brackets();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final bandTop = box.maxHeight - stampBandHeight(box.maxWidth);
        return CustomPaint(painter: _BracketPainter(bandTop));
      });
}

class _BracketPainter extends CustomPainter {
  _BracketPainter(this.bottom);
  final double bottom;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xE6FFFFFF)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    const inset = 36.0, arm = 28.0;
    final r = Rect.fromLTRB(inset, 56 + 24, size.width - inset, bottom - 24);
    if (r.height < arm * 2) return;
    for (final (x, y, dx, dy) in [
      (r.left, r.top, 1.0, 1.0),
      (r.right, r.top, -1.0, 1.0),
      (r.left, r.bottom, 1.0, -1.0),
      (r.right, r.bottom, -1.0, -1.0),
    ]) {
      canvas.drawPath(
          Path()
            ..moveTo(x + dx * arm, y)
            ..lineTo(x, y)
            ..lineTo(x, y + dy * arm),
          p);
    }
  }

  @override
  bool shouldRepaint(_BracketPainter old) => old.bottom != bottom;
}

/// The location problem, with the one button that fixes it.
class _LocationIssue extends StatelessWidget {
  const _LocationIssue({required this.sensors});
  final SensorHub sensors;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final message = sensors.locationError ?? '';
    String? hint;
    String? action;
    VoidCallback? onAction;
    switch (sensors.locationState) {
      case LocationState.serviceOff:
        hint = tr(zh: '打开系统定位开关后会自动恢复。', en: 'Turn on location and it will resume.');
        action = tr(zh: '定位设置', en: 'Location settings');
        onAction = SensorHub.openLocationSettings;
      case LocationState.deniedForever:
        hint = tr(zh: '请在系统设置里允许 SiteStamp 使用定位。', en: 'Allow SiteStamp to use location in Settings.');
        action = tr(zh: '去设置', en: 'Open Settings');
        onAction = SensorHub.openAppSettings;
      case LocationState.denied:
        hint = tr(zh: '没有定位，照片只会烧入时间。', en: 'Without it, photos carry only a timestamp.');
        action = tr(zh: '重新申请', en: 'Ask again');
        onAction = sensors.retryLocation;
      case LocationState.error:
        hint = sensors.locationDetail;
        action = tr(zh: '重试', en: 'Retry');
        onAction = sensors.retryLocation;
      case LocationState.ok:
        final s = sensors.secondsSinceFix;
        hint = s == null
            ? null
            : tr(zh: '上次定位在 ${s ~/ 60} 分钟前；现在拍的照片不会带坐标。', en: 'Last fix ${s ~/ 60} min ago; photos taken now carry no coordinates.');
      case LocationState.pending:
        break;
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.control),
        border: Border.all(color: c.danger),
      ),
      child: Row(children: [
        Icon(Icons.location_off_outlined, size: 18, color: c.danger),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(message, style: sys(13, FontWeight.w600, color: c.ink)),
            if (hint != null) Text(hint, style: sys(12, FontWeight.w400, color: c.muted)),
          ]),
        ),
        if (action != null) DsLink(label: action, onPressed: onAction),
      ]),
    );
  }
}

/// Format a reading's coordinates for on-screen text (not the stamp).
String readingCoords(FieldStampStore store, double? lat, double? lon) =>
    formatLatLon(lat, lon, store.coordFormat, noFix: tr(zh: '没有 GPS 定位', en: 'No GPS fix'));
