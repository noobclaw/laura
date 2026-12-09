import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../core/l10n.dart';
import 'geo_format.dart';
import 'models.dart';
import 'store.dart';

/// The ledger's header row (nine columns, no commas inside a name).
String csvHeader() => tr(
      zh: '文件,项目,时间,纬度,经度,海拔_米,精度_米,方位_度,备注',
      en: 'file,project,timestamp,latitude,longitude,altitude_m,accuracy_m,heading_deg,note', zht: '檔案,專案,時間,緯度,經度,海拔_公尺,精度_公尺,方位_度,備註', ja: 'ファイル,プロジェクト,日時,緯度,経度,標高_m,精度_m,方位_度,メモ', ko: '파일,프로젝트,시각,위도,경도,고도_m,정확도_m,방위_도,메모', de: 'Datei,Projekt,Zeitstempel,Breite,Länge,Höhe_m,Genauigkeit_m,Richtung_Grad,Notiz', fr: 'fichier,projet,horodatage,latitude,longitude,altitude_m,precision_m,cap_deg,note', es: 'archivo,proyecto,fecha_hora,latitud,longitud,altitud_m,precision_m,rumbo_grados,nota', pt: 'arquivo,projeto,data_hora,latitude,longitude,altitude_m,precisao_m,direcao_graus,nota', it: 'file,progetto,data_ora,latitudine,longitudine,altitudine_m,precisione_m,direzione_gradi,nota',
    );

/// Build a CSV ledger of the given photos.
String buildCsv(List<StampPhoto> photos, FieldStampStore store) {
  // Column names follow the app language; the values stay machine-readable
  // (decimal point, ISO-like timestamps) in every language.
  final rows = <String>[csvHeader()];
  for (final p in photos) {
    rows.add([
      p.fileName,
      csvField(store.projectName(p.projectId)),
      p.stampTime,
      p.latitude?.toStringAsFixed(6) ?? '',
      p.longitude?.toStringAsFixed(6) ?? '',
      p.altitude?.toStringAsFixed(1) ?? '',
      p.accuracy?.toStringAsFixed(1) ?? '',
      p.heading == null ? '' : '${(((p.heading! % 360) + 360) % 360).round() % 360}',
      csvField(p.note),
    ].join(','));
  }
  return rows.join('\n');
}

/// Build a one-photo-per-page PDF inspection report.
Future<Uint8List> buildPdf(
    List<StampPhoto> photos, FieldStampStore store) async {
  // pdf's built-in Helvetica covers Latin-1 only: Chinese project names and
  // even the "—" dash rendered as boxes. Noto Sans SC (GB2312 subset, 2 MB)
  // is bundled so every string in the report is real glyphs.
  // Japanese, Korean and Traditional Chinese get their own glyph shapes
  // first; every face falls back to the others for mixed-script notes.
  Future<pw.Font> load(String name) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$name-Subset.ttf'));
  final faces = {
    'SC': await load('NotoSansSC'),
    'JP': await load('NotoSansJP'),
    'KR': await load('NotoSansKR'),
    'TC': await load('NotoSansTC'),
  };
  final first = switch (AppLanguage.effectiveCode) { 'ja' => 'JP', 'ko' => 'KR', 'zht' => 'TC', _ => 'SC' };
  final font = faces[first]!;
  final fallback = [for (final e in faces.entries) if (e.key != first) e.value];
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: font, bold: font, italic: font, boldItalic: font, fontFallback: fallback),
  );
  // Oldest first, numbered within the project, one photo and its record per
  // page (the layout the in-app preview mirrors).
  final ordered = [...photos]..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
  final total = ordered.length;
  const ink = PdfColor.fromInt(0xFF19241C);
  const muted = PdfColor.fromInt(0xFF5C695E);
  const line = PdfColor.fromInt(0xFFCCD5C9);
  for (var i = 0; i < ordered.length; i++) {
    final p = ordered[i];
    final inProject = store.photosForProject(p.projectId);
    final number = inProject.length - inProject.indexWhere((x) => x.id == p.id);
    Uint8List? thumb;
    try {
      final file = File(store.photoPath(p.fileName));
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        thumb = await compute(_downscaleJpg, bytes);
      }
    } catch (_) {}

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(children: [
              pw.Expanded(
                child: pw.Text('SiteStamp',
                    style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: ink)),
              ),
              pw.Text('${i + 1} / $total', style: const pw.TextStyle(fontSize: 9, color: muted)),
            ]),
            pw.SizedBox(height: 16),
            pw.Text(store.projectName(p.projectId),
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: ink)),
            pw.SizedBox(height: 2),
            pw.Text('${tr(zh: '巡检记录', en: 'Inspection record', zht: '巡檢紀錄', ja: '点検記録', ko: '점검 기록', de: 'Prüfprotokoll', fr: 'Relevé d’inspection', es: 'Registro de inspección', pt: 'Registro de inspeção', it: 'Verbale di ispezione')} · ${formatDateHeader(p.stampWallClock)}',
                style: const pw.TextStyle(fontSize: 9, color: muted)),
            pw.SizedBox(height: 12),
            if (thumb != null)
              pw.Center(child: pw.Image(pw.MemoryImage(thumb), height: 400, fit: pw.BoxFit.contain))
            else
              pw.Container(
                height: 200,
                alignment: pw.Alignment.center,
                child: pw.Text(tr(zh: '（图片不可用）', en: '(image unavailable)', zht: '（圖片無法使用）', ja: '（画像を表示できません）', ko: '(이미지를 사용할 수 없음)', de: '(Bild nicht verfügbar)', fr: '(image indisponible)', es: '(imagen no disponible)', pt: '(imagem indisponível)', it: '(immagine non disponibile)'), style: const pw.TextStyle(color: PdfColors.grey)),
              ),
            pw.SizedBox(height: 14),
            _row(pdfLabelPhoto(), number.toString().padLeft(3, '0'), line),
            _row(pdfLabelCaptured(), p.stampTime, line),
            _row(pdfLabelLocation(),
                formatLatLon(p.latitude, p.longitude, store.coordFormat, noFix: tr(zh: '没有 GPS 定位', en: 'No GPS fix', zht: '沒有 GPS 定位', ja: 'GPS 未測位', ko: 'GPS 위치 없음', de: 'Kein GPS-Fix', fr: 'Pas de position GPS', es: 'Sin señal GPS', pt: 'Sem posição GPS', it: 'Nessuna posizione GPS')), line),
            _row(pdfLabelAltAcc(),
                '${formatAltitudeFine(p.altitude, store.altUnit)} / ${formatAccuracy(p.accuracy) ?? '—'}', line),
            _row(pdfLabelBearing(), formatHeading(p.heading), line),
            _row(pdfLabelFile(), p.fileName, line),
            if (p.note.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Text('${pdfLabelNote()}: ${p.note}', style: const pw.TextStyle(fontSize: 10, color: ink)),
            ],
            pw.Spacer(),
            pw.Text(tr(zh: '由 SiteStamp 离线生成。这些数据从未离开设备。', en: 'Generated offline by SiteStamp. This data never left the device.', zht: '由 SiteStamp 離線產生。這些資料從未離開裝置。', ja: 'SiteStamp がオフラインで作成。このデータは端末の外に出ていません。', ko: 'SiteStamp에서 오프라인으로 생성. 이 데이터는 기기를 떠난 적이 없습니다.', de: 'Offline mit SiteStamp erstellt. Diese Daten haben das Gerät nie verlassen.', fr: 'Généré hors ligne par SiteStamp. Ces données n’ont jamais quitté l’appareil.', es: 'Generado sin conexión por SiteStamp. Estos datos nunca salieron del dispositivo.', pt: 'Gerado offline pelo SiteStamp. Estes dados nunca saíram do aparelho.', it: 'Generato offline da SiteStamp. Questi dati non hanno mai lasciato il dispositivo.'),
                style: const pw.TextStyle(fontSize: 8, color: muted)),
          ],
        ),
      ),
    );
  }
  return doc.save();
}

String pdfLabelPhoto() => tr(zh: '照片', en: 'Photo', zht: '照片', ja: '写真', ko: '사진', de: 'Foto', fr: 'Photo', es: 'Foto', pt: 'Foto', it: 'Foto');
String pdfLabelCaptured() => tr(zh: '拍摄时间', en: 'Captured', zht: '拍攝時間', ja: '撮影日時', ko: '촬영 시각', de: 'Aufgenommen', fr: 'Prise le', es: 'Hecha el', pt: 'Tirada em', it: 'Scattata il');
String pdfLabelLocation() => tr(zh: '位置', en: 'Location', zht: '位置', ja: '位置', ko: '위치', de: 'Standort', fr: 'Position', es: 'Ubicación', pt: 'Local', it: 'Posizione');
String pdfLabelAltAcc() => tr(zh: '海拔 / 精度', en: 'Altitude / accuracy', zht: '海拔 / 精度', ja: '標高 / 精度', ko: '고도 / 정확도', de: 'Höhe / Genauigkeit', fr: 'Altitude / précision', es: 'Altitud / precisión', pt: 'Altitude / precisão', it: 'Altitudine / precisione');
String pdfLabelBearing() => tr(zh: '方位', en: 'Bearing', zht: '方位', ja: '方位', ko: '방위', de: 'Richtung', fr: 'Cap', es: 'Rumbo', pt: 'Direção', it: 'Direzione');
String pdfLabelFile() => tr(zh: '文件', en: 'File', zht: '檔案', ja: 'ファイル', ko: '파일', de: 'Datei', fr: 'Fichier', es: 'Archivo', pt: 'Arquivo', it: 'File');
String pdfLabelNote() => tr(zh: '备注', en: 'Note', zht: '備註', ja: 'メモ', ko: '메모', de: 'Notiz', fr: 'Note', es: 'Nota', pt: 'Nota', it: 'Nota');

pw.Widget _row(String k, String v, PdfColor line) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: line, width: 0.5))),
      child: pw.Row(children: [
        pw.SizedBox(width: 130, child: pw.Text(k, style: const pw.TextStyle(fontSize: 9, color: PdfColor.fromInt(0xFF5C695E)))),
        pw.Expanded(child: pw.Text(v, textAlign: pw.TextAlign.right, style: const pw.TextStyle(fontSize: 10))),
      ]),
    );

/// Downscale a JPEG for embedding in the PDF so the report stays small.
Uint8List _downscaleJpg(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;
  final resized =
      decoded.width > 1200 ? img.copyResize(decoded, width: 1200) : decoded;
  return img.encodeJpg(resized, quality: 80);
}

/// Where the share sheet should anchor. iPad presents it as a popover and
/// share_plus refuses to open one without an origin rect — every export on
/// iPad failed with a FlutterError before this was passed (audit R3).
/// Call from a button's own context so the popover points at it.
Rect shareOriginOf(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) {
    final size = MediaQuery.sizeOf(context);
    return Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2), width: 1, height: 1);
  }
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Write [data] to a temp file and open the native share sheet.
Future<void> shareBytes(Uint8List data, String fileName,
    {String? text, Rect? origin}) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/$fileName');
  await f.writeAsBytes(data, flush: true);
  await SharePlus.instance.share(ShareParams(
    files: [XFile(f.path)],
    text: text,
    sharePositionOrigin: origin,
  ));
}

/// Share the raw stamped JPEG files (the watermark is already burned in).
Future<void> sharePhotos(List<StampPhoto> photos, FieldStampStore store,
    {Rect? origin}) async {
  final files = <XFile>[];
  for (final p in photos) {
    final path = store.photoPath(p.fileName);
    if (await File(path).exists()) files.add(XFile(path));
  }
  if (files.isEmpty) return;
  await SharePlus.instance
      .share(ShareParams(files: files, sharePositionOrigin: origin));
}
