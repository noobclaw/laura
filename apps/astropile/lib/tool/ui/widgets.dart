import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../app_theme.dart';
import '../engine/asterism.dart';
import '../engine/pipeline.dart';
import '../engine/stack.dart';
import '../models.dart';
import 'ds_tokens.dart';

/// Localise a per-frame alignment failure. The worker isolates hand back the
/// enum, never a string — a fresh isolate does not carry the user's manual
/// language choice.
String alignFailureText(AlignFailure f) => switch (f) {
      AlignFailure.sizeMismatch => tr(
          zh: '画幅和参考帧不一致,无法叠加',
          en: 'A different pixel size than the reference frame'),
      AlignFailure.tooLarge => tr(
          zh: '照片像素太多,这台设备处理不了',
          en: 'Too many pixels for this device to process'),
      AlignFailure.tooFewMatches => tr(
          zh: '和参考帧对上的星点太少,不足以定位',
          en: 'Too few stars matched the reference frame to place it reliably'),
      AlignFailure.tooFewStars => tr(
          zh: '检出的星点太少(至少要 3 颗)',
          en: 'Too few stars detected (three is the minimum)'),
      AlignFailure.tooBright => tr(
          zh: '画面过亮,分不出星点',
          en: 'The frame is too bright to separate stars from the sky'),
      AlignFailure.noMatch => tr(
          zh: '找不到与参考帧相符的星阵',
          en: 'No star pattern matches the reference frame'),
      AlignFailure.highResidual => tr(
          zh: '对齐误差过大(可能中途移动或换了镜头)',
          en: 'The fit is too loose — the phone moved a lot, or the lens changed'),
      AlignFailure.decodeFailed =>
        tr(zh: '这张照片无法解码', en: 'This photo could not be decoded'),
      AlignFailure.blurry => tr(
          zh: '星点比参考帧粗一倍以上(失焦、手抖或有薄云)',
          en: 'Stars are more than twice as fat as on the reference (defocus, shake or haze)'),
    };

/// One-line hint for what to do about a failure. The wedge is not "we told
/// you it failed" but "we told you what to change".
String alignFailureHint(AlignFailure f) => switch (f) {
      AlignFailure.sizeMismatch => tr(
          zh: '同一次拍摄里不要切换镜头或画幅比例。',
          en: 'Keep the same lens and aspect ratio across the burst.'),
      AlignFailure.tooLarge => tr(
          zh: '关掉相机的最高像素模式,或先把照片缩小后再叠。',
          en: 'Turn off the camera\'s highest-megapixel mode, or shrink the photos first.'),
      AlignFailure.tooFewMatches => tr(
          zh: '换一张星点更多的照片作参考帧,或把这帧勾掉。',
          en: 'Use a frame with more stars as the reference, or untick this one.'),
      AlignFailure.tooFewStars => tr(
          zh: '延长曝光、提高 ISO,或换一张星点更多的照片作参考帧。',
          en: 'Expose longer, raise the ISO, or pick a frame with more stars as the reference.'),
      AlignFailure.tooBright => tr(
          zh: '避开路灯与月亮,或缩短曝光。',
          en: 'Keep street lights and the moon out of frame, or shorten the exposure.'),
      AlignFailure.noMatch => tr(
          zh: '这帧可能拍的是别的方向,或者中间隔得太久。',
          en: 'This frame may point somewhere else, or too much time passed since the reference.'),
      AlignFailure.highResidual => tr(
          zh: '把手机架稳一点,或把这帧勾掉再叠一次。',
          en: 'Steady the phone, or untick this frame and stack again.'),
      AlignFailure.decodeFailed =>
        tr(zh: '换一张导出格式正常的照片。', en: 'Try a photo saved in a normal format.'),
      AlignFailure.blurry => tr(
          zh: '叠进去只会把成片糊掉;若整组都这样,换这帧作参考帧。',
          en: 'Stacking it would only smear the result; if the whole burst looks like this, make it the reference.'),
    };

/// Localise a whole-run failure.
String runFailureText(RunFailure f, String? detail) => switch (f) {
      RunFailure.referenceUnreadable => tr(
          zh: '参考帧读不出来,请换一张作参考帧。',
          en: 'The reference frame could not be read — pick another one.'),
      RunFailure.referenceTooLarge => tr(
          zh: '参考帧的像素太多,这台设备处理不了。关掉相机的最高像素模式,或先把照片缩小后再叠。',
          en: 'The reference frame has too many pixels for this device. Turn off the camera\'s highest-megapixel mode, or shrink the photos first.'),
      RunFailure.referenceTooFewStars => tr(
          zh: '参考帧上检出的星点太少,叠加无从对齐。请换一张星点更多的照片作参考帧。',
          en: 'Too few stars on the reference frame to align anything. Pick a frame with more stars as the reference.'),
      RunFailure.referenceTooBright => tr(
          zh: '参考帧太亮,分不出星点。请避开路灯和月亮,或换一张更暗的照片作参考帧。',
          en: 'The reference frame is too bright to find stars. Avoid street lights and the moon, or choose a darker frame.'),
      // Worded for both paths: in star-trail mode nothing is aligned by
      // design, and the frames that dropped out did so on decode or size.
      RunFailure.notEnoughAligned => tr(
          zh: '能用上的照片不足 2 张,没有可叠加的内容。看看下面每一帧的原因。',
          en: 'Fewer than two frames could be used, so there is nothing to stack. The per-frame reasons are below.'),
      RunFailure.diskFull => '${tr(zh: '存储空间不足,叠加中断。清理一些空间,或改用半分辨率再试。', en: 'Out of storage — the stack stopped. Free some space, or switch to half resolution.')}'
          '${detail == null || detail.isEmpty ? '' : '\n$detail'}',
      RunFailure.calibrationUnreadable => tr(
          zh: '校准帧一张都读不出来,叠加没有开始。请换一组暗场/平场照片,或先把校准关掉再叠。',
          en: 'None of the calibration frames could be read, so nothing was stacked. Pick another set of dark/flat shots, or turn calibration off.'),
      RunFailure.calibrationMismatch => tr(
          zh: '校准帧的画幅和这组照片不一致 —— 暗场和平场必须用同一台相机、同一个画幅比例拍。',
          en: 'The calibration frames are a different pixel size than this stack. Darks and flats must come from the same camera at the same aspect ratio.'),
      RunFailure.calibrationFlatTooDark => tr(
          zh: '平场帧几乎是全黑的,不能拿来做除法。平场要对着均匀的亮面拍(晨昏天空或白墙),不是盖着镜头盖拍。',
          en: 'The flat frames are almost black, so dividing by them is meaningless. Shoot flats against an evenly lit surface — twilight sky or a white wall — not with the lens cap on.'),
      RunFailure.unknown =>
        '${tr(zh: '叠加失败', en: 'Stacking failed')}${detail == null || detail.isEmpty ? '' : ': $detail'}',
    };

String stackModeLabel(StackMode m) => switch (m) {
      StackMode.mean => tr(zh: '平均叠加', en: 'Mean'),
      StackMode.median => tr(zh: '中值叠加', en: 'Median'),
      StackMode.kappaSigma => tr(zh: 'κ-σ 剪切', en: 'Kappa-sigma'),
      StackMode.max => tr(zh: '星轨(最大值)', en: 'Star trails'),
    };

/// The sentence under the mode chips: what this mode does, and what it costs.
String stackModeBlurb(StackMode m) => switch (m) {
      StackMode.mean => tr(
          zh: '平均:同样张数下降噪最多,但飞机和卫星会留下淡淡的痕迹。',
          en: 'Mean: the most noise reduction for a given number of frames, but aircraft and satellites leave a faint trace.'),
      StackMode.median => tr(
          zh: '中值:自动去掉只出现在少数帧里的东西,降噪略少一点。',
          en: 'Median: drops anything that only a few frames saw, at slightly less noise reduction.'),
      StackMode.kappaSigma => tr(
          zh: 'κ-σ 剪切:先算出这一像素的均值与标准差,把偏离超过 ${kKappa.toStringAsFixed(0)}σ 的值扔掉再平均,最多重复 $kKappaIterations 轮。既去掉飞机卫星,又保住大部分平均叠加的降噪 —— 八张以上效果最好。',
          en: 'Kappa-sigma: takes each pixel\'s mean and standard deviation, throws away anything more than ${kKappa.toStringAsFixed(0)}σ off it and averages the rest, up to $kKappaIterations times. Removes aircraft and satellites while keeping most of mean\'s noise reduction — best from about eight frames up.'),
      StackMode.max => tr(
          zh: '星轨:取每个像素最亮的一次,而且不做星点对齐 —— 地景不动,星星拉成弧线。需要固定机位的连拍,张数越多弧线越长。',
          en: 'Star trails: keeps the brightest value each pixel ever had, and skips star alignment — the ground stays put and the stars draw arcs. Needs a burst from a fixed position; the more frames, the longer the arc.'),
    };

String workScaleLabel(WorkScale s) => switch (s) {
      WorkScale.full => tr(zh: '全分辨率', en: 'Full resolution'),
      WorkScale.half => tr(zh: '半分辨率', en: 'Half resolution'),
    };

/// A titled tonal card holding one group of content.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  // 2026-12 observatory-log layout: a condensed section heading over flat
  // controls, no card.
  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(title, style: display(24, FontWeight.w600, color: c.ink))),
          ?trailing,
        ]),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }
}

/// Square-ish status tag (radius 2) on a soft tint.
class DsTag extends StatelessWidget {
  const DsTag(this.label, {super.key, this.color});
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final fg = color ?? c.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: color == null ? c.soft : fg.withValues(alpha: .14), borderRadius: BorderRadius.circular(DsRadius.control)),
      child: Text(label, style: sys(11, FontWeight.w600, color: fg)),
    );
  }
}

/// Per-frame residual bars: height = RMS residual (px), accent = used,
/// grey = dropped, faint = still pending. Real data from the run.
class ResidualBars extends StatelessWidget {
  const ResidualBars({super.key, required this.reports, required this.total, this.height = 64});
  final List<FrameReport> reports;
  final int total;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final n = math.max(total, reports.length);
    final vals = [for (final r in reports) r.ok && !r.unaligned ? math.max(r.rmsPixels, .04) : .35];
    final max = vals.fold<double>(.1, (a, b) => b > a ? b : a);
    final used = reports.where((r) => r.ok).length;
    final dropped = reports.where((r) => !r.ok).length;
    final pending = n - reports.length;
    final small = sys(10, FontWeight.w400, color: c.muted, tabular: true);
    return Semantics(
      label: tr(zh: '逐帧残差:$used 张可用,$dropped 张丢弃', en: 'Per-frame residuals: $used used, $dropped dropped'),
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: height,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Center(
                    child: AnimatedContainer(
                      duration: animMs(context, 180),
                      width: n > 16 ? 6 : 16,
                      height: i < reports.length ? (vals[i] / max * (height - 6)).clamp(4.0, height) : height * .35,
                      color: i >= reports.length
                          ? c.line
                          : reports[i].ok
                              ? c.accent
                              : c.muted,
                    ),
                  ),
                ),
            ]),
          ),
          Container(height: 1, color: c.line),
          const SizedBox(height: 4),
          if (n <= 16)
            Row(children: [
              for (var i = 0; i < n; i++) Expanded(child: Center(child: Text((i + 1).toString().padLeft(2, '0'), style: small))),
            ]),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Text(
                tr(
                  zh: '可用 $used · 丢弃 $dropped${pending > 0 ? ' · 待处理 $pending' : ''}',
                  en: '$used aligned · $dropped dropped${pending > 0 ? ' · $pending pending' : ''}',
                ),
                style: small,
              ),
            ),
            Text(tr(zh: 'RMS 残差 · 像素', en: 'RMS residual · px'), style: small),
          ]),
        ]),
      ),
    );
  }
}

/// A small file thumbnail, decoded at thumbnail size to keep memory low.
class FrameThumb extends StatelessWidget {
  const FrameThumb({super.key, required this.path, this.size = 56, this.radius = 2});
  final String path;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        color: cs.surfaceContainerHighest,
        child: Image.file(
          File(path),
          fit: BoxFit.cover,
          cacheWidth: (size * dpr).round(),
          gaplessPlayback: true,
          errorBuilder: (_, _, _) =>
              Icon(Icons.broken_image_outlined, color: cs.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// Colour for a per-frame quality score, legible on the ambient surface.
Color scoreColor(BuildContext context, int score) {
  final c = AstroColors.of(context);
  if (score >= 75) return c.ok;
  if (score >= 45) return c.warn;
  return c.bad;
}

/// A compact status tag (kept name: used across the frame screens).
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, this.label, this.child, required this.color, this.icon})
      : assert(label != null || child != null);
  final String? label;

  /// Replaces [label] — for a counting number ([CountUpText]) inside the tag.
  final Widget? child;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final style = sys(11, FontWeight.w600, color: color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(DsRadius.control),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
        if (child != null) DefaultTextStyle.merge(style: style, child: child!) else Text(label!, style: style),
      ]),
    );
  }
}

/// Motion helpers. Every animation in the app goes through [animMs] so the
/// system "reduce motion" switch turns the lot off at once.
Duration animMs(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: ms);

/// Press feedback for the primary buttons: the child scales to 0.96 while a
/// pointer is down (150 ms, standard easing) and springs back on release.
/// Uses a [Listener], not a gesture, so it never competes with the button's
/// own tap recogniser.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: widget.enabled ? (_) => _set(true) : null,
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: animMs(context, 150),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// A number that rolls from its previous value to the new one instead of
/// jumping: star counts, scores, percentages. Formats through [format] (an
/// integer by default) and takes any [Text] styling via [style].
class CountUpText extends StatelessWidget {
  const CountUpText(
    this.value, {
    super.key,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.decimals = 0,
    this.ms = 600,
    this.textAlign,
  });
  final num value;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final int decimals;
  final int ms;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: animMs(context, ms),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(
        '$prefix${decimals == 0 ? v.round().toString() : v.toStringAsFixed(decimals)}$suffix',
        style: style,
        textAlign: textAlign,
      ),
    );
  }
}

/// Fade + rise entrance for list items, staggered by [index]. Cheap enough
/// for a whole report page; the stagger is capped so item 30 does not wait
/// three seconds to show up.
class RiseIn extends StatelessWidget {
  const RiseIn({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    final delay = math.min(index, 8) * 45;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: animMs(context, 260 + delay),
      curve: Interval(delay / (260 + delay), 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 10), child: child),
      ),
    );
  }
}

/// Snackbar helper that never stacks.
void showNotice(BuildContext context, String msg, {SnackBarAction? action}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(
        SnackBar(content: Text(msg), action: action, duration: const Duration(seconds: 6)));
}

/// Turn a packed RGB buffer into a paintable image without going through an
/// encoder — the tone sliders repaint on every drag.
Future<ui.Image> rgbToUiImage(Uint8List rgb, int width, int height) {
  final rgba = Uint8List(width * height * 4);
  var s = 0;
  var d = 0;
  while (s < rgb.length) {
    rgba[d++] = rgb[s++];
    rgba[d++] = rgb[s++];
    rgba[d++] = rgb[s++];
    rgba[d++] = 255;
  }
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, width, height, ui.PixelFormat.rgba8888, completer.complete);
  return completer.future;
}
