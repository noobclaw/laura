import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../engine/jobs.dart';
import '../engine/watermark_math.dart';
import '../models.dart';
import '../pro.dart';
import '../store.dart';
import 'tool_flow.dart';
import 'widgets.dart';

const List<(int, String)> _colorChoices = [
  (0xFFFFFFFF, 'white'),
  (0xFF000000, 'black'),
  (0xFFE53935, 'red'),
  (0xFFFDD835, 'yellow'),
  (0xFF0F8B8D, 'teal'),
];

/// Text watermark, single (9 anchors) or tiled, with a live preview that
/// uses the very same placement maths as the export.
class WatermarkScreen extends StatefulWidget {
  const WatermarkScreen({super.key, required this.store});
  final PicboxStore store;

  @override
  State<WatermarkScreen> createState() => _WatermarkScreenState();
}

class _WatermarkScreenState extends State<WatermarkScreen> {
  WatermarkSpec _spec = const WatermarkSpec();
  late final TextEditingController _text;
  int _quality = 92;
  bool _keepExif = false;

  static const _key = 'watermark';

  @override
  void initState() {
    super.initState();
    final s = widget.store.settingsFor(_key);
    if (s != null) {
      _spec = WatermarkSpec.fromJson(Map<String, dynamic>.from(s['spec'] as Map? ?? const {}));
      _quality = (s['quality'] as num?)?.toInt() ?? 92;
      _keepExif = s['keepExif'] as bool? ?? false;
    }
    _text = TextEditingController(text: _spec.text);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _remember() => widget.store.rememberSettings(_key, {'spec': _spec.toJson(), 'quality': _quality, 'keepExif': _keepExif});

  void _set(WatermarkSpec s) => setState(() => _spec = s);

  Future<void> _savePreset() async {
    if (!widget.store.pro) {
      await showProSheet(context, reason: tr(zh: '保存水印预设是 Pro 功能。', en: 'Watermark presets are a Pro feature.', zht: '儲存浮水印預設是 Pro 功能。', ja: '透かしプリセットは Pro の機能です。', ko: '워터마크 프리셋은 Pro 기능입니다.', de: 'Wasserzeichen-Vorlagen sind eine Pro-Funktion.', fr: 'Les préréglages de filigrane sont une fonction Pro.', es: 'Los preajustes de marca de agua son una función Pro.', pt: 'Predefinições de marca d’água são um recurso Pro.', it: 'I preset di filigrana sono una funzione Pro.'));
      return;
    }
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => _PresetNameDialog(initial: _spec.text.length > 12 ? _spec.text.substring(0, 12) : _spec.text),
    );
    if (name == null || name.isEmpty || !mounted) return;
    widget.store.addPreset(WatermarkPreset(name: name, spec: _spec));
    setState(() {});
    showNotice(context, tr(zh: '已保存预设「$name」', en: 'Preset "$name" saved', zht: '已儲存預設「$name」', ja: 'プリセット「$name」を保存しました', ko: '프리셋 ‘$name’ 저장됨', de: 'Vorlage „$name“ gespeichert', fr: 'Préréglage « $name » enregistré', es: 'Preajuste «$name» guardado', pt: 'Predefinição “$name” salva', it: 'Preset «$name» salvato'));
  }

  Future<JobResult> _runOne(SourceImage src, RunContext ctx) async {
    final fmt = src.format == ImageFormat.heic || !src.format.writable ? ImageFormat.jpeg : src.format;
    final path = ctx.pathFor(src, fmt.extension);
    final short = math.min(src.width, src.height);
    final fontPx = watermarkFontPx(short, _spec.sizePercent);
    final margin = watermarkMarginPx(short, _spec.marginPercent);
    final sprite = await renderTextSprite(
      text: _spec.text,
      fontPx: fontPx.toDouble(),
      color: Color(_spec.colorArgb),
      shadow: _spec.shadow,
      maxWidth: math.max(fontPx.toDouble(), (src.width - margin * 2).toDouble()),
    );
    final tmp = fmt == ImageFormat.webp ? '$path.png' : path;
    final out = await runDartJob(DartJobSpec(
      inputPath: src.path,
      outputPath: tmp,
      format: fmt,
      quality: _quality,
      keepMetadata: _keepExif,
      edit: DartEdit(
        watermark: WatermarkJob(rgba: sprite.rgba, width: sprite.width, height: sprite.height, spec: _spec),
        fillWhiteIfAlpha: fmt == ImageFormat.jpeg,
      ),
    ));
    var bytes = out.bytes;
    if (fmt == ImageFormat.webp) {
      final webp = await pngToWebp(tmp, _quality);
      await File(path).writeAsBytes(webp, flush: true);
      bytes = webp.length;
      try {
        await File(tmp).delete();
      } catch (_) {}
    }
    return JobResult(
      source: src,
      outputPath: path,
      outputBytes: bytes,
      outputWidth: out.width,
      outputHeight: out.height,
      outputFormat: fmt,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final presets = widget.store.presets;
    return ToolScaffold(
      kind: ToolKind.watermark,
      store: widget.store,
      runOne: _runOne,
      onBeforeRun: _remember,
      blocker: _spec.text.trim().isEmpty ? tr(zh: '请输入水印文字', en: 'Enter the watermark text', zht: '請輸入浮水印文字', ja: '透かしの文字を入力してください', ko: '워터마크 문구를 입력하세요', de: 'Text für das Wasserzeichen eingeben', fr: 'Saisissez le texte du filigrane', es: 'Escribe el texto de la marca de agua', pt: 'Digite o texto da marca d’água', it: 'Inserisci il testo della filigrana') : null,
      preview: (context, images) {
        final s = images.first;
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            color: Colors.black,
            child: AspectRatio(
              aspectRatio: math.max(0.6, math.min(1.8, s.width / s.height)),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(File(s.path), fit: BoxFit.contain, cacheWidth: 1200, gaplessPlayback: true),
                  LayoutBuilder(
                    builder: (context, c) {
                      // Fit the image box inside the preview the way BoxFit.contain does.
                      final box = Size(c.maxWidth, c.maxHeight);
                      final scale = math.min(box.width / s.width, box.height / s.height);
                      final imgSize = Size(s.width * scale, s.height * scale);
                      final offset = Offset((box.width - imgSize.width) / 2, (box.height - imgSize.height) / 2);
                      return CustomPaint(
                        painter: _PreviewPainter(spec: _spec, imageSize: imgSize, offset: offset, imageShortPx: math.min(s.width, s.height)),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
      options: (context, images) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            title: tr(zh: '文字', en: 'Text', zht: '文字', ja: 'テキスト', ko: '문구', de: 'Text', fr: 'Texte', es: 'Texto', pt: 'Texto', it: 'Testo'),
            trailing: TextButton.icon(
              onPressed: _savePreset,
              icon: Icon(widget.store.pro ? Icons.bookmark_add_outlined : Icons.lock_outline, size: 18),
              label: Text(tr(zh: '存为预设', en: 'Save preset', zht: '存為預設', ja: 'プリセット保存', ko: '프리셋 저장', de: 'Als Vorlage', fr: 'Enregistrer', es: 'Guardar ajuste', pt: 'Salvar predefinição', it: 'Salva preset')),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _text,
                  maxLength: 60,
                  decoration: InputDecoration(
                    hintText: tr(zh: '例如 © 2026 我的名字', en: 'e.g. © 2026 My Name', zht: '例如 © 2026 我的名字', ja: '例: © 2026 My Name', ko: '예: © 2026 내 이름', de: 'z. B. © 2026 Mein Name', fr: 'ex. © 2026 Mon nom', es: 'p. ej., © 2026 Mi nombre', pt: 'ex.: © 2026 Meu nome', it: 'es. © 2026 Il mio nome'),
                    counterText: '',
                  ),
                  onChanged: (v) => _set(_spec.copyWith(text: v)),
                ),
                if (presets.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in presets)
                        InputChip(
                          avatar: const Icon(Icons.bookmark_outline, size: 16),
                          label: Text(p.name),
                          onPressed: () {
                            _text.text = p.spec.text;
                            _set(p.spec);
                          },
                          onDeleted: () {
                            widget.store.removePreset(p.name);
                            setState(() {});
                          },
                        ),
                    ],
                  ),
                ] else if (!widget.store.pro)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(tr(zh: 'Pro 可保存常用水印,一键套用', en: 'Pro saves your usual marks for one-tap reuse', zht: 'Pro 可儲存常用浮水印,一鍵套用', ja: 'Pro ならよく使う透かしを保存してワンタップで使えます', ko: 'Pro는 자주 쓰는 워터마크를 저장해 한 번에 적용합니다', de: 'Pro speichert deine üblichen Zeichen zum Wiederverwenden', fr: 'Pro garde vos filigranes habituels, réutilisables d’un geste', es: 'Pro guarda tus marcas habituales para reutilizarlas con un toque', pt: 'O Pro salva suas marcas habituais para usar com um toque', it: 'Pro salva le tue filigrane abituali, da riusare con un tocco'),
                        style: text.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr(zh: '位置', en: 'Placement', zht: '位置', ja: '配置', ko: '배치', de: 'Platzierung', fr: 'Position', es: 'Posición', pt: 'Posição', it: 'Posizione'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(tr(zh: '单个', en: 'Single', zht: '單個', ja: '1か所', ko: '한 개', de: 'Einzeln', fr: 'Unique', es: 'Única', pt: 'Única', it: 'Singola')), icon: const Icon(Icons.crop_free_rounded)),
                    ButtonSegment(value: true, label: Text(tr(zh: '平铺', en: 'Tiled', zht: '平鋪', ja: 'タイル', ko: '바둑판', de: 'Gekachelt', fr: 'Mosaïque', es: 'Mosaico', pt: 'Mosaico', it: 'Ripetuta')), icon: const Icon(Icons.grid_on_rounded)),
                  ],
                  selected: {_spec.tiled},
                  onSelectionChanged: (s) => _set(_spec.copyWith(tiled: s.first)),
                ),
                const SizedBox(height: 14),
                if (!_spec.tiled)
                  Center(child: _AnchorGrid(value: _spec.anchor, onChanged: (a) => _set(_spec.copyWith(anchor: a))))
                else
                  LabeledSlider(
                    label: tr(zh: '倾斜角度', en: 'Angle', zht: '傾斜角度', ja: '角度', ko: '각도', de: 'Winkel', fr: 'Angle', es: 'Ángulo', pt: 'Ângulo', it: 'Angolo'),
                    value: _spec.tileAngleDeg.toDouble(),
                    min: -90,
                    max: 90,
                    divisions: 36,
                    display: '${_spec.tileAngleDeg}°',
                    onChanged: (v) => _set(_spec.copyWith(tileAngleDeg: (v / 5).round() * 5)),
                  ),
                if (!_spec.tiled)
                  LabeledSlider(
                    label: tr(zh: '边距', en: 'Margin', zht: '邊距', ja: '余白', ko: '여백', de: 'Rand', fr: 'Marge', es: 'Margen', pt: 'Margem', it: 'Margine'),
                    value: _spec.marginPercent.toDouble(),
                    min: 0,
                    max: 20,
                    divisions: 20,
                    display: '${_spec.marginPercent}%',
                    onChanged: (v) => _set(_spec.copyWith(marginPercent: v.round())),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr(zh: '样式', en: 'Style', zht: '樣式', ja: 'スタイル', ko: '스타일', de: 'Stil', fr: 'Style', es: 'Estilo', pt: 'Estilo', it: 'Stile'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledSlider(
                  label: tr(zh: '大小', en: 'Size', zht: '大小', ja: 'サイズ', ko: '용량', de: 'Größe', fr: 'Taille', es: 'Tamaño', pt: 'Tamanho', it: 'Dimensione'),
                  value: _spec.sizePercent.toDouble(),
                  min: 1,
                  max: 20,
                  divisions: 19,
                  display: '${_spec.sizePercent}%',
                  onChanged: (v) => _set(_spec.copyWith(sizePercent: v.round())),
                ),
                LabeledSlider(
                  label: tr(zh: '不透明度', en: 'Opacity', zht: '不透明度', ja: '不透明度', ko: '불투명도', de: 'Deckkraft', fr: 'Opacité', es: 'Opacidad', pt: 'Opacidade', it: 'Opacità'),
                  value: _spec.opacity,
                  min: 0.05,
                  max: 1,
                  divisions: 19,
                  display: '${(_spec.opacity * 100).round()}%',
                  onChanged: (v) => _set(_spec.copyWith(opacity: (v * 20).round() / 20)),
                ),
                Row(
                  children: [
                    Text(tr(zh: '颜色', en: 'Colour', zht: '顏色', ja: '色', ko: '색상', de: 'Farbe', fr: 'Couleur', es: 'Color', pt: 'Cor', it: 'Colore'), style: text.bodyMedium),
                    const SizedBox(width: 12),
                    for (final (argb, _) in _colorChoices)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: GestureDetector(
                          onTap: () => _set(_spec.copyWith(colorArgb: argb)),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: Color(argb),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _spec.colorArgb == argb ? cs.primary : cs.outlineVariant,
                                width: _spec.colorArgb == argb ? 3 : 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                SwitchRow(
                  label: tr(zh: '文字投影', en: 'Text shadow', zht: '文字陰影', ja: '文字の影', ko: '글자 그림자', de: 'Textschatten', fr: 'Ombre du texte', es: 'Sombra del texto', pt: 'Sombra do texto', it: 'Ombra del testo'),
                  subtitle: tr(zh: '浅色背景上更清楚', en: 'Keeps light text readable on light areas', zht: '在淺色背景上也清楚', ja: '明るい部分でも文字が読めます', ko: '밝은 배경에서도 글자가 잘 보입니다', de: 'Heller Text bleibt auf hellen Stellen lesbar', fr: 'Garde le texte clair lisible sur fond clair', es: 'Mantiene legible el texto claro sobre zonas claras', pt: 'Mantém o texto claro legível em áreas claras', it: 'Mantiene leggibile il testo chiaro su zone chiare'),
                  value: _spec.shadow,
                  onChanged: (v) => _set(_spec.copyWith(shadow: v)),
                ),
                SwitchRow(
                  label: tr(zh: '保留拍摄信息 (EXIF)', en: 'Keep photo info (EXIF)', zht: '保留拍攝資訊 (EXIF)', ja: '撮影情報を残す (EXIF)', ko: '촬영 정보 유지 (EXIF)', de: 'Fotoinfos behalten (EXIF)', fr: 'Garder les infos photo (EXIF)', es: 'Conservar datos de la foto (EXIF)', pt: 'Manter dados da foto (EXIF)', it: 'Mantieni info foto (EXIF)'),
                  subtitle: tr(zh: '默认关闭:加了水印的图通常是要发出去的', en: 'Off by default: watermarked pictures are usually meant for sharing', zht: '預設關閉:加了浮水印的照片通常是要分享出去的', ja: '初期設定はオフ:透かしを入れた写真はたいてい共有用です', ko: '기본값은 꺼짐: 워터마크를 넣은 사진은 보통 공유용입니다', de: 'Standardmäßig aus: Bilder mit Wasserzeichen sind meist zum Teilen gedacht', fr: 'Désactivé par défaut : une image filigranée sert souvent à être partagée', es: 'Desactivado por defecto: las fotos con marca de agua suelen ser para compartir', pt: 'Desligado por padrão: fotos com marca d’água costumam ser para compartilhar', it: 'Disattivato di default: le foto con filigrana di solito si condividono'),
                  value: _keepExif,
                  onChanged: (v) => setState(() => _keepExif = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Name field for a new preset. Owns its controller: disposing it right
/// after `showDialog` returned crashed the dialog's closing animation, which
/// still builds the field ("TextEditingController used after being disposed").
class _PresetNameDialog extends StatefulWidget {
  const _PresetNameDialog({required this.initial});
  final String initial;

  @override
  State<_PresetNameDialog> createState() => _PresetNameDialogState();
}

class _PresetNameDialogState extends State<_PresetNameDialog> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr(zh: '保存为预设', en: 'Save as preset', zht: '儲存為預設', ja: 'プリセットとして保存', ko: '프리셋으로 저장', de: 'Als Vorlage speichern', fr: 'Enregistrer comme préréglage', es: 'Guardar como preajuste', pt: 'Salvar como predefinição', it: 'Salva come preset')),
        content: TextField(
          controller: _ctrl,
          autofocus: true,
          maxLength: 24,
          decoration: InputDecoration(labelText: tr(zh: '预设名称', en: 'Preset name', zht: '預設名稱', ja: 'プリセット名', ko: '프리셋 이름', de: 'Name der Vorlage', fr: 'Nom du préréglage', es: 'Nombre del preajuste', pt: 'Nome da predefinição', it: 'Nome del preset')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr(zh: '取消', en: 'Cancel', zht: '取消', ja: 'キャンセル', ko: '취소', de: 'Abbrechen', fr: 'Annuler', es: 'Cancelar', pt: 'Cancelar', it: 'Annulla'))),
          FilledButton(onPressed: () => Navigator.pop(context, _ctrl.text.trim()), child: Text(tr(zh: '保存', en: 'Save', zht: '儲存', ja: '保存', ko: '저장', de: 'Speichern', fr: 'Enregistrer', es: 'Guardar', pt: 'Salvar', it: 'Salva'))),
        ],
      );
}

class _AnchorGrid extends StatelessWidget {
  const _AnchorGrid({required this.value, required this.onChanged});
  final WatermarkAnchor value;
  final ValueChanged<WatermarkAnchor> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(14)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var r = 0; r < 3; r++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var c = 0; c < 3; c++)
                  Builder(builder: (context) {
                    final a = WatermarkAnchor.values[r * 3 + c];
                    final sel = a == value;
                    return GestureDetector(
                      onTap: () => onChanged(a),
                      child: Container(
                        width: 44,
                        height: 34,
                        margin: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: sel ? cs.primary : cs.surface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.text_fields_rounded, size: 16, color: sel ? cs.onPrimary : cs.onSurfaceVariant),
                      ),
                    );
                  }),
              ],
            ),
        ],
      ),
    );
  }
}

/// Draws the watermark over the preview using the export maths scaled to
/// the on-screen image size.
class _PreviewPainter extends CustomPainter {
  _PreviewPainter({required this.spec, required this.imageSize, required this.offset, required this.imageShortPx});
  final WatermarkSpec spec;
  final Size imageSize;
  final Offset offset;
  final int imageShortPx;

  @override
  void paint(Canvas canvas, Size size) {
    if (spec.text.trim().isEmpty || imageSize.isEmpty) return;
    final scale = math.min(imageSize.width, imageSize.height) / imageShortPx;
    final fontPx = watermarkFontPx(imageShortPx, spec.sizePercent) * scale;
    final margin = watermarkMarginPx(imageShortPx, spec.marginPercent) * scale;
    final tp = buildWatermarkPainter(
      text: spec.text,
      fontPx: fontPx,
      color: Color(spec.colorArgb).withValues(alpha: spec.opacity),
      shadow: spec.shadow,
      maxWidth: math.max(fontPx, imageSize.width - margin * 2),
    );
    // Same padding the export sprite carries (room for the shadow blur),
    // so anchors and tile pitch land on the same pixels as the export.
    final pad = (fontPx * 0.25).ceil();
    final sw = tp.width.ceil() + pad * 2;
    final sh = tp.height.ceil() + pad * 2;
    canvas.save();
    canvas.clipRect(offset & imageSize);
    canvas.translate(offset.dx, offset.dy);
    final w = imageSize.width.round();
    final h = imageSize.height.round();
    if (spec.tiled) {
      final rb = rotatedBounds(sw, sh, spec.tileAngleDeg);
      for (final p in tilePositions(w: w, h: h, spriteW: rb.width, spriteH: rb.height)) {
        canvas.save();
        canvas.translate(p.x + rb.width / 2, p.y + rb.height / 2);
        canvas.rotate(spec.tileAngleDeg * math.pi / 180);
        tp.paint(canvas, Offset(-sw / 2 + pad, -sh / 2 + pad));
        canvas.restore();
      }
    } else {
      final o = anchorOffset(w: w, h: h, spriteW: sw, spriteH: sh, margin: margin.round(), anchor: spec.anchor);
      tp.paint(canvas, Offset(o.x.toDouble() + pad, o.y.toDouble() + pad));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PreviewPainter old) =>
      old.spec != spec || old.imageSize != imageSize || old.offset != offset || old.imageShortPx != imageShortPx;
}

/// Lay out the watermark text; shared by preview and export so both agree.
TextPainter buildWatermarkPainter({
  required String text,
  required double fontPx,
  required Color color,
  required bool shadow,
  required double maxWidth,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: fontPx,
        fontWeight: FontWeight.w600,
        height: 1.2,
        shadows: shadow
            ? [Shadow(color: Colors.black.withValues(alpha: 0.55 * color.a), blurRadius: fontPx * 0.12, offset: Offset(fontPx * 0.03, fontPx * 0.04))]
            : null,
      ),
    ),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
    maxLines: 3,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  return tp;
}

/// Render the text to an RGBA sprite at export resolution (UI isolate only).
/// Opacity is applied later on the sprite's alpha, so the colour here is
/// fully opaque and the shadow scales with it.
Future<({Uint8List rgba, int width, int height})> renderTextSprite({
  required String text,
  required double fontPx,
  required Color color,
  required bool shadow,
  required double maxWidth,
}) async {
  final tp = buildWatermarkPainter(text: text, fontPx: fontPx, color: color.withValues(alpha: 1), shadow: shadow, maxWidth: maxWidth);
  final pad = (fontPx * 0.25).ceil(); // room for the shadow blur
  final w = math.max(1, tp.width.ceil() + pad * 2);
  final h = math.max(1, tp.height.ceil() + pad * 2);
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  tp.paint(canvas, Offset(pad.toDouble(), pad.toDouble()));
  final pic = rec.endRecording();
  final image = await pic.toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  image.dispose();
  pic.dispose();
  if (data == null) throw JobError(JobFailure.encode);
  return (rgba: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), width: w, height: h);
}
