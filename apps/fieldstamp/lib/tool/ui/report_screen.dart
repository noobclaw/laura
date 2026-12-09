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
          text: tr(zh: 'SiteStamp 巡检报告', en: 'SiteStamp inspection report', zht: 'SiteStamp 巡檢報告', ja: 'SiteStamp 点検レポート', ko: 'SiteStamp 점검 보고서', de: 'SiteStamp-Prüfbericht', fr: 'Rapport d’inspection SiteStamp', es: 'Informe de inspección SiteStamp', pt: 'Relatório de inspeção SiteStamp', it: 'Report di ispezione SiteStamp'), origin: origin);
    } catch (e) {
      if (mounted) dsToast(context, tr(zh: 'PDF 生成失败：$e', en: 'The PDF could not be made: $e', zht: '無法產生 PDF：$e', ja: 'PDF を作成できませんでした: $e', ko: 'PDF를 만들 수 없습니다: $e', de: 'Das PDF konnte nicht erstellt werden: $e', fr: 'Impossible de créer le PDF : $e', es: 'No se pudo crear el PDF: $e', pt: 'Não foi possível criar o PDF: $e', it: 'Impossibile creare il PDF: $e'), long: true);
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
        title: tr(zh: 'PDF 报告', en: 'PDF report', zht: 'PDF 報告', ja: 'PDF レポート', ko: 'PDF 보고서', de: 'PDF-Bericht', fr: 'Rapport PDF', es: 'Informe PDF', pt: 'Relatório PDF', it: 'Report PDF'),
        trailing: Builder(
          builder: (btn) => IconButton(
            tooltip: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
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
                  Expanded(child: Text(tr(zh: '巡检记录', en: 'Inspection record', zht: '巡檢紀錄', ja: '点検記録', ko: '점검 기록', de: 'Prüfprotokoll', fr: 'Relevé d’inspection', es: 'Registro de inspección', pt: 'Registro de inspeção', it: 'Verbale di ispezione'), style: display(22, FontWeight.w700, color: c.ink))),
                  Tag(tr(zh: '$pages 页', en: pages == 1 ? '1 page' : '$pages pages', zht: '$pages 頁', ja: '$pages ページ', ko: '$pages페이지', de: pages == 1 ? '1 Seite' : '$pages Seiten', fr: pages == 1 ? '1 page' : '$pages pages', es: pages == 1 ? '1 página' : '$pages páginas', pt: pages == 1 ? '1 página' : '$pages páginas', it: pages == 1 ? '1 pagina' : '$pages pagine')),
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
                    Text('${tr(zh: '巡检记录', en: 'Inspection record', zht: '巡檢紀錄', ja: '点検記録', ko: '점검 기록', de: 'Prüfprotokoll', fr: 'Relevé d’inspection', es: 'Registro de inspección', pt: 'Registro de inspeção', it: 'Verbale di ispezione')} · ${formatDateHeader(first.stampWallClock)}', style: s(9, color: muted)),
                    const SizedBox(height: 10),
                    if (file.existsSync())
                      Image(image: thumbProviderFor(file), fit: BoxFit.contain, excludeFromSemantics: true)
                    else
                      AspectRatio(aspectRatio: 4 / 3, child: Container(color: line)),
                    const SizedBox(height: 10),
                    row(pdfLabelPhoto(), photoLabel(store, first).replaceAll(RegExp(r'[^0-9]'), '')),
                    row(pdfLabelCaptured(), first.stampTime),
                    row(pdfLabelLocation(),
                        formatLatLon(first.latitude, first.longitude, store.coordFormat, noFix: tr(zh: '没有 GPS 定位', en: 'No GPS fix', zht: '沒有 GPS 定位', ja: 'GPS 未測位', ko: 'GPS 위치 없음', de: 'Kein GPS-Fix', fr: 'Pas de position GPS', es: 'Sin señal GPS', pt: 'Sem posição GPS', it: 'Nessuna posizione GPS'))),
                    row(pdfLabelAltAcc(), '${formatAltitudeFine(first.altitude, store.altUnit)} / ${formatAccuracy(first.accuracy) ?? '—'}'),
                    row(pdfLabelBearing(), formatHeading(first.heading)),
                    if (first.note.isNotEmpty) ...[
                      Container(height: 1, color: line, margin: const EdgeInsets.symmetric(vertical: 8)),
                      Text('${pdfLabelNote()}: ${first.note}', style: s(9)),
                    ],
                  ]),
                ),
                const SizedBox(height: 14),
                Text(tr(zh: '每页一张照片和它的记录，照片按项目归在一起。', en: 'One photo and its record per page. Photos remain grouped under the project.', zht: '每頁一張照片及其紀錄，照片仍歸在專案底下。', ja: '1 ページに写真 1 枚とその記録。写真はプロジェクトごとにまとまったままです。', ko: '한 페이지에 사진 한 장과 기록이 들어갑니다. 사진은 프로젝트별로 묶여 있습니다.', de: 'Ein Foto mit Daten pro Seite. Die Fotos bleiben dem Projekt zugeordnet.', fr: 'Une photo et son relevé par page. Les photos restent rangées dans le projet.', es: 'Una foto y su registro por página. Las fotos siguen agrupadas en el proyecto.', pt: 'Uma foto e seu registro por página. As fotos continuam agrupadas no projeto.', it: 'Una foto e i suoi dati per pagina. Le foto restano raggruppate nel progetto.'),
                    style: sys(13, FontWeight.w400, color: c.muted)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Builder(
              builder: (btn) => DsButton(
                label: _busy ? tr(zh: '正在生成…', en: 'Making the PDF…', zht: '正在產生…', ja: 'PDF を作成中…', ko: 'PDF 만드는 중…', de: 'PDF wird erstellt …', fr: 'Création du PDF…', es: 'Creando el PDF…', pt: 'Criando o PDF…', it: 'Creazione del PDF…') : tr(zh: '分享 PDF 报告', en: 'Share PDF report', zht: '分享 PDF 報告', ja: 'PDF レポートを共有', ko: 'PDF 보고서 공유', de: 'PDF-Bericht teilen', fr: 'Partager le rapport PDF', es: 'Compartir informe PDF', pt: 'Compartilhar relatório PDF', it: 'Condividi report PDF'),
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
