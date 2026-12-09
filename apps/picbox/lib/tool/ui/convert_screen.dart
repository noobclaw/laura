import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../engine/jobs.dart';
import '../models.dart';
import '../pro.dart';
import '../store.dart';
import 'tool_flow.dart';
import 'widgets.dart';

/// Format conversion. JPEG / PNG / WebP / HEIC in → JPEG / PNG / WebP out.
/// Transparent PNG/WebP → JPEG goes through Dart so the alpha is composited
/// on white (the native encoders would leave black).
class ConvertScreen extends StatefulWidget {
  const ConvertScreen({super.key, required this.store});
  final PicboxStore store;

  @override
  State<ConvertScreen> createState() => _ConvertScreenState();
}

class _ConvertScreenState extends State<ConvertScreen> {
  ImageFormat _format = ImageFormat.jpeg;
  int _quality = 90;
  bool _keepExif = true;

  static const _key = 'convert';

  @override
  void initState() {
    super.initState();
    final s = widget.store.settingsFor(_key);
    if (s != null) {
      _format = ImageFormatX.fromName(s['format'] as String?);
      if (!_format.writable) _format = ImageFormat.jpeg;
      _quality = (s['quality'] as num?)?.toInt() ?? 90;
      _keepExif = s['keepExif'] as bool? ?? true;
    }
  }

  void _remember() => widget.store.rememberSettings(_key, {
        'format': _format.name,
        'quality': _quality,
        'keepExif': _keepExif,
      });

  Future<JobResult> _runOne(SourceImage src, RunContext ctx) async {
    final fmt = _format;
    final path = ctx.pathFor(src, fmt.extension);
    final probe = await probeFile(src.path);
    final needsWhiteFill = fmt == ImageFormat.jpeg && probe.info.hasAlpha;
    if (!needsWhiteFill) {
      final bytes = await nativeEncode(src.path,
          format: fmt, quality: _quality, keepExif: _keepExif, srcW: src.width, srcH: src.height);
      await File(path).writeAsBytes(bytes, flush: true);
      final p = await probeFile(path);
      return JobResult(
        source: src,
        outputPath: path,
        outputBytes: p.bytes,
        outputWidth: p.info.width,
        outputHeight: p.info.height,
        outputFormat: fmt,
        // On iOS the photo picker hands every library photo over as a JPEG,
        // HEIC originals included, so "same format" cannot be known there and
        // saying it under a HEIC-to-JPG conversion reads as "nothing happened".
        note: !Platform.isIOS && src.shownFormat == fmt
            ? tr(zh: '格式相同,已重新编码', en: 'Same format, re-encoded', zht: '格式相同,已重新編碼', ja: '同じ形式で再エンコード', ko: '같은 형식으로 다시 인코딩', de: 'Gleiches Format, neu kodiert', fr: 'Même format, réencodé', es: 'Mismo formato, recodificado', pt: 'Mesmo formato, recodificado', it: 'Stesso formato, ricodificato')
            : null,
      );
    }
    final out = await runDartJob(DartJobSpec(
      inputPath: src.path,
      outputPath: path,
      format: fmt,
      quality: _quality,
      keepMetadata: _keepExif,
      edit: const DartEdit(fillWhiteIfAlpha: true),
    ));
    return JobResult(
      source: src,
      outputPath: path,
      outputBytes: out.bytes,
      outputWidth: out.width,
      outputHeight: out.height,
      outputFormat: fmt,
      note: tr(zh: '透明区域已填白', en: 'Transparency filled with white', zht: '透明區域已填白', ja: '透明部分は白で塗りつぶし', ko: '투명 영역을 흰색으로 채움', de: 'Transparenz weiß gefüllt', fr: 'Transparence remplie de blanc', es: 'Transparencia rellena de blanco', pt: 'Transparência preenchida de branco', it: 'Trasparenza riempita di bianco'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ToolScaffold(
      kind: ToolKind.convert,
      store: widget.store,
      runOne: _runOne,
      onBeforeRun: _remember,
      options: (context, images) {
        final counts = <ImageFormat, int>{};
        for (final s in images) {
          counts.update(s.shownFormat, (v) => v + 1, ifAbsent: () => 1);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (images.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final e in counts.entries)
                      Chip(
                        avatar: Icon(Icons.image_outlined, size: 16, color: cs.onSurfaceVariant),
                        label: Text('${e.key.label} × ${e.value}'),
                      ),
                    Chip(
                      avatar: Icon(Icons.arrow_forward_rounded, size: 16, color: cs.primary),
                      label: Text(_format.label),
                      backgroundColor: cs.primaryContainer,
                    ),
                  ],
                ),
              ),
            SectionCard(
              title: tr(zh: '转换为', en: 'Convert to', zht: '轉換為', ja: '変換先', ko: '변환 형식', de: 'Konvertieren in', fr: 'Convertir en', es: 'Convertir a', pt: 'Converter para', it: 'Converti in'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FormatChoice(
                    value: _format,
                    pro: widget.store.pro,
                    onChanged: (f) => setState(() => _format = f ?? ImageFormat.jpeg),
                    onProNeeded: () => showProSheet(context,
                        reason: tr(zh: 'WebP 导出是 Pro 功能。', en: 'WebP export is a Pro feature.', zht: 'WebP 匯出是 Pro 功能。', ja: 'WebP 書き出しは Pro の機能です。', ko: 'WebP 내보내기는 Pro 기능입니다.', de: 'WebP-Export ist eine Pro-Funktion.', fr: 'L’export WebP est une fonction Pro.', es: 'Exportar a WebP es una función Pro.', pt: 'Exportar em WebP é um recurso Pro.', it: 'L’esportazione WebP è una funzione Pro.')),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    switch (_format) {
                      ImageFormat.jpeg => tr(zh: '兼容性最好;不支持透明,透明区域填白', en: 'Most compatible; no transparency (filled white)', zht: '相容性最好;不支援透明,透明區域填白', ja: '互換性が最も高い。透明は非対応(白で塗りつぶし)', ko: '호환성 최고, 투명 미지원(흰색으로 채움)', de: 'Am kompatibelsten; keine Transparenz (weiß gefüllt)', fr: 'Le plus compatible ; pas de transparence (fond blanc)', es: 'El más compatible; sin transparencia (fondo blanco)', pt: 'Mais compatível; sem transparência (fundo branco)', it: 'Il più compatibile; niente trasparenza (fondo bianco)'),
                      ImageFormat.png => tr(zh: '无损、支持透明;文件较大', en: 'Lossless with transparency; larger files', zht: '無失真且支援透明;檔案較大', ja: '可逆・透明対応。ファイルは大きめ', ko: '무손실·투명 지원, 파일이 큼', de: 'Verlustfrei mit Transparenz; größere Dateien', fr: 'Sans perte, avec transparence ; fichiers plus lourds', es: 'Sin pérdida y con transparencia; archivos más grandes', pt: 'Sem perdas e com transparência; arquivos maiores', it: 'Senza perdita, con trasparenza; file più grandi'),
                      ImageFormat.webp => tr(zh: '体积小、支持透明;老设备可能不识别', en: 'Small with transparency; older devices may not open it', zht: '檔案小且支援透明;舊裝置可能無法開啟', ja: '小さく透明対応。古い機器では開けない場合あり', ko: '작고 투명 지원, 구형 기기에서 안 열릴 수 있음', de: 'Klein mit Transparenz; ältere Geräte öffnen es evtl. nicht', fr: 'Léger, avec transparence ; certains anciens appareils ne l’ouvrent pas', es: 'Pequeño y con transparencia; algunos equipos antiguos no lo abren', pt: 'Pequeno e com transparência; aparelhos antigos podem não abrir', it: 'Leggero, con trasparenza; i dispositivi vecchi potrebbero non aprirlo'),
                      _ => '',
                    },
                    style: text.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  QualitySlider(
                    value: _quality,
                    enabled: _format != ImageFormat.png,
                    onChanged: (v) => setState(() => _quality = v),
                  ),
                  SwitchRow(
                    label: tr(zh: '保留拍摄信息 (EXIF)', en: 'Keep photo info (EXIF)', zht: '保留拍攝資訊 (EXIF)', ja: '撮影情報を残す (EXIF)', ko: '촬영 정보 유지 (EXIF)', de: 'Fotoinfos behalten (EXIF)', fr: 'Garder les infos photo (EXIF)', es: 'Conservar datos de la foto (EXIF)', pt: 'Manter dados da foto (EXIF)', it: 'Mantieni info foto (EXIF)'),
                    subtitle: _format == ImageFormat.webp
                        ? tr(zh: 'iOS 上 WebP 无法写入 EXIF', en: 'iOS cannot write EXIF into WebP', zht: 'iOS 無法把 EXIF 寫入 WebP', ja: 'iOS では WebP に EXIF を書き込めません', ko: 'iOS에서는 WebP에 EXIF를 쓸 수 없습니다', de: 'iOS kann kein EXIF in WebP schreiben', fr: 'iOS ne peut pas écrire d’EXIF dans un WebP', es: 'iOS no puede escribir EXIF en WebP', pt: 'O iOS não grava EXIF em WebP', it: 'iOS non può scrivere EXIF nei WebP')
                        : null,
                    value: _keepExif,
                    onChanged: (v) => setState(() => _keepExif = v),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
