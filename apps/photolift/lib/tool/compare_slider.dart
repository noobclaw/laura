import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/l10n.dart';
import 'ui/ds_tokens.dart';

/// Before/after comparison: the result fills the box, the original is
/// clipped to the left of a draggable divider. Both images are drawn with
/// the same `BoxFit.contain` geometry so a 2x/4x result lines up pixel-for-
/// pixel over its source.
class CompareSlider extends StatefulWidget {
  const CompareSlider({
    super.key,
    required this.before,
    required this.after,
    required this.aspectRatio,
    this.initialFraction = 0.5,
    this.autoSweep = false,
    this.onSweepEnd,
    this.afterLabel,
    this.loupeSize,
  });

  /// Tag on the restored side, e.g. "2x restored".
  final String? afterLabel;
  /// Full-resolution size of [after]; when set, a 100% loupe (original |
  /// restored, split at its centre) follows the divider.
  final Size? loupeSize;

  final File before;
  final File after;
  /// width / height of the images.
  final double aspectRatio;
  final double initialFraction;
  /// On first build, sweep the divider left → right over the whole photo and
  /// settle at [initialFraction] (1.2 s) — a guided "look what changed"
  /// before the user touches it. A touch interrupts it. Skipped when the
  /// platform asks for reduced motion.
  final bool autoSweep;
  final VoidCallback? onSweepEnd;

  @override
  State<CompareSlider> createState() => _CompareSliderState();
}

class _CompareSliderState extends State<CompareSlider>
    with SingleTickerProviderStateMixin {
  late double _fraction = widget.autoSweep ? 0.0 : widget.initialFraction;
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final Animation<double> _sweepPos = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeInOutCubic)),
      weight: 62,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 1.0, end: widget.initialFraction)
          .chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 38,
    ),
  ]).animate(_sweep);
  bool _sweepScheduled = false;

  @override
  void initState() {
    super.initState();
    _sweepPos.addListener(() {
      if (mounted) setState(() => _fraction = _sweepPos.value);
    });
    _sweep.addStatusListener((st) {
      if (st == AnimationStatus.completed) widget.onSweepEnd?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.autoSweep && !_sweepScheduled) {
      _sweepScheduled = true;
      if (MediaQuery.disableAnimationsOf(context)) {
        _fraction = widget.initialFraction;
        widget.onSweepEnd?.call();
      } else {
        // Let the images decode a frame before moving the divider.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _sweep.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  void _update(Offset local, double width) {
    if (_sweep.isAnimating) {
      _sweep.stop();
      widget.onSweepEnd?.call();
    }
    setState(() => _fraction = (local.dx / width).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      final height = width / widget.aspectRatio;
      // Decode at roughly the on-screen size — the result may be 24 MP.
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final cacheW = (width * dpr).round();
      final x = _fraction * width;
      return Semantics(
        slider: true,
        value: '${(_fraction * 100).round()}%',
        label: tr(zh: '原图与修复后对比', en: 'Original and restored comparison', zht: '原圖與修復後對比', ja: '元画像と復元後の比較', es: 'Comparación original y restaurada', pt: 'Comparação original e restaurada', de: 'Vergleich Original und restauriert', fr: 'Comparaison original et restauré', ko: '원본과 복원 결과 비교', it: 'Confronto tra originale e restaurata'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _update(d.localPosition, width),
          onHorizontalDragStart: (d) => _update(d.localPosition, width),
          onHorizontalDragUpdate: (d) => _update(d.localPosition, width),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DsRadius.card),
            child: ColoredBox(
              color: c.line,
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(widget.after, fit: BoxFit.cover, cacheWidth: cacheW, gaplessPlayback: true),
                    ClipRect(
                      clipper: _LeftClipper(_fraction),
                      child: Image.file(widget.before, fit: BoxFit.cover, cacheWidth: cacheW, gaplessPlayback: true),
                    ),
                    _Label(tr(zh: '原图', en: 'Original', zht: '原圖', ja: '元画像', es: 'Original', pt: 'Original', de: 'Original', fr: 'Original', ko: '원본', it: 'Originale'), alignment: Alignment.topLeft),
                    _Label(widget.afterLabel ?? tr(zh: '修复后', en: 'Restored', zht: '修復後', ja: '復元後', es: 'Restaurada', pt: 'Restaurada', de: 'Restauriert', fr: 'Restaurée', ko: '복원됨', it: 'Restaurata'), alignment: Alignment.topRight),
                    Positioned(left: x - 1, top: 0, bottom: 0, child: Container(width: 2, color: c.accent)),
                    Positioned(
                      left: x - 16,
                      top: height / 2 - 16,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(DsRadius.control),
                          boxShadow: const [BoxShadow(color: Color(0x33332D30), blurRadius: 6, offset: Offset(0, 2))],
                        ),
                        child: const Icon(Icons.code, color: Color(0xFF332D30), size: 18),
                      ),
                    ),
                    if (widget.loupeSize != null && width > 200)
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: ExcludeSemantics(
                          child: _Loupe(
                            before: widget.before,
                            after: widget.after,
                            full: widget.loupeSize!,
                            u: _fraction,
                            v: 0.5,
                            dpr: dpr,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }
}

const double kLoupeMaxDecode = 2048;

/// 100% loupe: one image pixel per device pixel, original on the left half
/// and the restored result on the right, centred where the divider is.
class _Loupe extends StatelessWidget {
  const _Loupe({required this.before, required this.after, required this.full, required this.u, required this.v, required this.dpr});
  final File before, after;
  final Size full;
  final double u, v, dpr;

  static const double w = 76, h = 72;

  @override
  Widget build(BuildContext context) {
    final sw = full.width / dpr, sh = full.height / dpr;
    final left = w / 2 - u * sw, top = h / 2 - v * sh;
    // Two full layers at 4096 px held ~100 MB on Home alone; 2048 keeps a
    // true 100% view for typical results and halves that for the rest.
    final decodeW = math.min(full.width, kLoupeMaxDecode).round();
    Widget layer(File f) => Positioned(
          left: left,
          top: top,
          width: sw,
          height: sh,
          child: Image.file(f, fit: BoxFit.fill, cacheWidth: decodeW, filterQuality: FilterQuality.none, gaplessPlayback: true),
        );
    return Container(
      width: w + 4,
      height: h + 18,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(DsRadius.control - 2),
        boxShadow: const [BoxShadow(color: Color(0x33332D30), blurRadius: 6, offset: Offset(0, 2))],
      ),
      padding: const EdgeInsets.all(2),
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(DsRadius.control - 4),
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(clipBehavior: Clip.hardEdge, children: [
              layer(after),
              ClipRect(clipper: const _LeftClipper(0.5), child: SizedBox(width: w, height: h, child: Stack(clipBehavior: Clip.hardEdge, children: [layer(before)]))),
              Positioned(left: w / 2 - .5, top: 0, bottom: 0, child: Container(width: 1, color: Colors.white)),
            ]),
          ),
        ),
        Expanded(
          child: Center(
            child: Text(
              full.width > kLoupeMaxDecode
                  ? tr(zh: '原图 / 修复', en: 'Original / Restored', zht: '原圖 / 修復', ja: '元 / 復元', es: 'Original / Restaurada', pt: 'Original / Restaurada', de: 'Original / Restauriert', fr: 'Original / Restauré', ko: '원본 / 복원', it: 'Originale / Restaurata')
                  : tr(zh: '100% · 原图 / 修复', en: '100% · Original / Restored', zht: '100% · 原圖 / 修復', ja: '100% · 元 / 復元', es: '100% · Original / Restaurada', pt: '100% · Original / Restaurada', de: '100% · Original / Restauriert', fr: '100% · Original / Restauré', ko: '100% · 원본 / 복원', it: '100% · Originale / Restaurata'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: sys(7.5, FontWeight.w500, color: const Color(0xFF332D30)),
            ),
          ),
        ),
      ]),
    );
  }
}

class _LeftClipper extends CustomClipper<Rect> {
  const _LeftClipper(this.fraction);
  final double fraction;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(_LeftClipper old) => old.fraction != fraction;
}

class _Label extends StatelessWidget {
  const _Label(this.text, {required this.alignment});
  final String text;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xB3332D30),
            borderRadius: BorderRadius.circular(DsRadius.control),
          ),
          child: Text(text, style: sys(10, FontWeight.w500, color: Colors.white)),
        ),
      ),
    );
  }
}
