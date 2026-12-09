import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../engine/jobs.dart';
import '../engine/resize_math.dart';
import '../models.dart';
import '../pro.dart';
import '../store.dart';
import 'tool_flow.dart';
import 'widgets.dart';

enum _Mode { quality, size }

enum _Unit { kb, mb }

/// Compress: by quality or to a target file size. Native codec path.
class CompressScreen extends StatefulWidget {
  const CompressScreen({super.key, required this.store});
  final PicboxStore store;

  @override
  State<CompressScreen> createState() => _CompressScreenState();
}

class _CompressScreenState extends State<CompressScreen> {
  _Mode _mode = _Mode.quality;
  int _quality = 80;
  int _target = 500;
  _Unit _unit = _Unit.kb;
  ImageFormat? _format; // null = keep source format (HEIC → JPEG)
  bool _keepExif = true;

  static const _key = 'compress';

  @override
  void initState() {
    super.initState();
    final s = widget.store.settingsFor(_key);
    if (s != null) {
      _mode = s['mode'] == 'size' ? _Mode.size : _Mode.quality;
      _quality = (s['quality'] as num?)?.toInt() ?? 80;
      _target = (s['target'] as num?)?.toInt() ?? 500;
      _unit = s['unit'] == 'mb' ? _Unit.mb : _Unit.kb;
      final f = s['format'] as String?;
      _format = f == null ? null : ImageFormatX.fromName(f);
      _keepExif = s['keepExif'] as bool? ?? true;
    }
  }

  void _remember() => widget.store.rememberSettings(_key, {
        'mode': _mode.name,
        'quality': _quality,
        'target': _target,
        'unit': _unit.name,
        'format': _format?.name,
        'keepExif': _keepExif,
      });

  int get _targetBytes => _target * (_unit == _Unit.kb ? 1024 : 1024 * 1024);

  ImageFormat _outFormat(SourceImage s) {
    final f = _format ?? (s.format == ImageFormat.heic ? ImageFormat.jpeg : s.format);
    return f.writable ? f : ImageFormat.jpeg;
  }

  Future<JobResult> _runOne(SourceImage src, RunContext ctx) async {
    final fmt = _outFormat(src);
    final path = ctx.pathFor(src, fmt.extension);
    // Transparent PNG/WebP → JPEG: flatten on white first (native = black).
    final input = await ensureOpaqueSource(src, fmt, ctx.outDir);
    String? note;
    List<int> bytes;
    if (_mode == _Mode.quality) {
      if (fmt == ImageFormat.png) {
        // PNG is lossless: the slider cannot shrink it. Re-encode as-is but
        // say so instead of pretending.
        note = tr(zh: 'PNG 无损,画质设置无效', en: 'PNG is lossless; quality has no effect', zht: 'PNG 為無失真格式,畫質設定無效', ja: 'PNG は可逆圧縮のため画質設定は効きません', ko: 'PNG는 무손실이라 화질 설정이 적용되지 않습니다', de: 'PNG ist verlustfrei; Qualität hat keine Wirkung', fr: 'PNG est sans perte ; la qualité est sans effet', es: 'PNG es sin pérdida; la calidad no influye', pt: 'PNG é sem perdas; a qualidade não tem efeito', it: 'PNG è senza perdita; la qualità non ha effetto');
      }
      bytes = await nativeEncode(input,
          format: fmt, quality: _quality, keepExif: _keepExif, srcW: src.width, srcH: src.height,
          orientation: input == src.path ? src.orientation : 1);
    } else {
      final r = await nativeCompressToSize(src,
          format: fmt, targetBytes: _targetBytes, keepExif: _keepExif, inputPath: input);
      bytes = r.bytes;
      if (!r.search.hitTarget) {
        note = tr(zh: '已尽力,仍略大于目标', en: 'Best effort; still above target', zht: '已盡力,仍略大於目標', ja: 'できる限り縮めましたが目標をわずかに超えています', ko: '최대한 줄였지만 목표보다 조금 큽니다', de: 'Bestmöglich, aber noch über dem Ziel', fr: 'Au mieux, mais encore au-dessus de la cible', es: 'Lo máximo posible; aún supera el objetivo', pt: 'O máximo possível; ainda acima da meta', it: 'Il massimo possibile; ancora sopra l’obiettivo');
      } else if (r.search.params.scale < 0.999) {
        note = tr(
            zh: '已缩小到 ${(r.search.params.scale * 100).round()}% 以达标',
            en: 'Scaled to ${(r.search.params.scale * 100).round()}% to hit the target',
            zht: '已縮小到 ${(r.search.params.scale * 100).round()}% 以符合目標',
            ja: '目標に収めるため ${(r.search.params.scale * 100).round()}% に縮小',
            ko: '목표에 맞추려고 ${(r.search.params.scale * 100).round()}%로 축소',
            de: 'Auf ${(r.search.params.scale * 100).round()} % skaliert, um das Ziel zu erreichen',
            fr: 'Réduite à ${(r.search.params.scale * 100).round()} % pour atteindre la cible',
            es: 'Reducida al ${(r.search.params.scale * 100).round()} % para cumplir el objetivo',
            pt: 'Reduzida para ${(r.search.params.scale * 100).round()}% para atingir a meta',
            it: 'Ridotta al ${(r.search.params.scale * 100).round()}% per rientrare nell’obiettivo');
      }
    }
    await File(path).writeAsBytes(bytes, flush: true);
    final p = await probeFile(path);
    return JobResult(
      source: src,
      outputPath: path,
      outputBytes: p.bytes,
      outputWidth: p.info.width,
      outputHeight: p.info.height,
      outputFormat: fmt,
      note: note,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ToolScaffold(
      kind: ToolKind.compress,
      store: widget.store,
      runOne: _runOne,
      onBeforeRun: _remember,
      blocker: _mode == _Mode.size && _target <= 0
          ? tr(zh: '请输入目标大小', en: 'Enter a target size', zht: '請輸入目標大小', ja: '目標サイズを入力してください', ko: '목표 용량을 입력하세요', de: 'Zielgröße eingeben', fr: 'Saisissez une taille cible', es: 'Introduce un tamaño objetivo', pt: 'Informe um tamanho-alvo', it: 'Inserisci una dimensione obiettivo')
          : null,
      options: (context, images) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            title: tr(zh: '压缩方式', en: 'Method', zht: '壓縮方式', ja: '圧縮方法', ko: '압축 방식', de: 'Methode', fr: 'Méthode', es: 'Método', pt: 'Método', it: 'Metodo'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<_Mode>(
                  segments: [
                    ButtonSegment(value: _Mode.quality, label: Text(tr(zh: '按画质', en: 'By quality', zht: '依畫質', ja: '画質で', ko: '화질 기준', de: 'Nach Qualität', fr: 'Par qualité', es: 'Por calidad', pt: 'Por qualidade', it: 'Per qualità')), icon: const Icon(Icons.tune_rounded)),
                    ButtonSegment(value: _Mode.size, label: Text(tr(zh: '指定大小', en: 'Target size', zht: '指定大小', ja: 'サイズ指定', ko: '용량 지정', de: 'Zielgröße', fr: 'Taille cible', es: 'Tamaño objetivo', pt: 'Tamanho-alvo', it: 'Dimensione')), icon: const Icon(Icons.straighten_rounded)),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => setState(() => _mode = s.first),
                ),
                const SizedBox(height: 14),
                if (_mode == _Mode.quality) ...[
                  QualitySlider(value: _quality, onChanged: (v) => setState(() => _quality = v)),
                  Text(
                    _quality >= 85
                        ? tr(zh: '几乎无损,适合存档', en: 'Near-lossless, good for archiving', zht: '幾乎無失真,適合存檔', ja: 'ほぼ劣化なし、保存用に', ko: '거의 무손실, 보관용', de: 'Fast verlustfrei, gut zum Archivieren', fr: 'Quasi sans perte, idéal pour archiver', es: 'Casi sin pérdida, ideal para archivar', pt: 'Quase sem perdas, bom para arquivar', it: 'Quasi senza perdita, per archiviare')
                        : _quality >= 60
                            ? tr(zh: '肉眼难辨,适合分享', en: 'Hard to tell apart, good for sharing', zht: '肉眼難辨,適合分享', ja: '見た目ではほぼ分からない、共有向け', ko: '눈으로 구분하기 어려움, 공유용', de: 'Kaum zu unterscheiden, gut zum Teilen', fr: 'Différence à peine visible, idéal pour partager', es: 'Casi imperceptible, ideal para compartir', pt: 'Quase imperceptível, bom para compartilhar', it: 'Differenza quasi invisibile, per condividere')
                            : tr(zh: '明显压缩,体积最小', en: 'Visible compression, smallest files', zht: '明顯壓縮,檔案最小', ja: '圧縮が目に見える、ファイルは最小', ko: '압축이 눈에 띄지만 파일이 가장 작음', de: 'Sichtbare Kompression, kleinste Dateien', fr: 'Compression visible, fichiers les plus légers', es: 'Compresión visible, archivos más pequeños', pt: 'Compressão visível, arquivos menores', it: 'Compressione visibile, file più piccoli'),
                    style: text.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ] else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: IntField(
                          label: tr(zh: '每张不超过', en: 'Each image under', zht: '每張不超過', ja: '1枚あたり最大', ko: '장당 최대', de: 'Jedes Bild unter', fr: 'Chaque image sous', es: 'Cada imagen por debajo de', pt: 'Cada imagem abaixo de', it: 'Ogni immagine sotto'),
                          value: _target,
                          min: 1,
                          max: 100000,
                          onChanged: (v) => setState(() => _target = v ?? 0),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SegmentedButton<_Unit>(
                        segments: const [
                          ButtonSegment(value: _Unit.kb, label: Text('KB')),
                          ButtonSegment(value: _Unit.mb, label: Text('MB')),
                        ],
                        selected: {_unit},
                        onSelectionChanged: (s) => setState(() => _unit = s.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (v, u, l) in [(200, _Unit.kb, '200 KB'), (500, _Unit.kb, '500 KB'), (1, _Unit.mb, '1 MB'), (2, _Unit.mb, '2 MB')])
                        ActionChip(
                          label: Text(l),
                          onPressed: () => setState(() {
                            _target = v;
                            _unit = u;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(
                      zh: '先降画质(最低 20),仍超标时再缩小尺寸。目标 ${formatBytes(_targetBytes)}。',
                      en: 'Quality is lowered first (down to 20), then the image is scaled down if still too large. Target ${formatBytes(_targetBytes)}.',
                      zht: '先降低畫質(最低 20),仍超過時再縮小尺寸。目標 ${formatBytes(_targetBytes)}。',
                      ja: 'まず画質を下げ(最低 20)、それでも大きければ縮小します。目標 ${formatBytes(_targetBytes)}。',
                      ko: '먼저 화질을 낮추고(최저 20), 그래도 크면 크기를 줄입니다. 목표 ${formatBytes(_targetBytes)}.',
                      de: 'Erst wird die Qualität gesenkt (bis 20), dann bei Bedarf verkleinert. Ziel: ${formatBytes(_targetBytes)}.',
                      fr: 'La qualité baisse d’abord (jusqu’à 20), puis l’image est réduite si besoin. Cible : ${formatBytes(_targetBytes)}.',
                      es: 'Primero baja la calidad (hasta 20) y, si aún es grande, se reduce la imagen. Objetivo: ${formatBytes(_targetBytes)}.',
                      pt: 'Primeiro a qualidade cai (até 20); se ainda for grande, a imagem é reduzida. Meta: ${formatBytes(_targetBytes)}.',
                      it: 'Prima si abbassa la qualità (fino a 20), poi se serve si riduce l’immagine. Obiettivo: ${formatBytes(_targetBytes)}.',
                    ),
                    style: text.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: tr(zh: '输出', en: 'Output', zht: '輸出', ja: '出力', ko: '출력', de: 'Ausgabe', fr: 'Sortie', es: 'Salida', pt: 'Saída', it: 'Output'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FormatChoice(
                  value: _format,
                  allowSame: true,
                  pro: widget.store.pro,
                  onChanged: (f) => setState(() => _format = f),
                  onProNeeded: () => showProSheet(context,
                      reason: tr(zh: 'WebP 导出是 Pro 功能。', en: 'WebP export is a Pro feature.', zht: 'WebP 匯出是 Pro 功能。', ja: 'WebP 書き出しは Pro の機能です。', ko: 'WebP 내보내기는 Pro 기능입니다.', de: 'WebP-Export ist eine Pro-Funktion.', fr: 'L’export WebP est une fonction Pro.', es: 'Exportar a WebP es una función Pro.', pt: 'Exportar em WebP é um recurso Pro.', it: 'L’esportazione WebP è una funzione Pro.')),
                ),
                if (_format == null && images.any((s) => s.shownFormat == ImageFormat.heic))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(tr(zh: 'HEIC 会输出为 JPEG', en: 'HEIC will be written as JPEG', zht: 'HEIC 會輸出為 JPEG', ja: 'HEIC は JPEG で書き出します', ko: 'HEIC는 JPEG로 저장됩니다', de: 'HEIC wird als JPEG gespeichert', fr: 'Le HEIC sera enregistré en JPEG', es: 'HEIC se guardará como JPEG', pt: 'HEIC será salvo como JPEG', it: 'HEIC sarà salvato come JPEG'),
                        style: text.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                  ),
                SwitchRow(
                  label: tr(zh: '保留拍摄信息 (EXIF)', en: 'Keep photo info (EXIF)', zht: '保留拍攝資訊 (EXIF)', ja: '撮影情報を残す (EXIF)', ko: '촬영 정보 유지 (EXIF)', de: 'Fotoinfos behalten (EXIF)', fr: 'Garder les infos photo (EXIF)', es: 'Conservar datos de la foto (EXIF)', pt: 'Manter dados da foto (EXIF)', it: 'Mantieni info foto (EXIF)'),
                  subtitle: tr(zh: '关闭则同时去掉位置等元数据', en: 'Off also drops location and other metadata', zht: '關閉時也會一併移除位置等中繼資料', ja: 'オフにすると位置情報などのメタデータも消えます', ko: '끄면 위치 등 메타데이터도 함께 제거됩니다', de: 'Aus entfernt auch Ort und andere Metadaten', fr: 'Désactivé, retire aussi le lieu et les autres métadonnées', es: 'Desactivado también quita la ubicación y otros metadatos', pt: 'Desligado também remove a localização e outros metadados', it: 'Disattivato rimuove anche posizione e altri metadati'),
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
