import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import 'rc_tokens.dart';

/// A 1080 × 1350 session image: reviewed count and time only — no card text
/// or deck names unless the user asked for them ([detail]).
Future<File> renderSessionImage({
  required int reviewed,
  required Duration spent,
  required DateTime when,
  String? detail,
}) async {
  const w = 1080.0, h = 1350.0;
  final c = RcColors.light;
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
  canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = c.bg);

  void text(String s, TextStyle st, double x, double y, {double maxW = w - 160, TextAlign align = TextAlign.left}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: st),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: 3,
    )..layout(maxWidth: maxW);
    tp.paint(canvas, Offset(align == TextAlign.center ? (w - tp.width) / 2 : x, y));
  }

  text(tr(zh: '记得 Remcard', en: 'Remcard', zht: 'Remcard', ja: 'Remcard', ko: 'Remcard', de: 'Remcard', fr: 'Remcard', es: 'Remcard', pt: 'Remcard', it: 'Remcard'), nunito(44, FontWeight.w700, color: c.accent), 80, 80);

  // Stack of cards, front card carries the count.
  final cardRect = RRect.fromRectAndRadius(const Rect.fromLTWH(170, 330, 740, 500), const Radius.circular(70));
  for (var i = 5; i >= 1; i--) {
    canvas.drawRRect(cardRect.shift(Offset(i * 2.0, i * 14.0)),
        Paint()..color = c.paper);
    canvas.drawRRect(cardRect.shift(Offset(i * 2.0, i * 14.0)),
        Paint()
          ..color = c.line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }
  canvas.drawRRect(cardRect, Paint()..color = c.paper);
  canvas.drawRRect(cardRect, Paint()
    ..color = c.line
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3);
  text('$reviewed', nunito(230, FontWeight.w700, color: c.ink, tabular: true), 250, 380);
  text(reviewed == 1 ? tr(zh: '张卡片已复习', en: 'card reviewed', zht: '張卡片已複習', ja: '枚を復習', ko: '장 복습', de: 'Karte gelernt', fr: 'carte révisée', es: 'tarjeta repasada', pt: 'cartão revisado', it: 'carta ripassata') : tr(zh: '张卡片已复习', en: 'cards reviewed', zht: '張卡片已複習', ja: '枚を復習', ko: '장 복습', de: 'Karten gelernt', fr: 'cartes révisées', es: 'tarjetas repasadas', pt: 'cartões revisados', it: 'carte ripassate'),
      sys(44, FontWeight.w400, color: c.muted), 262, 690);

  final mins = spent.inMinutes, secs = spent.inSeconds % 60;
  text(tr(zh: '用时 $mins 分 $secs 秒', en: '$mins min $secs sec', zht: '用時 $mins 分 $secs 秒', ja: '$mins分$secs秒', ko: '$mins분 $secs초', de: '$mins Min. $secs Sek.', fr: '$mins min $secs s', es: '$mins min $secs s', pt: '$mins min $secs s', it: '$mins min $secs s'), nunito(56, FontWeight.w700, color: c.ink, tabular: true), 80, 1000,
      align: TextAlign.center, maxW: w);
  if (detail != null) {
    text(detail, sys(36, FontWeight.w400, color: c.muted), 80, 1090, align: TextAlign.center, maxW: w);
  }
  text('${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')} · '
      '${tr(zh: 'FSRS 间隔重复 · 离线', en: 'FSRS spaced repetition · offline', zht: 'FSRS 間隔重複 · 離線', ja: 'FSRS 間隔反復 · オフライン', ko: 'FSRS 간격 반복 · 오프라인', de: 'FSRS-Wiederholung · offline', fr: 'Répétition espacée FSRS · hors ligne', es: 'Repetición espaciada FSRS · sin conexión', pt: 'Repetição espaçada FSRS · offline', it: 'Ripetizione dilazionata FSRS · offline')}',
      sys(30, FontWeight.w400, color: c.muted), 80, 1230, align: TextAlign.center, maxW: w);

  final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/remcard-session-${when.millisecondsSinceEpoch}.png');
  await f.writeAsBytes(png!.buffer.asUint8List());
  return f;
}

Future<void> shareFile(BuildContext context, File file, {String? text}) async {
  final box = context.findRenderObject() as RenderBox?;
  await Share.shareXFiles(
    [XFile(file.path, mimeType: 'image/png')],
    text: text,
    sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
  );
}
