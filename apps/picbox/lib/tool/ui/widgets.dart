import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../app_theme.dart';
import 'ds_tokens.dart';
import '../engine/resize_math.dart';
import '../models.dart';

/// Title / subtitle / icon / accent for each tool. One place, so the home
/// grid, the tool screen header and the result screen agree.
class ToolMeta {
  const ToolMeta(this.kind, this.icon, this.color);
  final ToolKind kind;
  final IconData icon;
  final Color color;

  String get title => switch (kind) {
        ToolKind.compress => tr(zh: '压缩到指定大小', en: 'Compress to size'),
        ToolKind.resize => tr(zh: '缩放与转换', en: 'Resize & convert'),
        ToolKind.convert => tr(zh: '转换格式', en: 'Convert format'),
        ToolKind.crop => tr(zh: '裁剪与旋转', en: 'Crop & rotate'),
        ToolKind.metadata => tr(zh: '去除照片元数据', en: 'Remove photo metadata'),
        ToolKind.watermark => tr(zh: '水印', en: 'Watermark'),
      };

  String get subtitle => switch (kind) {
        ToolKind.compress => tr(zh: '指定大小或画质,批量减肥', en: 'Target size or quality, in batches'),
        ToolKind.resize => tr(zh: '按像素、百分比或最长边', en: 'By pixels, percent or longest side'),
        ToolKind.convert => tr(zh: 'JPEG · PNG · WebP · HEIC', en: 'JPEG · PNG · WebP · HEIC'),
        ToolKind.crop => tr(zh: '比例预设,旋转翻转', en: 'Ratio presets, rotate & flip'),
        ToolKind.metadata => tr(zh: '查看并清除 EXIF / GPS', en: 'Inspect & remove EXIF / GPS'),
        ToolKind.watermark => tr(zh: '文字水印,单个或平铺', en: 'Text mark, single or tiled'),
      };

  /// Primary-button label for a batch of [n].
  String action(int n) => switch (kind) {
        ToolKind.compress => tr(zh: '压缩 $n 张', en: 'Compress $n ${n == 1 ? 'photo' : 'photos'}'),
        ToolKind.resize => tr(zh: '缩放 $n 张', en: 'Resize $n ${n == 1 ? 'photo' : 'photos'}'),
        ToolKind.convert => tr(zh: '转换 $n 张', en: 'Convert $n ${n == 1 ? 'photo' : 'photos'}'),
        ToolKind.crop => tr(zh: '裁剪 $n 张', en: 'Crop $n ${n == 1 ? 'photo' : 'photos'}'),
        ToolKind.metadata => tr(zh: '清除 $n 张的元数据', en: 'Remove from $n ${n == 1 ? 'photo' : 'photos'}'),
        ToolKind.watermark => tr(zh: '给 $n 张加水印', en: 'Watermark $n ${n == 1 ? 'photo' : 'photos'}'),
      };

  /// Output file suffix, ASCII.
  String get suffix => switch (kind) {
        ToolKind.compress => 'compressed',
        ToolKind.resize => 'resized',
        ToolKind.convert => 'converted',
        ToolKind.crop => 'cropped',
        ToolKind.metadata => 'clean',
        ToolKind.watermark => 'watermarked',
      };

  static ToolMeta of(ToolKind k) => switch (k) {
        ToolKind.compress => const ToolMeta(ToolKind.compress, Icons.compress_rounded, ToolColors.compress),
        ToolKind.resize => const ToolMeta(ToolKind.resize, Icons.photo_size_select_large_rounded, ToolColors.resize),
        ToolKind.convert => const ToolMeta(ToolKind.convert, Icons.swap_horiz_rounded, ToolColors.convert),
        ToolKind.crop => const ToolMeta(ToolKind.crop, Icons.crop_rotate_rounded, ToolColors.crop),
        ToolKind.metadata => const ToolMeta(ToolKind.metadata, Icons.shield_outlined, ToolColors.metadata),
        ToolKind.watermark => const ToolMeta(ToolKind.watermark, Icons.branding_watermark_outlined, ToolColors.watermark),
      };
}

/// One group of options: a section heading over its controls (no card —
/// the 2026-12 workbench layout is flat).
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.child, this.trailing, this.padding});
  final String title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Padding(
      padding: padding ?? const EdgeInsets.only(top: 6, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: Text(title, style: display(21, FontWeight.w700, color: c.ink))),
            ?trailing,
          ]),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Square option chip: line border; selected = soft fill + accent border.
class GridChip extends StatelessWidget {
  const GridChip({super.key, required this.label, required this.selected, required this.onTap, this.locked = false, this.expand = false});
  final String label;
  final bool selected;
  final bool locked;
  final bool expand;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 44, minWidth: 52),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.soft : c.paper,
            border: Border.all(color: selected ? c.accent : c.line, width: selected ? 1.5 : 1),
          ),
          child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sys(14, selected ? FontWeight.w600 : FontWeight.w400, color: selected ? c.accent : c.ink, tabular: true)),
            ),
            if (locked) ...[const SizedBox(width: 4), Icon(Icons.lock_outline, size: 13, color: c.muted)],
          ]),
        ),
      ),
    );
  }
}

/// Slider with a small label on the left and the current value on the right.
class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
    this.divisions,
  });
  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              label: display,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact integer field with a unit suffix; empty text means null.
class IntField extends StatefulWidget {
  const IntField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.suffix,
    this.min = 1,
    this.max = 100000,
    this.enabled = true,
  });
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;
  final String? suffix;
  final int min;
  final int max;
  final bool enabled;

  @override
  State<IntField> createState() => _IntFieldState();
}

class _IntFieldState extends State<IntField> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.value?.toString() ?? '');
  late final FocusNode _focus = FocusNode()..addListener(_onFocusChanged);

  // The value handed up is clamped on every keystroke, so while the user is
  // typing the text and the value legitimately differ: "1" on the way to
  // "1080" is reported as the minimum. Writing the clamped value back into
  // the field at that point made it impossible to type anything that starts
  // below the minimum, or to clear the field. The text is only brought back
  // in line once editing is over.
  void _onFocusChanged() {
    if (!_focus.hasFocus) _syncText();
  }

  void _syncText() {
    final t = widget.value?.toString() ?? '';
    if (t != _ctrl.text) _ctrl.text = t;
  }

  @override
  void didUpdateWidget(IntField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus) _syncText();
  }

  @override
  void dispose() {
    _focus.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      focusNode: _focus,
      enabled: widget.enabled,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
      decoration: InputDecoration(labelText: widget.label, suffixText: widget.suffix),
      onChanged: (s) {
        final v = int.tryParse(s);
        widget.onChanged(v?.clamp(widget.min, widget.max));
      },
    );
  }
}

/// Single-select chip row.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (v, label) in options) GridChip(label: label, selected: v == value, onTap: () => onChanged(v)),
      ],
    );
  }
}

/// A small file thumbnail, decoded at thumbnail size to keep memory low.
class ImageThumb extends StatelessWidget {
  const ImageThumb({super.key, required this.path, this.size = 72, this.radius = 0});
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
          errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, color: cs.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// `4000×3000 · 3.2 MB · JPEG`
String describeImage(SourceImage s) =>
    '${s.width}×${s.height} · ${formatBytes(s.bytes)} · ${s.shownFormat.label}';

/// Format picker row shared by compress / resize / convert. WebP is a Pro
/// choice: the chip stays visible so the user learns it exists, and tapping
/// it opens the Pro sheet instead of silently selecting it.
class FormatChoice extends StatelessWidget {
  const FormatChoice({
    super.key,
    required this.value,
    required this.onChanged,
    required this.pro,
    required this.onProNeeded,
    this.allowSame = false,
  });

  /// null = keep the source format (only when [allowSame]).
  final ImageFormat? value;
  final ValueChanged<ImageFormat?> onChanged;
  final bool pro;
  final VoidCallback onProNeeded;
  final bool allowSame;

  @override
  Widget build(BuildContext context) {
    Widget chip(ImageFormat? f, String label, {bool locked = false}) => GridChip(
          label: locked ? '$label · Pro' : label,
          selected: f == value,
          onTap: () => locked ? onProNeeded() : onChanged(f),
        );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (allowSame) chip(null, tr(zh: '保持原格式', en: 'Keep format')),
        chip(ImageFormat.jpeg, 'JPEG'),
        chip(ImageFormat.png, 'PNG'),
        chip(ImageFormat.webp, 'WebP', locked: !pro),
      ],
    );
  }
}

/// Quality slider used wherever a lossy format is written.
class QualitySlider extends StatelessWidget {
  const QualitySlider({super.key, required this.value, required this.onChanged, this.enabled = true});
  final int value;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: IgnorePointer(
        ignoring: !enabled,
        child: LabeledSlider(
          label: tr(zh: '画质', en: 'Quality'),
          value: value.toDouble(),
          min: 10,
          max: 100,
          divisions: 90,
          display: '$value',
          onChanged: (v) => onChanged(v.round()),
        ),
      ),
    );
  }
}

/// Switch row: label (and optional subtitle) with a switch, ruled below.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.label, required this.value, required this.onChanged, this.subtitle});
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: sys(15, FontWeight.w400, color: c.ink)),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: sys(12, FontWeight.w400, color: c.muted)),
              ],
            ]),
          ),
          Switch.adaptive(value: value, onChanged: onChanged),
        ]),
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
    ..showSnackBar(SnackBar(content: Text(msg), action: action, duration: const Duration(seconds: 5)));
}

/// Before/after byte bars: grey track = before, accent = after, per image,
/// scaled to the largest "before". Data only — never invented progress.
class ByteBars extends StatelessWidget {
  const ByteBars({super.key, required this.pairs, this.compact = false});
  final List<(int, int)> pairs;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    if (pairs.isEmpty) return const SizedBox.shrink();
    final maxB = pairs.map((p) => p.$1).reduce((a, b) => a > b ? a : b).clamp(1, 1 << 62);
    final label = sys(compact ? 7 : 9, FontWeight.w400, color: c.muted, tabular: true);
    return Semantics(
      label: tr(zh: '每张图处理前后的大小', en: 'Size before and after for each image'),
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < pairs.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: compact ? 6 : 8),
              child: Row(children: [
                SizedBox(width: compact ? 40 : 54, child: Text(tr(zh: '图 ${i + 1}', en: 'Image ${i + 1}'), style: label)),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final w = box.maxWidth;
                      final bw = w * pairs[i].$1 / maxB;
                      final aw = w * (pairs[i].$2 / maxB).clamp(0.0, 1.0);
                      return SizedBox(
                        height: compact ? 7 : 9,
                        child: Stack(children: [
                          Container(width: bw, color: c.line),
                          Container(width: aw.clamp(1.0, w), color: c.accent),
                        ]),
                      );
                    },
                  ),
                ),
                SizedBox(
                  width: compact ? 30 : 40,
                  child: Text((pairs[i].$2 / (1024 * 1024)).toStringAsFixed(2), textAlign: TextAlign.right, style: label),
                ),
              ]),
            ),
          Padding(
            padding: EdgeInsets.only(left: compact ? 40 : 54),
            child: Text(tr(zh: '灰:处理前 · 绿:处理后 · MB', en: 'Grey: before · Green: after · MB'), style: label),
          ),
        ]),
      ),
    );
  }
}


/// What a finished batch did, in the tool's own terms. Only compression and
/// resizing are about file size; a crop, a format change, stripped metadata
/// or a watermark must not be reported as "saved X MB".
String doneHeadline(ToolKind kind, int n) => switch (kind) {
      ToolKind.compress => tr(zh: '已压缩 $n 张。', en: 'Compressed $n ${n == 1 ? 'photo' : 'photos'}.'),
      ToolKind.resize => tr(zh: '已缩放 $n 张。', en: 'Resized $n ${n == 1 ? 'photo' : 'photos'}.'),
      ToolKind.convert => tr(zh: '已转换 $n 张。', en: 'Converted $n ${n == 1 ? 'photo' : 'photos'}.'),
      ToolKind.crop => tr(zh: '已裁剪 $n 张。', en: 'Cropped $n ${n == 1 ? 'photo' : 'photos'}.'),
      ToolKind.metadata => tr(zh: '已清除 $n 张的元数据。', en: 'Metadata removed from $n ${n == 1 ? 'photo' : 'photos'}.'),
      ToolKind.watermark => tr(zh: '已加水印 $n 张。', en: 'Watermarked $n ${n == 1 ? 'photo' : 'photos'}.'),
    };

/// Whether the result is judged by file size (bars, −% badge).
bool isSizeTool(ToolKind kind) => kind == ToolKind.compress || kind == ToolKind.resize;
