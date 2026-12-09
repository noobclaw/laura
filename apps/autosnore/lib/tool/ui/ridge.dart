import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../models.dart';
import 'ds_tokens.dart';
import 'format.dart';

/// The night ridge: one spike per time bin, height = the loudest snore event
/// in that bin (dBFS mapped −60…−10 → floor…top). Bins with no event sit on
/// the floor — they are drawn as quiet, never invented. The loudest event is
/// pinned with a dashed drop line and a label.
class NightRidge extends StatelessWidget {
  const NightRidge({super.key, required this.session, this.height = 96, this.showAxis = true, this.showLoudest = true, this.labelSize = 11});
  final SleepSession session;
  final double height;
  final bool showAxis;
  /// The "Loudest HH:MM" pin (a time of night); hidden on privacy-first shares.
  final bool showLoudest;
  final double labelSize;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final mid = session.startMs + session.durationMs ~/ 2;
    return Semantics(
      label: tr(
        zh: '整夜鼾声分布,${session.snoreCount} 次事件',
        en: 'Snoring through the night, ${eventsWord(session.snoreCount)}',
        zht: '整夜鼾聲分布，${eventsWord(session.snoreCount)}',
        ja: 'ひと晩のいびきの分布、${eventsWord(session.snoreCount)}',
        ko: '밤사이 코골이 분포, ${eventsWord(session.snoreCount)}',
        de: 'Schnarchen über die Nacht, ${eventsWord(session.snoreCount)}',
        fr: 'Ronflements au fil de la nuit, ${eventsWord(session.snoreCount)}',
        es: 'Ronquidos a lo largo de la noche, ${eventsWord(session.snoreCount)}',
        pt: 'Roncos ao longo da noite, ${eventsWord(session.snoreCount)}',
        it: 'Russamento durante la notte, ${eventsWord(session.snoreCount)}',
      ),
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: height,
            child: CustomPaint(
              painter: _RidgePainter(session: session, ink: c.accent, fill: c.soft, line: c.line, label: c.muted, labelSize: labelSize, showLoudest: showLoudest),
            ),
          ),
          if (showAxis) ...[
            const SizedBox(height: 6),
            Row(children: [
              Text(clock(session.startMs), style: sys(labelSize, FontWeight.w400, color: c.muted, tabular: true)),
              const Spacer(),
              Text(clock(mid), style: sys(labelSize, FontWeight.w400, color: c.muted, tabular: true)),
              const Spacer(),
              Text(clock(session.endMs), style: sys(labelSize, FontWeight.w400, color: c.muted, tabular: true)),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _RidgePainter extends CustomPainter {
  _RidgePainter({required this.session, required this.ink, required this.fill, required this.line, required this.label, required this.labelSize, required this.showLoudest});
  final SleepSession session;
  final Color ink, fill, line, label;
  final double labelSize;
  final bool showLoudest;

  static double norm(double db) => ((db + 60) / 50).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final top = labelSize + 10; // room for the loudest label
    final base = size.height - 1;
    final h = base - top;
    final dur = math.max(1, session.durationMs);
    final bins = (size.width / 4.2).floor().clamp(20, 120);
    final v = List<double>.filled(bins, 0);
    for (final e in session.events) {
      final i = (((e.startMs - session.startMs) / dur) * bins).floor().clamp(0, bins - 1);
      v[i] = math.max(v[i], norm(e.peakDb));
    }
    const floor = 0.06;
    final w = size.width / bins;
    final path = Path()..moveTo(0, base);
    for (int i = 0; i < bins; i++) {
      final x0 = i * w;
      final y = base - h * math.max(floor, v[i]);
      path.lineTo(x0 + w * 0.5, y);
      path.lineTo(x0 + w, base - h * floor);
    }
    path.lineTo(size.width, base);
    final area = Path.from(path)..close();
    canvas.drawPath(area, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawLine(Offset(0, base), Offset(size.width, base), Paint()..color = line);

    final loud = session.loudest;
    if (loud == null || !showLoudest) return;
    final x = ((loud.startMs - session.startMs) / dur).clamp(0.0, 1.0) * size.width;
    final y = base - h * math.max(floor, norm(loud.peakDb));
    final dash = Paint()
      ..color = ink.withValues(alpha: .7)
      ..strokeWidth = 1;
    for (double yy = y; yy < base; yy += 5) {
      canvas.drawLine(Offset(x, yy), Offset(x, math.min(base, yy + 2.5)), dash);
    }
    canvas.drawCircle(Offset(x, y), 3.6, Paint()..color = ink);
    final tp = TextPainter(
      text: TextSpan(
        text: tr(zh: '最响 ${clock(loud.startMs)}', en: 'Loudest ${clock(loud.startMs)}', zht: '最響 ${clock(loud.startMs)}', ja: '最大 ${clock(loud.startMs)}', ko: '최대 ${clock(loud.startMs)}', de: 'Am lautesten ${clock(loud.startMs)}', fr: 'Pic ${clock(loud.startMs)}', es: 'Pico ${clock(loud.startMs)}', pt: 'Pico ${clock(loud.startMs)}', it: 'Picco ${clock(loud.startMs)}'),
        style: sys(labelSize - 1, FontWeight.w400, color: label),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final lx = (x - tp.width / 2).clamp(0.0, size.width - tp.width);
    tp.paint(canvas, Offset(lx, math.max(0, y - tp.height - 6)));
  }

  @override
  bool shouldRepaint(covariant _RidgePainter old) =>
      old.session != session || old.ink != ink || old.fill != fill;
}

/// Live level bars for the recording screen: the newest sample on the right,
/// each bar mirrored around the centre line.
class LiveBars extends StatelessWidget {
  const LiveBars({super.key, required this.samples, required this.color, this.height = 64});
  final List<double> samples;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _BarsPainter(List.of(samples), color)),
      );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.s, this.color);
  final List<double> s;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (s.isEmpty) return;
    final mid = size.height / 2;
    final step = size.width / s.length;
    final p = Paint()
      ..color = color
      ..strokeWidth = math.min(2.4, step * .45)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), Paint()..color = color.withValues(alpha: .5)..strokeWidth = 1);
    for (int i = 0; i < s.length; i++) {
      final x = step * (i + .5);
      final a = (0.08 + s[i].clamp(0.0, 1.0) * 0.92) * mid;
      canvas.drawLine(Offset(x, mid - a), Offset(x, mid + a), p);
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => true;
}
