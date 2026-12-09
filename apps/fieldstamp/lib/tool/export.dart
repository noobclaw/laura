import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'geo_format.dart';
import 'models.dart';
import 'store.dart';

/// Build a CSV ledger of the given photos.
String buildCsv(List<StampPhoto> photos, FieldStampStore store) {
  final rows = <String>[
    'file,project,timestamp,latitude,longitude,altitude_m,accuracy_m,heading_deg,note',
  ];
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
  final fontData = await rootBundle.load('assets/fonts/NotoSansSC-Subset.ttf');
  final font = pw.Font.ttf(fontData);
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: font, bold: font, italic: font, boldItalic: font),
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
            pw.Text('Inspection record · ${formatDateHeader(p.stampWallClock)}',
                style: const pw.TextStyle(fontSize: 9, color: muted)),
            pw.SizedBox(height: 12),
            if (thumb != null)
              pw.Center(child: pw.Image(pw.MemoryImage(thumb), height: 400, fit: pw.BoxFit.contain))
            else
              pw.Container(
                height: 200,
                alignment: pw.Alignment.center,
                child: pw.Text('(image unavailable)', style: const pw.TextStyle(color: PdfColors.grey)),
              ),
            pw.SizedBox(height: 14),
            _row('Photo', number.toString().padLeft(3, '0'), line),
            _row('Captured', p.stampTime, line),
            _row('Location', formatLatLon(p.latitude, p.longitude, store.coordFormat), line),
            _row('Altitude / accuracy',
                '${formatAltitudeFine(p.altitude, store.altUnit)} / ${formatAccuracy(p.accuracy) ?? '—'}', line),
            _row('Bearing', formatHeading(p.heading), line),
            _row('File', p.fileName, line),
            if (p.note.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Text('Note: ${p.note}', style: const pw.TextStyle(fontSize: 10, color: ink)),
            ],
            pw.Spacer(),
            pw.Text('Generated offline by SiteStamp. This data never left the device.',
                style: const pw.TextStyle(fontSize: 8, color: muted)),
          ],
        ),
      ),
    );
  }
  return doc.save();
}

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
