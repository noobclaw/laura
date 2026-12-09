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
        ToolKind.compress => tr(zh: '压缩到指定大小', en: 'Compress to size', zht: '壓縮到指定大小', ja: '容量を指定して圧縮', ko: '용량 지정 압축', de: 'Auf Zielgröße komprimieren', fr: 'Compresser à une taille', es: 'Comprimir a un tamaño', pt: 'Comprimir para um tamanho', it: 'Comprimi a una dimensione'),
        ToolKind.resize => tr(zh: '缩放与转换', en: 'Resize & convert', zht: '縮放與轉換', ja: 'リサイズ・変換', ko: '크기 조정·변환', de: 'Skalieren & konvertieren', fr: 'Redimensionner et convertir', es: 'Redimensionar y convertir', pt: 'Redimensionar e converter', it: 'Ridimensiona e converti'),
        ToolKind.convert => tr(zh: '转换格式', en: 'Convert format', zht: '轉換格式', ja: '形式を変換', ko: '형식 변환', de: 'Format konvertieren', fr: 'Convertir le format', es: 'Convertir formato', pt: 'Converter formato', it: 'Converti formato'),
        ToolKind.crop => tr(zh: '裁剪与旋转', en: 'Crop & rotate', zht: '裁切與旋轉', ja: '切り抜き・回転', ko: '자르기·회전', de: 'Zuschneiden & drehen', fr: 'Recadrer et pivoter', es: 'Recortar y girar', pt: 'Cortar e girar', it: 'Ritaglia e ruota'),
        ToolKind.metadata => tr(zh: '去除照片元数据', en: 'Remove photo metadata', zht: '移除照片中繼資料', ja: 'メタデータを削除', ko: '메타데이터 제거', de: 'Metadaten entfernen', fr: 'Supprimer les métadonnées', es: 'Quitar metadatos', pt: 'Remover metadados', it: 'Rimuovi metadati'),
        ToolKind.watermark => tr(zh: '水印', en: 'Watermark', zht: '浮水印', ja: '透かし', ko: '워터마크', de: 'Wasserzeichen', fr: 'Filigrane', es: 'Marca de agua', pt: 'Marca d’água', it: 'Filigrana'),
      };

  String get subtitle => switch (kind) {
        ToolKind.compress => tr(zh: '指定大小或画质,批量减肥', en: 'Target size or quality, in batches', zht: '指定大小或畫質,批次瘦身', ja: 'サイズか画質を指定して一括で', ko: '용량이나 화질 지정, 일괄 처리', de: 'Zielgröße oder Qualität, im Stapel', fr: 'Taille cible ou qualité, par lots', es: 'Tamaño objetivo o calidad, por lotes', pt: 'Tamanho-alvo ou qualidade, em lote', it: 'Dimensione o qualità, in blocco'),
        ToolKind.resize => tr(zh: '按像素、百分比或最长边', en: 'By pixels, percent or longest side', zht: '依像素、百分比或最長邊', ja: 'ピクセル・割合・長辺で', ko: '픽셀, 비율, 긴 변 기준', de: 'Nach Pixeln, Prozent oder langer Seite', fr: 'En pixels, en % ou côté long', es: 'Por píxeles, porcentaje o lado largo', pt: 'Por pixels, percentual ou lado maior', it: 'Per pixel, percentuale o lato lungo'),
        ToolKind.convert => tr(zh: 'JPEG · PNG · WebP · HEIC', en: 'JPEG · PNG · WebP · HEIC', zht: 'JPEG · PNG · WebP · HEIC', ja: 'JPEG · PNG · WebP · HEIC', ko: 'JPEG · PNG · WebP · HEIC', de: 'JPEG · PNG · WebP · HEIC', fr: 'JPEG · PNG · WebP · HEIC', es: 'JPEG · PNG · WebP · HEIC', pt: 'JPEG · PNG · WebP · HEIC', it: 'JPEG · PNG · WebP · HEIC'),
        ToolKind.crop => tr(zh: '比例预设,旋转翻转', en: 'Ratio presets, rotate & flip', zht: '比例預設、旋轉翻轉', ja: '比率プリセット・回転・反転', ko: '비율 프리셋, 회전·뒤집기', de: 'Formate, drehen & spiegeln', fr: 'Formats, rotation et miroir', es: 'Proporciones, girar y voltear', pt: 'Proporções, girar e espelhar', it: 'Formati, ruota e rifletti'),
        ToolKind.metadata => tr(zh: '查看并清除 EXIF / GPS', en: 'Inspect & remove EXIF / GPS', zht: '查看並清除 EXIF / GPS', ja: 'EXIF / GPS を確認して削除', ko: 'EXIF / GPS 확인 및 제거', de: 'EXIF / GPS prüfen & entfernen', fr: 'Voir et supprimer EXIF / GPS', es: 'Ver y quitar EXIF / GPS', pt: 'Ver e remover EXIF / GPS', it: 'Vedi e rimuovi EXIF / GPS'),
        ToolKind.watermark => tr(zh: '文字水印,单个或平铺', en: 'Text mark, single or tiled', zht: '文字浮水印,單個或平鋪', ja: '文字の透かし、1か所かタイル', ko: '문구 워터마크, 한 개 또는 바둑판', de: 'Text, einzeln oder gekachelt', fr: 'Texte, unique ou en mosaïque', es: 'Texto, único o en mosaico', pt: 'Texto, único ou em mosaico', it: 'Testo, singola o ripetuta'),
      };

  /// Primary-button label for a batch of [n].
  String action(int n) => switch (kind) {
        ToolKind.compress => tr(zh: '压缩 $n 张', en: 'Compress $n ${n == 1 ? 'photo' : 'photos'}', zht: '壓縮 $n 張', ja: '$n枚を圧縮', ko: '$n장 압축', de: '$n ${n == 1 ? 'Foto' : 'Fotos'} komprimieren', fr: 'Compresser $n ${n <= 1 ? 'photo' : 'photos'}', es: 'Comprimir $n ${n == 1 ? 'foto' : 'fotos'}', pt: 'Comprimir $n ${n == 1 ? 'foto' : 'fotos'}', it: 'Comprimi $n foto'),
        ToolKind.resize => tr(zh: '缩放 $n 张', en: 'Resize $n ${n == 1 ? 'photo' : 'photos'}', zht: '縮放 $n 張', ja: '$n枚をリサイズ', ko: '$n장 크기 조정', de: '$n ${n == 1 ? 'Foto' : 'Fotos'} skalieren', fr: 'Redimensionner $n ${n <= 1 ? 'photo' : 'photos'}', es: 'Redimensionar $n ${n == 1 ? 'foto' : 'fotos'}', pt: 'Redimensionar $n ${n == 1 ? 'foto' : 'fotos'}', it: 'Ridimensiona $n foto'),
        ToolKind.convert => tr(zh: '转换 $n 张', en: 'Convert $n ${n == 1 ? 'photo' : 'photos'}', zht: '轉換 $n 張', ja: '$n枚を変換', ko: '$n장 변환', de: '$n ${n == 1 ? 'Foto' : 'Fotos'} konvertieren', fr: 'Convertir $n ${n <= 1 ? 'photo' : 'photos'}', es: 'Convertir $n ${n == 1 ? 'foto' : 'fotos'}', pt: 'Converter $n ${n == 1 ? 'foto' : 'fotos'}', it: 'Converti $n foto'),
        ToolKind.crop => tr(zh: '裁剪 $n 张', en: 'Crop $n ${n == 1 ? 'photo' : 'photos'}', zht: '裁切 $n 張', ja: '$n枚を切り抜き', ko: '$n장 자르기', de: '$n ${n == 1 ? 'Foto' : 'Fotos'} zuschneiden', fr: 'Recadrer $n ${n <= 1 ? 'photo' : 'photos'}', es: 'Recortar $n ${n == 1 ? 'foto' : 'fotos'}', pt: 'Cortar $n ${n == 1 ? 'foto' : 'fotos'}', it: 'Ritaglia $n foto'),
        ToolKind.metadata => tr(zh: '清除 $n 张的元数据', en: 'Remove from $n ${n == 1 ? 'photo' : 'photos'}', zht: '清除 $n 張的中繼資料', ja: '$n枚のメタデータを削除', ko: '$n장의 메타데이터 제거', de: 'Bei $n ${n == 1 ? 'Foto' : 'Fotos'} entfernen', fr: 'Nettoyer $n ${n <= 1 ? 'photo' : 'photos'}', es: 'Quitar de $n ${n == 1 ? 'foto' : 'fotos'}', pt: 'Remover de $n ${n == 1 ? 'foto' : 'fotos'}', it: 'Rimuovi da $n foto'),
        ToolKind.watermark => tr(zh: '给 $n 张加水印', en: 'Watermark $n ${n == 1 ? 'photo' : 'photos'}', zht: '為 $n 張加浮水印', ja: '$n枚に透かしを入れる', ko: '$n장에 워터마크', de: '$n ${n == 1 ? 'Foto' : 'Fotos'} markieren', fr: 'Filigraner $n ${n <= 1 ? 'photo' : 'photos'}', es: 'Marcar $n ${n == 1 ? 'foto' : 'fotos'}', pt: 'Marcar $n ${n == 1 ? 'foto' : 'fotos'}', it: 'Applica a $n foto'),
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
        if (allowSame) chip(null, tr(zh: '保持原格式', en: 'Keep format', zht: '保持原格式', ja: '形式を維持', ko: '원래 형식 유지', de: 'Format behalten', fr: 'Garder le format', es: 'Mantener formato', pt: 'Manter formato', it: 'Mantieni formato')),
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
          label: tr(zh: '画质', en: 'Quality', zht: '畫質', ja: '画質', ko: '화질', de: 'Qualität', fr: 'Qualité', es: 'Calidad', pt: 'Qualidade', it: 'Qualità'),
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
      label: tr(zh: '每张图处理前后的大小', en: 'Size before and after for each image', zht: '每張照片處理前後的大小', ja: '各画像の処理前後のサイズ', ko: '이미지별 처리 전후 용량', de: 'Größe vorher und nachher je Bild', fr: 'Taille avant et après pour chaque image', es: 'Tamaño antes y después de cada imagen', pt: 'Tamanho antes e depois de cada imagem', it: 'Dimensione prima e dopo di ogni immagine'),
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < pairs.length; i++)
            Padding(
              padding: EdgeInsets.only(bottom: compact ? 6 : 8),
              child: Row(children: [
                SizedBox(width: compact ? 40 : 54, child: Text(tr(zh: '图 ${i + 1}', en: 'Image ${i + 1}', zht: '圖 ${i + 1}', ja: '画像 ${i + 1}', ko: '이미지 ${i + 1}', de: 'Bild ${i + 1}', fr: 'Image ${i + 1}', es: 'Imagen ${i + 1}', pt: 'Imagem ${i + 1}', it: 'Immagine ${i + 1}'), style: label)),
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
                  child: Text(fmtDecimal(pairs[i].$2 / (1024 * 1024), 2), textAlign: TextAlign.right, style: label),
                ),
              ]),
            ),
          Padding(
            padding: EdgeInsets.only(left: compact ? 40 : 54),
            child: Text(tr(zh: '灰:处理前 · 绿:处理后 · MB', en: 'Grey: before · Green: after · MB', zht: '灰:處理前 · 綠:處理後 · MB', ja: 'グレー:処理前 · 緑:処理後 · MB', ko: '회색: 전 · 초록: 후 · MB', de: 'Grau: vorher · Grün: nachher · MB', fr: 'Gris : avant · Vert : après · Mo', es: 'Gris: antes · Verde: después · MB', pt: 'Cinza: antes · Verde: depois · MB', it: 'Grigio: prima · Verde: dopo · MB'), style: label),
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
      ToolKind.compress => tr(zh: '已压缩 $n 张。', en: 'Compressed $n ${n == 1 ? 'photo' : 'photos'}.', zht: '已壓縮 $n 張。', ja: '$n枚を圧縮しました。', ko: '$n장을 압축했습니다.', de: '$n ${n == 1 ? 'Foto' : 'Fotos'} komprimiert.', fr: '$n ${n <= 1 ? 'photo compressée' : 'photos compressées'}.', es: '$n ${n == 1 ? 'foto comprimida' : 'fotos comprimidas'}.', pt: '$n ${n == 1 ? 'foto comprimida' : 'fotos comprimidas'}.', it: '$n foto ${n == 1 ? 'compressa' : 'compresse'}.'),
      ToolKind.resize => tr(zh: '已缩放 $n 张。', en: 'Resized $n ${n == 1 ? 'photo' : 'photos'}.', zht: '已縮放 $n 張。', ja: '$n枚をリサイズしました。', ko: '$n장의 크기를 조정했습니다.', de: '$n ${n == 1 ? 'Foto' : 'Fotos'} skaliert.', fr: '$n ${n <= 1 ? 'photo redimensionnée' : 'photos redimensionnées'}.', es: '$n ${n == 1 ? 'foto redimensionada' : 'fotos redimensionadas'}.', pt: '$n ${n == 1 ? 'foto redimensionada' : 'fotos redimensionadas'}.', it: '$n foto ${n == 1 ? 'ridimensionata' : 'ridimensionate'}.'),
      ToolKind.convert => tr(zh: '已转换 $n 张。', en: 'Converted $n ${n == 1 ? 'photo' : 'photos'}.', zht: '已轉換 $n 張。', ja: '$n枚を変換しました。', ko: '$n장을 변환했습니다.', de: '$n ${n == 1 ? 'Foto' : 'Fotos'} konvertiert.', fr: '$n ${n <= 1 ? 'photo convertie' : 'photos converties'}.', es: '$n ${n == 1 ? 'foto convertida' : 'fotos convertidas'}.', pt: '$n ${n == 1 ? 'foto convertida' : 'fotos convertidas'}.', it: '$n foto ${n == 1 ? 'convertita' : 'convertite'}.'),
      ToolKind.crop => tr(zh: '已裁剪 $n 张。', en: 'Cropped $n ${n == 1 ? 'photo' : 'photos'}.', zht: '已裁切 $n 張。', ja: '$n枚を切り抜きました。', ko: '$n장을 잘랐습니다.', de: '$n ${n == 1 ? 'Foto' : 'Fotos'} zugeschnitten.', fr: '$n ${n <= 1 ? 'photo recadrée' : 'photos recadrées'}.', es: '$n ${n == 1 ? 'foto recortada' : 'fotos recortadas'}.', pt: '$n ${n == 1 ? 'foto cortada' : 'fotos cortadas'}.', it: '$n foto ${n == 1 ? 'ritagliata' : 'ritagliate'}.'),
      ToolKind.metadata => tr(zh: '已清除 $n 张的元数据。', en: 'Metadata removed from $n ${n == 1 ? 'photo' : 'photos'}.', zht: '已清除 $n 張的中繼資料。', ja: '$n枚のメタデータを削除しました。', ko: '$n장의 메타데이터를 제거했습니다.', de: 'Metadaten aus $n ${n == 1 ? 'Foto' : 'Fotos'} entfernt.', fr: 'Métadonnées supprimées de $n ${n <= 1 ? 'photo' : 'photos'}.', es: 'Metadatos quitados de $n ${n == 1 ? 'foto' : 'fotos'}.', pt: 'Metadados removidos de $n ${n == 1 ? 'foto' : 'fotos'}.', it: 'Metadati rimossi da $n foto.'),
      ToolKind.watermark => tr(zh: '已加水印 $n 张。', en: 'Watermarked $n ${n == 1 ? 'photo' : 'photos'}.', zht: '已為 $n 張加上浮水印。', ja: '$n枚に透かしを入れました。', ko: '$n장에 워터마크를 넣었습니다.', de: 'Wasserzeichen auf $n ${n == 1 ? 'Foto' : 'Fotos'}.', fr: 'Filigrane ajouté à $n ${n <= 1 ? 'photo' : 'photos'}.', es: 'Marca de agua en $n ${n == 1 ? 'foto' : 'fotos'}.', pt: 'Marca d’água em $n ${n == 1 ? 'foto' : 'fotos'}.', it: 'Filigrana applicata a $n foto.'),
    };

/// Whether the result is judged by file size (bars, −% badge).
bool isSizeTool(ToolKind kind) => kind == ToolKind.compress || kind == ToolKind.resize;
