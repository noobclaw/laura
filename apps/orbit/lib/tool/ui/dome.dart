import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../models.dart';
import 'ds_tokens.dart';

/// The sky dome: horizon, 30° and 60° rings, N/E/S/W, and the pass track
/// from the same samples everywhere (home and detail). Solid = sunlit and
/// above the horizon (what you can see), dashed = in Earth's shadow.
class SkyDome extends StatelessWidget {
  const SkyDome({super.key, required this.pass, this.size = 220, this.nowIndex, this.labels = true});
  final SatPass pass;
  final double size;
  final int? nowIndex;
  final bool labels;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _DomePainter(pass, c, nowIndex, labels, size / 220)),
    );
  }
}

class _DomePainter extends CustomPainter {
  _DomePainter(this.pass, this.c, this.nowIndex, this.labels, this.s);
  final SatPass pass;
  final DsColors c;
  final int? nowIndex;
  final bool labels;
  final double s;

  Offset _p(Offset ctr, double r, double az, double el) {
    final rr = r * (90 - el.clamp(0, 90)) / 90;
    final a = az * math.pi / 180;
    return ctr + Offset(math.sin(a) * rr, -math.cos(a) * rr);
  }

  void _text(Canvas canvas, String t, Offset at, double size, Color color, {FontWeight w = FontWeight.w500}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: sys(size, w, color: color, tabular: true)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero);
    final r = size.width / 2 - 18 * s;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = c.line
      ..strokeWidth = 1;
    canvas.drawCircle(ctr, r, ring..strokeWidth = 1.4);
    ring.strokeWidth = 1;
    canvas.drawCircle(ctr, r * 2 / 3, ring);
    canvas.drawCircle(ctr, r / 3, ring);
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      canvas.drawLine(ctr + Offset(math.sin(a), -math.cos(a)) * r, ctr + Offset(math.sin(a), -math.cos(a)) * (r + 5 * s), ring);
    }
    if (labels) {
      final lc = c.muted;
      _text(canvas, 'N', ctr + Offset(0, -r - 11 * s), 10 * s, lc);
      _text(canvas, 'E', ctr + Offset(r + 11 * s, 0), 10 * s, lc);
      _text(canvas, 'S', ctr + Offset(0, r + 11 * s), 10 * s, lc);
      _text(canvas, 'W', ctr + Offset(-r - 11 * s, 0), 10 * s, lc);
      _text(canvas, '0°', ctr + Offset(0, -r + 7 * s), 7 * s, lc);
      _text(canvas, '30°', ctr + Offset(0, -r * 2 / 3 + 7 * s), 7 * s, lc);
      _text(canvas, '60°', ctr + Offset(0, -r / 3 + 7 * s), 7 * s, lc);
    }

    final pts = [for (final t in pass.track) if (t.elevationDeg >= 0) t];
    if (pts.length < 2) return;
    final solid = Paint()
      ..color = c.accent
      ..strokeWidth = 2.4 * s
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final dash = Paint()
      ..color = c.muted
      ..strokeWidth = 1.6 * s
      ..style = PaintingStyle.stroke;
    for (var i = 1; i < pts.length; i++) {
      final a = _p(ctr, r, pts[i - 1].azimuthDeg, pts[i - 1].elevationDeg);
      final b = _p(ctr, r, pts[i].azimuthDeg, pts[i].elevationDeg);
      final lit = pts[i - 1].sunlit && pts[i].sunlit;
      if (lit) {
        canvas.drawLine(a, b, solid);
      } else if (i % 2 == 0) {
        canvas.drawLine(a, b, dash);
      }
    }
    // Rise and set: open circles; peak: filled diamond.
    final open = Paint()
      ..color = c.paper
      ..style = PaintingStyle.fill;
    final edge = Paint()
      ..color = c.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * s;
    final rise = _p(ctr, r, pts.first.azimuthDeg, pts.first.elevationDeg);
    final set = _p(ctr, r, pts.last.azimuthDeg, pts.last.elevationDeg);
    for (final p in [rise, set]) {
      canvas.drawCircle(p, 3.6 * s, open);
      canvas.drawCircle(p, 3.6 * s, edge);
    }
    final peak = _p(ctr, r, pass.peakAzimuth, pass.peakElevation);
    canvas.save();
    canvas.translate(peak.dx, peak.dy);
    canvas.rotate(math.pi / 4);
    canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 6 * s, height: 6 * s), Paint()..color = c.accent);
    canvas.restore();
    if (labels) {
      _text(canvas, tr(zh: '升起', en: 'Rise', zht: '升起', ja: '出現', ko: '출현', de: 'Aufgang', fr: 'Lever', es: 'Salida', pt: 'Nascer', it: 'Sorge'), rise + Offset(-2 * s, -10 * s), 7 * s, c.muted);
      _text(canvas, tr(zh: '落下', en: 'Set', zht: '落下', ja: '消失', ko: '소멸', de: 'Untergang', fr: 'Coucher', es: 'Puesta', pt: 'Ocaso', it: 'Tramonta'), set + Offset(2 * s, 10 * s), 7 * s, c.muted);
      _text(canvas, tr(zh: '最高 ${pass.peakElevation.round()}°', en: '${pass.peakElevation.round()}° peak', zht: '最高 ${pass.peakElevation.round()}°', ja: '最高 ${pass.peakElevation.round()}°', ko: '최고 ${pass.peakElevation.round()}°', de: 'Max. ${pass.peakElevation.round()}°', fr: 'Max. ${pass.peakElevation.round()}°', es: 'Máx. ${pass.peakElevation.round()}°', pt: 'Máx. ${pass.peakElevation.round()}°', it: 'Max ${pass.peakElevation.round()}°'), peak + Offset(0, -11 * s), 7.5 * s, c.ink, w: FontWeight.w600);
    }
    final ni = nowIndex;
    if (ni != null && ni >= 0 && ni < pass.track.length && pass.track[ni].elevationDeg >= 0) {
      final n = _p(ctr, r, pass.track[ni].azimuthDeg, pass.track[ni].elevationDeg);
      canvas.drawCircle(n, 6 * s, Paint()..color = c.accent.withValues(alpha: .25));
      canvas.drawCircle(n, 3.5 * s, Paint()..color = c.accent);
    }
  }

  @override
  bool shouldRepaint(_DomePainter old) => old.pass != pass || old.nowIndex != nowIndex || old.c != c;
}

/// The small horizon arc beside a pass row.
class MiniArc extends StatelessWidget {
  const MiniArc({super.key, required this.pass});
  final SatPass pass;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return SizedBox(
      width: 40,
      height: 22,
      child: CustomPaint(painter: _ArcPainter(pass.peakElevation, pass.visible ? c.accent : c.muted, c.line)),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.peak, this.color, this.line);
  final double peak;
  final Color color, line;

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - 2;
    final h = (peak.clamp(0, 90) / 90) * (size.height - 4) + 2;
    final path = Path()
      ..moveTo(0, base)
      ..quadraticBezierTo(size.width / 2, base - h * 2, size.width, base);
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.peak != peak || old.color != color;
}
