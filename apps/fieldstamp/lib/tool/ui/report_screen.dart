import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../export.dart';
import '../geo_format.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'gallery_screen.dart';

/// Preview of the PDF report's first page, then Share. The PDF itself is one
/// photo and its record per page (export.dart buildPdf).
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, required this.store, required this.photos});
  final FieldStampStore store;
  final List<StampPhoto> photos;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  bool _busy = false;

  Future<void> _share(BuildContext btn) async {
    if (_busy) return;
    final origin = shareOriginOf(btn);
    setState(() => _busy = true);
    try {
      final bytes = await buildPdf(widget.photos, widget.store);
      await shareBytes(bytes, fileStamp('sitestamp-report', 'pdf'),
          text: tr(zh: 'SiteStamp 巡检报告', en: 'SiteStamp inspection report'), origin: origin);
    } catch (e) {
      if (mounted) dsToast(context, tr(zh: 'PDF 生成失败：$e', en: 'The PDF could not be made: $e'), long: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final store = widget.store;
    final photos = [...widget.photos]..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
    final first = photos.first;
    final pages = photos.length;
    final file = File(store.photoPath(first.fileName));
    const ink = Color(0xFF19241C), muted = Color(0xFF5C695E), line = Color(0xFFCCD5C9);
    TextStyle s(double size, {FontWeight w = FontWeight.w400, Color color = ink}) => sys(size, w, color: color);
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Text(k, style: s(9, color: muted)),
            const SizedBox(width: 12),
            // Values flush right, as on the PDF page.
            Expanded(child: Text(v, textAlign: TextAlign.right, style: narrow(9.5, FontWeight.w500, color: ink))),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: 'PDF 报告', en: 'PDF report'),
        trailing: Builder(
          builder: (btn) => IconButton(
            tooltip: tr(zh: '分享', en: 'Share'),
            onPressed: _busy ? null : () => _share(btn),
            icon: Icon(Icons.ios_share, color: c.ink),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              children: [
                Row(children: [
                  Expanded(child: Text(tr(zh: '巡检记录', en: 'Inspection record'), style: display(22, FontWeight.w700, color: c.ink))),
                  Tag(tr(zh: '$pages 页', en: pages == 1 ? '1 page' : '$pages pages')),
                ]),
                const SizedBox(height: 14),
                // Page 1, drawn as the PDF lays it out (always on white paper).
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
                  decoration: BoxDecoration(color: Colors.white, border: Border.all(color: c.line), borderRadius: BorderRadius.circular(DsRadius.control)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('SiteStamp', style: display(15, FontWeight.w700, color: ink))),
                      Text('1 / $pages', style: narrow(10, FontWeight.w500, color: muted)),
                    ]),
                    const SizedBox(height: 14),
                    Text(store.projectName(first.projectId), style: s(14, w: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('Inspection record · ${formatDateHeader(first.stampWallClock)}', style: s(9, color: muted)),
                    const SizedBox(height: 10),
                    if (file.existsSync())
                      Image(image: thumbProviderFor(file), fit: BoxFit.contain, excludeFromSemantics: true)
                    else
                      AspectRatio(aspectRatio: 4 / 3, child: Container(color: line)),
                    const SizedBox(height: 10),
                    row('Photo', photoLabel(store, first).replaceAll(RegExp(r'[^0-9]'), '')),
                    row('Captured', first.stampTime),
                    row('Location', formatLatLon(first.latitude, first.longitude, store.coordFormat)),
                    row('Altitude / accuracy', '${formatAltitudeFine(first.altitude, store.altUnit)} / ${formatAccuracy(first.accuracy) ?? '—'}'),
                    row('Bearing', formatHeading(first.heading)),
                    if (first.note.isNotEmpty) ...[
                      Container(height: 1, color: line, margin: const EdgeInsets.symmetric(vertical: 8)),
                      Text('Note: ${first.note}', style: s(9)),
                    ],
                  ]),
                ),
                const SizedBox(height: 14),
                Text(tr(zh: '每页一张照片和它的记录，照片按项目归在一起。', en: 'One photo and its record per page. Photos remain grouped under the project.'),
                    style: sys(13, FontWeight.w400, color: c.muted)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Builder(
              builder: (btn) => DsButton(
                label: _busy ? tr(zh: '正在生成…', en: 'Making the PDF…') : tr(zh: '分享 PDF 报告', en: 'Share PDF report'),
                icon: Icons.ios_share,
                onPressed: _busy ? null : () => _share(btn),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
