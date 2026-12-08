import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../app_theme.dart';
import '../engine/output.dart';
import '../engine/pipeline.dart';
import '../engine/stretch.dart';
import '../models.dart';
import '../store.dart';
import 'report_screen.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'widgets.dart';

/// The finished stack: a live preview, three tone controls, the report, and
/// the two ways out (Photos / Share).
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.store, required this.outcome});
  final AstroStore store;
  final StackOutcome outcome;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  StackPreview? _preview;
  ui.Image? _image;
  StretchParams _params = StretchParams.neutral;
  String? _loadError;

  Timer? _debounce;
  bool _rendering = false;
  bool _dirty = false;

  /// The JPEG written for the current [_params], reused when the user saves
  /// and then shares.
  String? _exportedPath;
  StretchParams? _exportedFor;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _image?.dispose();
    // The scratch directory belongs to this screen once the run handed over.
    final dir = File(widget.outcome.rawPath).parent;
    dir.delete(recursive: true).catchError((Object e) {
      debugPrint('result cleanup skipped: $e');
      return dir;
    });
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final p = await buildPreview(widget.outcome);
      if (!mounted) return;
      setState(() {
        _preview = p;
        _params = autoStretch(p.stats);
      });
      await _render();
      unawaited(_keepForHome());
    } catch (e) {
      debugPrint('preview failed: $e');
      if (!mounted) return;
      setState(() => _loadError =
          '${tr(zh: '无法生成预览', en: 'Could not build the preview')}: $e');
    }
  }

  /// The home screen shows the latest stack and its residual strip.
  Future<void> _keepForHome() async {
    final img = _image;
    if (img == null) return;
    try {
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      await widget.store.recordLast(data.buffer.asUint8List(), widget.outcome);
    } catch (e) {
      debugPrint('home preview skipped: $e');
    }
  }

  /// Re-apply the tone curve to the small preview. Cheap enough (about a
  /// megapixel) to stay on this isolate, guarded so a fast drag coalesces
  /// into one render instead of queuing dozens.
  Future<void> _render() async {
    final p = _preview;
    if (p == null) return;
    if (_rendering) {
      _dirty = true;
      return;
    }
    _rendering = true;
    try {
      final out = Uint8List(p.rgb.length);
      applyStretch(p.rgb, out, _params, p.stats.skyLevel);
      final image = await rgbToUiImage(out, p.width, p.height);
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() {
        _image?.dispose();
        _image = image;
      });
    } catch (e) {
      debugPrint('render failed: $e');
      // Without this the screen spins forever and both export buttons stay
      // disabled, with nothing on screen saying why.
      if (mounted) {
        setState(() => _loadError =
            '${tr(zh: '无法生成预览', en: 'Could not build the preview')}: $e');
      }
    } finally {
      _rendering = false;
      if (_dirty) {
        _dirty = false;
        // The screen may have been popped while this render was in flight;
        // a follow-up render would then decode into a disposed state.
        if (mounted) unawaited(_render());
      }
    }
  }

  void _onParams(StretchParams p) {
    setState(() {
      _params = p;
      _exportedPath = null;
      _exportedFor = null;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 60), _render);
  }

  Future<String?> _ensureExported() async {
    if (_exportedPath != null && _exportedFor == _params) return _exportedPath;
    final p = _preview;
    if (p == null) return null;
    final dir = File(widget.outcome.rawPath).parent.path;
    final name = 'AstroPile_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final path = await exportJpeg(
      outcome: widget.outcome,
      params: _params,
      skyLevel: p.stats.skyLevel,
      outPath: '$dir/$name',
    );
    _exportedPath = path;
    _exportedFor = _params;
    return path;
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final path = await _ensureExported();
      if (path == null) return;
      final outcome = await saveToPhotos(path);
      if (!mounted) return;
      if (outcome.saved) {
        showNotice(context, tr(zh: '已保存到相册', en: 'Saved to Photos'));
      } else {
        showNotice(
          context,
          outcome.error ?? tr(zh: '保存失败', en: 'Save failed'),
          action: outcome.permanentlyDenied
              ? SnackBarAction(
                  label: tr(zh: '去设置', en: 'Settings'),
                  onPressed: openSystemSettings,
                )
              : null,
        );
      }
    } catch (e) {
      debugPrint('save failed: $e');
      if (mounted) {
        showNotice(context, '${tr(zh: '保存失败', en: 'Save failed')}: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    if (_busy) return;
    final origin = shareOriginOf(context);
    setState(() => _busy = true);
    try {
      final path = await _ensureExported();
      if (path == null) return;
      final err = await shareFile(path, origin: origin);
      if (err != null && mounted) showNotice(context, err);
    } catch (e) {
      debugPrint('share failed: $e');
      if (mounted) showNotice(context, '${tr(zh: '分享失败', en: 'Share failed')}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fullScreen() {
    final img = _image;
    if (img == null) return;
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: InteractiveViewer(maxScale: 8, child: Center(child: RawImage(image: img, fit: BoxFit.contain))),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final o = widget.outcome;
    final failed = o.failedFrames;
    void report() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReportScreen(outcome: o)));
    final firstDropped = o.reports.where((r) => !r.ok).firstOrNull;
    // Leaving mid-export would delete the run folder the JPEG is being
    // written from; hold the back gesture until the export is done.
    return PopScope(
      canPop: !_busy,
      child: _scaffold(context, c, o, failed, report, firstDropped),
    );
  }

  Widget _scaffold(BuildContext context, DsColors c, StackOutcome o, int failed, VoidCallback report, FrameReport? firstDropped) {
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: '叠加结果', en: 'Stack result'),
        trailing: IconButton(
          tooltip: tr(zh: '分享', en: 'Share'),
          onPressed: _preview == null || _busy ? null : _share,
          icon: Icon(Icons.ios_share, color: c.ink, size: 22),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                GestureDetector(
                  onTap: _fullScreen,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DsRadius.card),
                    child: AspectRatio(
                      aspectRatio: o.height == 0 ? 1 : (o.width / o.height).clamp(0.75, 1.6),
                      child: Container(
                        color: const Color(0xFF1B2023),
                        alignment: Alignment.center,
                        child: Stack(fit: StackFit.expand, children: [
                          if (_loadError != null)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(_loadError!, textAlign: TextAlign.center, style: sys(13, FontWeight.w400, color: AstroColors.bad)),
                              ),
                            )
                          else if (_image == null)
                            const Center(child: CircularProgressIndicator(color: AstroColors.aligned))
                          else
                            RawImage(image: _image, fit: BoxFit.cover),
                          if (_image != null)
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
                                child: Text(tr(zh: '点击全屏', en: 'Tap for full screen'), style: sys(10, FontWeight.w600, color: c.accent)),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Expanded(
                    child: Text(
                      tr(zh: '叠加 ${o.usedFrames} 张 · 丢弃 $failed 张', en: '${o.usedFrames} stacked · $failed dropped'),
                      style: display(26, FontWeight.w600, color: c.ink, tabular: true),
                    ),
                  ),
                  DsLink(label: tr(zh: '查看报告', en: 'View report'), onPressed: report),
                ]),
                const SizedBox(height: 4),
                Text('${stackModeLabel(o.mode)} · ${o.width} × ${o.height}', style: sys(12, FontWeight.w400, color: c.muted, tabular: true)),
                const SizedBox(height: 18),
                _Slider(
                  label: tr(zh: '黑点', en: 'Black point'),
                  value: _params.black,
                  min: 0,
                  max: 0.9,
                  display: '${(_params.black * 100).toStringAsFixed(1)}%',
                  onChanged: (v) => _onParams(_params.copyWith(black: v)),
                ),
                _Slider(
                  label: tr(zh: '亮度', en: 'Brightness'),
                  value: _params.midtone,
                  min: 0.03,
                  max: 0.6,
                  display: '${(_params.midtone * 100).toStringAsFixed(0)}%',
                  onChanged: (v) => _onParams(_params.copyWith(midtone: v)),
                ),
                _Slider(
                  label: tr(zh: '饱和度', en: 'Saturation'),
                  value: _params.saturation,
                  min: 0,
                  max: 2,
                  display: '${(_params.saturation * 100).round()}%',
                  onChanged: (v) => _onParams(_params.copyWith(saturation: v)),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DsLink(
                    label: tr(zh: '恢复自动值', en: 'Reset to auto'),
                    onPressed: _preview == null ? null : () => _onParams(autoStretch(_preview!.stats)),
                  ),
                ),
                const SizedBox(height: 10),
                DsNote(
                  text: firstDropped != null
                      ? tr(
                          zh: '${firstDropped.name} 已排除:${alignFailureText(firstDropped.failure!)}。保存的图片使用 ${o.width}×${o.height} 全分辨率输出,不是这张预览。',
                          en: '${firstDropped.name} excluded: ${alignFailureText(firstDropped.failure!)}. Your saved image uses the full ${o.width}×${o.height} output, not this preview.',
                        )
                      : tr(
                          zh: '预览是缩略图,保存和分享导出的都是 ${o.width}×${o.height} 全分辨率。',
                          en: 'The preview is a thumbnail; Save and Share both export at ${o.width}×${o.height}.',
                        ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Row(children: [
              Expanded(
                child: DsButton(
                  label: _busy ? tr(zh: '正在导出…', en: 'Exporting…') : tr(zh: '保存到相册', en: 'Save to Photos'),
                  onPressed: _preview == null || _busy ? null : _save,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DsButton(
                  label: tr(zh: '分享结果', en: 'Share result'),
                  icon: Icons.ios_share,
                  secondary: true,
                  onPressed: _preview == null || _busy ? null : _share,
                ),
              ),
            ]),
          ),
          // Back to the frame list with the selection intact, which is
          // where "untick the bad frame and stack again" happens.
          DsLink(
            label: tr(zh: '调整选片,重新叠加', en: 'Change frames & stack again'),
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
        ]),
      ),
    );
  }
}

class _Slider extends StatelessWidget {
  const _Slider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
  });
  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(label, style: sys(13, FontWeight.w400, color: c.ink))),
        Text(display, style: sys(13, FontWeight.w400, color: c.ink, tabular: true)),
      ]),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 3,
          activeTrackColor: c.accent,
          inactiveTrackColor: c.line,
          thumbColor: c.accent,
          overlayShape: SliderComponentShape.noOverlay,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Slider(value: value.clamp(min, max), min: min, max: max, label: display, onChanged: onChanged),
        ),
      ),
    ]);
  }
}
