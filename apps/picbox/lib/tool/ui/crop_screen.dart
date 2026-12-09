import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../engine/jobs.dart';
import '../models.dart';
import '../store.dart';
import 'tool_flow.dart';
import 'widgets.dart';

/// Aspect presets (subset of the reference app's 26, the ones people use).
/// `null` ratio = free; `0` = original.
const List<(String, double?)> _presets = [
  ('Free', null),
  ('Orig', 0),
  ('1:1', 1),
  ('4:3', 4 / 3),
  ('3:4', 3 / 4),
  ('16:9', 16 / 9),
  ('9:16', 9 / 16),
  ('3:2', 3 / 2),
  ('2:3', 2 / 3),
  ('4:5', 4 / 5),
  ('5:4', 5 / 4),
  ('2:1', 2),
  ('21:9', 21 / 9),
];

/// Per-image edit, in the *displayed* (rotated/flipped) space, normalised.
class _Edit {
  _Edit();
  Rect rect = const Rect.fromLTWH(0, 0, 1, 1);
  int presetIndex = 0;
  int rotate = 0; // clockwise degrees
  bool flipH = false;
  bool flipV = false;

  bool get isIdentity =>
      rect == const Rect.fromLTWH(0, 0, 1, 1) &&
      rotate == 0 &&
      !flipH &&
      !flipV;

  _Edit copy() => _Edit()
    ..rect = rect
    ..presetIndex = presetIndex
    ..rotate = rotate
    ..flipH = flipH
    ..flipV = flipV;
}

/// Crop with ratio presets, 90° rotation and flips. Each image keeps its
/// own edit; "Apply to all" copies the current one across the batch.
class CropScreen extends StatefulWidget {
  const CropScreen({super.key, required this.store});
  final PicboxStore store;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  final Map<String, _Edit> _edits = {};
  String? _currentId;
  List<SourceImage> _images = const [];
  bool _keepExif = false;

  // Remembered defaults (Pro): preset, rotation and flips applied to every
  // newly added image.
  int _defPreset = 0;
  int _defRotate = 0;
  bool _defFlipH = false;
  bool _defFlipV = false;

  static const _key = 'crop';

  @override
  void initState() {
    super.initState();
    final s = widget.store.settingsFor(_key);
    if (s != null) {
      _defPreset = ((s['presetIndex'] as num?)?.toInt() ?? 0).clamp(
        0,
        _presets.length - 1,
      );
      _defRotate = ((s['rotate'] as num?)?.toInt() ?? 0) % 360;
      _defFlipH = s['flipH'] as bool? ?? false;
      _defFlipV = s['flipV'] as bool? ?? false;
      _keepExif = s['keepExif'] as bool? ?? false;
    }
  }

  void _remember() {
    final s = _current;
    final e = s == null ? null : _edits[s.id];
    widget.store.rememberSettings(_key, {
      'presetIndex': e?.presetIndex ?? _defPreset,
      'rotate': e?.rotate ?? _defRotate,
      'flipH': e?.flipH ?? _defFlipH,
      'flipV': e?.flipV ?? _defFlipV,
      'keepExif': _keepExif,
    });
  }

  _Edit _editFor(SourceImage s) => _edits.putIfAbsent(s.id, () {
    final e = _Edit()
      ..rotate = _defRotate
      ..flipH = _defFlipH
      ..flipV = _defFlipV;
    _applyPreset(s, e, _defPreset);
    return e;
  });

  SourceImage? get _current {
    if (_images.isEmpty) return null;
    return _images.firstWhere(
      (s) => s.id == _currentId,
      orElse: () => _images.first,
    );
  }

  void _onImages(List<SourceImage> images) {
    setState(() {
      _images = images;
      _edits.removeWhere((id, _) => !images.any((s) => s.id == id));
      if (_current == null || !images.any((s) => s.id == _currentId)) {
        _currentId = images.isEmpty ? null : images.first.id;
      }
    });
  }

  /// Displayed size of [s] under [e] (rotation swaps the sides).
  (int, int) _displayed(SourceImage s, _Edit e) =>
      e.rotate % 180 == 0 ? (s.width, s.height) : (s.height, s.width);

  /// Largest centred rect of aspect [ratio] (w/h) inside a dw×dh image.
  Rect _fitRect(double ratio, int dw, int dh) {
    final imgRatio = dw / dh;
    double w;
    double h;
    if (ratio >= imgRatio) {
      w = 1;
      h = imgRatio / ratio;
    } else {
      h = 1;
      w = ratio / imgRatio;
    }
    return Rect.fromLTWH((1 - w) / 2, (1 - h) / 2, w, h);
  }

  void _applyPreset(SourceImage s, _Edit e, int index) {
    e.presetIndex = index;
    final ratio = _presets[index].$2;
    final (dw, dh) = _displayed(s, e);
    if (ratio == null) {
      e.rect = const Rect.fromLTWH(0, 0, 1, 1);
    } else if (ratio == 0) {
      e.rect = const Rect.fromLTWH(0, 0, 1, 1);
    } else {
      e.rect = _fitRect(ratio, dw, dh);
    }
  }

  double? _lockedRatio(SourceImage s, _Edit e) {
    final r = _presets[e.presetIndex].$2;
    if (r == null) return null;
    final (dw, dh) = _displayed(s, e);
    return r == 0 ? dw / dh : r;
  }

  void _rotate(SourceImage s, _Edit e, int delta) {
    e.rotate = (e.rotate + delta + 360) % 360;
    // The crop box keeps its preset but is re-fitted to the new orientation.
    _applyPreset(s, e, e.presetIndex);
  }

  /// Ratio, rotation and flips are batch settings: a tap applies them to
  /// every photo, so "Crop 2 photos" crops both. Only dragging the box is
  /// per photo.
  void _forAll(void Function(SourceImage s, _Edit e) f) {
    for (final img in _images) {
      f(img, _editFor(img));
    }
  }

  void _applyToAll(SourceImage from) {
    final src = _editFor(from);
    for (final s in _images) {
      if (s.id == from.id) continue;
      final e = src.copy();
      _edits[s.id] = e;
      final ratio = _presets[e.presetIndex].$2;
      if (ratio != null) _applyPreset(s, e, e.presetIndex);
    }
    showNotice(
      context,
      tr(
        zh: '已应用到全部 ${_images.length} 张',
        en: 'Applied to all ${_images.length}',
        zht: '已套用到全部 ${_images.length} 張',
        ja: '全${_images.length}枚に適用',
        ko: '${_images.length}장 모두에 적용',
        de: 'Auf alle ${_images.length} angewendet',
        fr: 'Appliqué aux ${_images.length}',
        es: 'Aplicado a las ${_images.length}',
        pt: 'Aplicado às ${_images.length}',
        it: 'Applicato a tutte le ${_images.length}',
      ),
    );
  }

  Future<JobResult> _runOne(SourceImage src, RunContext ctx) async {
    final e = _editFor(src);
    final fmt = src.format == ImageFormat.heic || !src.format.writable
        ? ImageFormat.jpeg
        : src.format;
    final path = ctx.pathFor(src, fmt.extension);
    final (dw, dh) = _displayed(src, e);
    final r = e.rect;
    final x = (r.left * dw).round();
    final y = (r.top * dh).round();
    final w = math.max(1, (r.width * dw).round());
    final h = math.max(1, (r.height * dh).round());
    final tmp = fmt == ImageFormat.webp ? '$path.png' : path;
    final out = await runDartJob(
      DartJobSpec(
        inputPath: src.path,
        outputPath: tmp,
        format: fmt,
        quality: 92,
        keepMetadata: _keepExif,
        edit: DartEdit(
          rotate: e.rotate,
          flipH: e.flipH,
          flipV: e.flipV,
          cropX: x,
          cropY: y,
          cropW: w,
          cropH: h,
        ),
      ),
    );
    var bytes = out.bytes;
    if (fmt == ImageFormat.webp) {
      final webp = await pngToWebp(tmp, 92);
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
      note: e.isIdentity
          ? tr(zh: '未做修改,已重新编码', en: 'No edits; re-encoded', zht: '未做修改,已重新編碼', ja: '変更なし、再エンコードのみ', ko: '변경 없음, 다시 인코딩만 함', de: 'Keine Änderung; neu kodiert', fr: 'Aucune modification ; réencodé', es: 'Sin cambios; recodificado', pt: 'Sem edições; recodificado', it: 'Nessuna modifica; ricodificato')
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ToolScaffold(
      kind: ToolKind.crop,
      store: widget.store,
      runOne: _runOne,
      onBeforeRun: _remember,
      onImagesChanged: _onImages,
      // Nothing to crop yet: running would re-encode the photos unchanged
      // and then report them as "Cropped".
      blocker: _images.isNotEmpty && _images.every((x) => _editFor(x).isIdentity)
          ? tr(
              zh: '先选一个比例、拖动裁剪框,或旋转/翻转。',
              en: 'Pick a ratio, drag the crop box, or rotate or flip first.',
              zht: '先選一個比例、拖曳裁切框,或旋轉/翻轉。',
              ja: '先に比率を選ぶか、枠をドラッグするか、回転・反転してください。',
              ko: '먼저 비율을 고르거나, 자르기 상자를 끌거나, 회전·뒤집기를 하세요.',
              de: 'Erst ein Format wählen, den Rahmen ziehen oder drehen bzw. spiegeln.',
              fr: 'Choisissez un format, déplacez le cadre, ou pivotez/retournez d’abord.',
              es: 'Elige una proporción, arrastra el marco o gira/voltea primero.',
              pt: 'Escolha uma proporção, arraste o quadro ou gire/espelhe primeiro.',
              it: 'Scegli un formato, trascina il riquadro o ruota/rifletti prima.',
            )
          : null,
      preview: (context, images) {
        final s = _current;
        if (s == null) return const SizedBox.shrink();
        final e = _editFor(s);
        final (dw, dh) = _displayed(s, e);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (images.length > 1)
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: images.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final img = images[i];
                    final sel = img.id == s.id;
                    return GestureDetector(
                      onTap: () => setState(() => _currentId = img.id),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: sel ? cs.primary : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: ImageThumb(path: img.path, size: 36, radius: 8),
                      ),
                    );
                  },
                ),
              ),
            if (images.length > 1) const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                color: Colors.black,
                child: AspectRatio(
                  aspectRatio: math.max(0.5, math.min(2.0, dw / dh)),
                  child: _CropEditor(
                    key: ValueKey('${s.id}-${e.rotate}-${e.flipH}-${e.flipV}'),
                    image: s,
                    edit: e,
                    imageRatio: dw / dh,
                    lockedRatio: _lockedRatio(s, e),
                    onChanged: (r) => setState(() => e.rect = r),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${(e.rect.width * dw).round()}×${(e.rect.height * dh).round()} px'
                    '${images.length > 1 ? tr(zh: ' · 第 ${images.indexOf(s) + 1}/${images.length} 张', en: ' · ${images.indexOf(s) + 1} of ${images.length}', zht: ' · 第 ${images.indexOf(s) + 1}/${images.length} 張', ja: ' · ${images.indexOf(s) + 1}/${images.length}枚目', ko: ' · ${images.indexOf(s) + 1}/${images.length}', de: ' · ${images.indexOf(s) + 1} von ${images.length}', fr: ' · ${images.indexOf(s) + 1} sur ${images.length}', es: ' · ${images.indexOf(s) + 1} de ${images.length}', pt: ' · ${images.indexOf(s) + 1} de ${images.length}', it: ' · ${images.indexOf(s) + 1} di ${images.length}') : ''}',
                    style: text.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (images.length > 1)
                  TextButton.icon(
                    onPressed: () => _applyToAll(s),
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: Text(tr(zh: '应用到全部', en: 'Apply to all', zht: '套用到全部', ja: 'すべてに適用', ko: '모두에 적용', de: 'Auf alle anwenden', fr: 'Appliquer à toutes', es: 'Aplicar a todas', pt: 'Aplicar a todas', it: 'Applica a tutte')),
                  ),
              ],
            ),
          ],
        );
      },
      options: (context, images) {
        final s = _current;
        if (s == null) {
          return SectionCard(
            title: tr(zh: '这个工具做什么', en: 'What this does', zht: '這個工具做什麼', ja: 'このツールでできること', ko: '이 도구로 할 수 있는 일', de: 'Was das macht', fr: 'À quoi ça sert', es: 'Qué hace', pt: 'O que faz', it: 'Cosa fa'),
            child: Text(
              tr(
                zh: '拖动裁剪框或选一个比例预设,按 90° 旋转、水平/垂直翻转。手机拍的竖图会先按拍摄方向摆正再裁,不会歪。',
                en: 'Drag the crop box or pick a ratio preset; rotate in 90° steps and flip. Phone photos are put upright from their EXIF orientation before cropping.',
                zht: '拖曳裁切框或選一個比例預設,以 90° 旋轉、水平/垂直翻轉。手機拍的直式照片會先依拍攝方向轉正再裁切。',
                ja: '枠をドラッグするか比率プリセットを選び、90° ずつ回転・反転できます。スマホの写真は EXIF の向きに合わせて正しい向きにしてから切り抜きます。',
                ko: '자르기 상자를 끌거나 비율 프리셋을 고르고, 90°씩 회전하거나 뒤집을 수 있습니다. 휴대폰 사진은 EXIF 방향에 맞게 바로 세운 뒤 자릅니다.',
                de: 'Rahmen ziehen oder ein Seitenverhältnis wählen; in 90°-Schritten drehen und spiegeln. Handyfotos werden vor dem Zuschneiden anhand ihrer EXIF-Ausrichtung aufgerichtet.',
                fr: 'Déplacez le cadre ou choisissez un format ; pivotez par pas de 90° et retournez. Les photos du téléphone sont redressées selon leur orientation EXIF avant le recadrage.',
                es: 'Arrastra el marco o elige una proporción; gira en pasos de 90° y voltea. Las fotos del móvil se enderezan según su orientación EXIF antes de recortar.',
                pt: 'Arraste o quadro ou escolha uma proporção; gire em passos de 90° e espelhe. Fotos do celular são endireitadas pela orientação EXIF antes do corte.',
                it: 'Trascina il riquadro o scegli un formato; ruota a passi di 90° e rifletti. Le foto del telefono vengono raddrizzate secondo l’orientamento EXIF prima del ritaglio.',
              ),
              style: text.bodyMedium?.copyWith(height: 1.45),
            ),
          );
        }
        final e = _editFor(s);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (images.length > 1) ...[
              Text(
                tr(
                  zh: '比例、旋转和翻转对全部 ${images.length} 张生效;拖动裁剪框只调整当前这张。',
                  en: 'Ratio, rotation and flips apply to all ${images.length} photos; dragging the box adjusts only this one.',
                  zht: '比例、旋轉和翻轉會套用到全部 ${images.length} 張;拖曳裁切框只調整目前這張。',
                  ja: '比率・回転・反転は全${images.length}枚に適用。枠のドラッグはこの1枚だけです。',
                  ko: '비율·회전·뒤집기는 ${images.length}장 모두에 적용되고, 상자 끌기는 이 사진에만 적용됩니다.',
                  de: 'Format, Drehen und Spiegeln gelten für alle ${images.length} Fotos; das Ziehen des Rahmens nur für dieses.',
                  fr: 'Format, rotation et retournement s’appliquent aux ${images.length} photos ; déplacer le cadre ne change que celle-ci.',
                  es: 'Proporción, giro y volteo se aplican a las ${images.length} fotos; arrastrar el marco solo ajusta esta.',
                  pt: 'Proporção, giro e espelhamento valem para as ${images.length} fotos; arrastar o quadro ajusta só esta.',
                  it: 'Formato, rotazione e riflessione valgono per tutte le ${images.length} foto; trascinare il riquadro cambia solo questa.',
                ),
                style: text.bodySmall?.copyWith(color: cs.onSurfaceVariant, height: 1.4),
              ),
              const SizedBox(height: 10),
            ],
            SectionCard(
              title: tr(zh: '比例', en: 'Aspect ratio', zht: '比例', ja: '比率', ko: '비율', de: 'Seitenverhältnis', fr: 'Format', es: 'Proporción', pt: 'Proporção', it: 'Formato'),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, p) in _presets.indexed)
                    ChoiceChip(
                      label: Text(
                        i == 0
                            ? tr(zh: '自由', en: 'Free', zht: '自由', ja: '自由', ko: '자유', de: 'Frei', fr: 'Libre', es: 'Libre', pt: 'Livre', it: 'Libero')
                            : i == 1
                            ? tr(zh: '原图', en: 'Original', zht: '原圖', ja: 'オリジナル', ko: '원본', de: 'Original', fr: 'Original', es: 'Original', pt: 'Original', it: 'Originale')
                            : p.$1,
                      ),
                      selected: e.presetIndex == i,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _forAll((x, xe) => _applyPreset(x, xe, i))),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: tr(zh: '旋转与翻转', en: 'Rotate & flip', zht: '旋轉與翻轉', ja: '回転・反転', ko: '회전·뒤집기', de: 'Drehen & spiegeln', fr: 'Pivoter et retourner', es: 'Girar y voltear', pt: 'Girar e espelhar', it: 'Ruota e rifletti'),
              child: Row(
                children: [
                  _IconAction(
                    icon: Icons.rotate_left_rounded,
                    label: '−90°',
                    onTap: () => setState(() => _forAll((x, xe) => _rotate(x, xe, -90))),
                  ),
                  _IconAction(
                    icon: Icons.rotate_right_rounded,
                    label: '+90°',
                    onTap: () => setState(() => _forAll((x, xe) => _rotate(x, xe, 90))),
                  ),
                  _IconAction(
                    icon: Icons.flip_rounded,
                    label: tr(zh: '水平', en: 'Horiz.', zht: '水平', ja: '左右', ko: '좌우', de: 'Horiz.', fr: 'Horiz.', es: 'Horiz.', pt: 'Horiz.', it: 'Orizz.'),
                    active: e.flipH,
                    onTap: () => setState(() {
                      final v = !e.flipH;
                      _forAll((_, xe) => xe.flipH = v);
                    }),
                  ),
                  _IconAction(
                    icon: Icons.flip_rounded,
                    label: tr(zh: '垂直', en: 'Vert.', zht: '垂直', ja: '上下', ko: '상하', de: 'Vert.', fr: 'Vert.', es: 'Vert.', pt: 'Vert.', it: 'Vert.'),
                    active: e.flipV,
                    rotateIcon: true,
                    onTap: () => setState(() {
                      final v = !e.flipV;
                      _forAll((_, xe) => xe.flipV = v);
                    }),
                  ),
                  _IconAction(
                    icon: Icons.restart_alt_rounded,
                    label: tr(zh: '重置', en: 'Reset', zht: '重設', ja: 'リセット', ko: '초기화', de: 'Zurücksetzen', fr: 'Réinitialiser', es: 'Restablecer', pt: 'Redefinir', it: 'Reimposta'),
                    // Ratio, rotation and flips are batch-wide, so Reset is
                    // too: resetting only the photo on screen left the others
                    // rotated, and "Crop 2 photos" then turned them anyway.
                    onTap: () => setState(() {
                      for (final x in _images) {
                        _edits[x.id] = _Edit();
                      }
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: tr(zh: '输出', en: 'Output', zht: '輸出', ja: '出力', ko: '출력', de: 'Ausgabe', fr: 'Sortie', es: 'Salida', pt: 'Saída', it: 'Output'),
              child: SwitchRow(
                label: tr(zh: '保留拍摄信息 (EXIF)', en: 'Keep photo info (EXIF)', zht: '保留拍攝資訊 (EXIF)', ja: '撮影情報を残す (EXIF)', ko: '촬영 정보 유지 (EXIF)', de: 'Fotoinfos behalten (EXIF)', fr: 'Garder les infos photo (EXIF)', es: 'Conservar datos de la foto (EXIF)', pt: 'Manter dados da foto (EXIF)', it: 'Mantieni info foto (EXIF)'),
                subtitle: tr(
                  zh: '默认关闭,裁剪后的图通常是要发出去的',
                  en: 'Off by default: cropped pictures are usually meant for sharing',
                  zht: '預設關閉:裁切後的照片通常是要分享出去的',
                  ja: '初期設定はオフ:切り抜いた写真はたいてい共有用です',
                  ko: '기본값은 꺼짐: 자른 사진은 보통 공유용입니다',
                  de: 'Standardmäßig aus: Zugeschnittene Bilder sind meist zum Teilen gedacht',
                  fr: 'Désactivé par défaut : une photo recadrée sert souvent à être partagée',
                  es: 'Desactivado por defecto: las fotos recortadas suelen ser para compartir',
                  pt: 'Desligado por padrão: fotos cortadas costumam ser para compartilhar',
                  it: 'Disattivato di default: le foto ritagliate di solito si condividono',
                ),
                value: _keepExif,
                onChanged: (v) => setState(() => _keepExif = v),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.rotateIcon = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool rotateIcon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: active ? cs.primaryContainer : Colors.transparent,
          ),
          child: Column(
            children: [
              RotatedBox(
                quarterTurns: rotateIcon ? 1 : 0,
                child: Icon(
                  icon,
                  color: active ? cs.onPrimaryContainer : cs.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: text.labelSmall?.copyWith(
                  color: active ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The image with rotation/flip applied and a draggable crop rectangle on
/// top. Rect is normalised to the displayed image bounds.
class _CropEditor extends StatefulWidget {
  const _CropEditor({
    super.key,
    required this.image,
    required this.edit,
    required this.imageRatio,
    required this.lockedRatio,
    required this.onChanged,
  });
  final SourceImage image;
  final _Edit edit;

  /// Displayed width / height of the real image (after rotation).
  final double imageRatio;
  final double? lockedRatio;
  final ValueChanged<Rect> onChanged;

  @override
  State<_CropEditor> createState() => _CropEditorState();
}

enum _Handle { move, tl, tr, bl, br }

class _CropEditorState extends State<_CropEditor> {
  _Handle? _active;
  Rect _start = Rect.zero;
  Offset _startPos = Offset.zero;

  static const double _minSize = 0.05;

  _Handle _hit(Offset p, Rect r, Size size) {
    final px = Rect.fromLTWH(
      r.left * size.width,
      r.top * size.height,
      r.width * size.width,
      r.height * size.height,
    );
    const grab = 28.0;
    bool near(Offset c) => (p - c).distance <= grab;
    if (near(px.topLeft)) return _Handle.tl;
    if (near(px.topRight)) return _Handle.tr;
    if (near(px.bottomLeft)) return _Handle.bl;
    if (near(px.bottomRight)) return _Handle.br;
    return _Handle.move;
  }

  void _drag(Offset delta, Size size) {
    final dx = delta.dx / size.width;
    final dy = delta.dy / size.height;
    var r = widget.edit.rect;
    final s = _start;
    final ratio = widget.lockedRatio; // in displayed-pixel terms (w/h)
    // The gesture surface is exactly the drawn image (BoxFit.contain), so
    // its ratio is the real image ratio: normalised w/h = pixel ratio / it.
    final boxRatio = widget.imageRatio;
    switch (_active) {
      case _Handle.move:
        r = Rect.fromLTWH(
          (s.left + dx).clamp(0, 1 - s.width),
          (s.top + dy).clamp(0, 1 - s.height),
          s.width,
          s.height,
        );
      case _Handle.br:
      case _Handle.tr:
      case _Handle.bl:
      case _Handle.tl:
        final anchorX = _active == _Handle.br || _active == _Handle.tr
            ? s.left
            : s.right;
        final anchorY = _active == _Handle.br || _active == _Handle.bl
            ? s.top
            : s.bottom;
        final movingX =
            (_active == _Handle.br || _active == _Handle.tr
                ? s.right
                : s.left) +
            dx;
        final movingY =
            (_active == _Handle.br || _active == _Handle.bl
                ? s.bottom
                : s.top) +
            dy;
        var w = (movingX - anchorX).abs();
        var h = (movingY - anchorY).abs();
        if (ratio != null) {
          final nr = ratio / boxRatio;
          // Follow the dominant drag direction, derive the other side.
          if (w / nr >= h) {
            h = w / nr;
          } else {
            w = h * nr;
          }
        }
        w = math.max(w, _minSize);
        h = math.max(
          h,
          ratio != null ? _minSize / (ratio / boxRatio) : _minSize,
        );
        // Clamp so the moving corner stays inside the canvas.
        final signX = movingX >= anchorX ? 1 : -1;
        final signY = movingY >= anchorY ? 1 : -1;
        final maxW = signX > 0 ? 1 - anchorX : anchorX;
        final maxH = signY > 0 ? 1 - anchorY : anchorY;
        if (ratio != null) {
          final nr = ratio / boxRatio;
          if (w > maxW) {
            w = maxW;
            h = w / nr;
          }
          if (h > maxH) {
            h = maxH;
            w = h * nr;
          }
        } else {
          w = math.min(w, maxW);
          h = math.min(h, maxH);
        }
        final left = signX > 0 ? anchorX : anchorX - w;
        final top = signY > 0 ? anchorY : anchorY - h;
        r = Rect.fromLTWH(left, top, w, h);
      case null:
        return;
    }
    widget.onChanged(r);
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.edit;
    return LayoutBuilder(
      builder: (context, c) {
        // Fit the image inside the box (BoxFit.contain) and make that drawn
        // area the whole gesture/paint surface, so every normalised
        // coordinate maps 1:1 onto real pixels.
        final fit = math.min(c.maxWidth / widget.imageRatio, c.maxHeight);
        final size = Size(fit * widget.imageRatio, fit);
        // An eager pan recognizer: it claims the pointer on touch-down so the
        // surrounding ListView cannot turn a vertical drag of the crop box
        // into a scroll (a plain onPan loses that arena to the scrollable).
        return Center(
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              gestures: <Type, GestureRecognizerFactory>{
                _EagerPanRecognizer:
                    GestureRecognizerFactoryWithHandlers<_EagerPanRecognizer>(
                      _EagerPanRecognizer.new,
                      (r) {
                        r.onStart = (d) {
                          _active = _hit(d.localPosition, e.rect, size);
                          _start = e.rect;
                          _startPos = d.localPosition;
                        };
                        r.onUpdate = (d) =>
                            _drag(d.localPosition - _startPos, size);
                        r.onEnd = (_) {
                          _active = null;
                        };
                        r.onCancel = () {
                          _active = null;
                        };
                      },
                    ),
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Transform.flip(
                    flipX: e.flipH,
                    flipY: e.flipV,
                    child: RotatedBox(
                      quarterTurns: e.rotate ~/ 90,
                      child: Image.file(
                        File(widget.image.path),
                        fit: BoxFit.contain,
                        cacheWidth: 1200,
                        gaplessPlayback: true,
                      ),
                    ),
                  ),
                  CustomPaint(
                    painter: _CropPainter(
                      e.rect,
                      Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Pan recognizer that wins the gesture arena on pointer-down.
class _EagerPanRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.rect, this.accent);
  final Rect rect;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final px = Rect.fromLTWH(
      rect.left * size.width,
      rect.top * size.height,
      rect.width * size.width,
      rect.height * size.height,
    );
    final dim = Paint()..color = Colors.black.withValues(alpha: 0.55);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        Path()..addRect(px),
      ),
      dim,
    );
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(px, line);
    final thin = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..strokeWidth = 0.8;
    for (var i = 1; i < 3; i++) {
      canvas.drawLine(
        Offset(px.left + px.width * i / 3, px.top),
        Offset(px.left + px.width * i / 3, px.bottom),
        thin,
      );
      canvas.drawLine(
        Offset(px.left, px.top + px.height * i / 3),
        Offset(px.right, px.top + px.height * i / 3),
        thin,
      );
    }
    final handle = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const l = 18.0;
    void corner(Offset o, double sx, double sy) {
      canvas.drawLine(o, o + Offset(l * sx, 0), handle);
      canvas.drawLine(o, o + Offset(0, l * sy), handle);
    }

    corner(px.topLeft, 1, 1);
    corner(px.topRight, -1, 1);
    corner(px.bottomLeft, 1, -1);
    corner(px.bottomRight, -1, -1);
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.rect != rect || old.accent != accent;
}
