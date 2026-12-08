import 'package:flutter/material.dart';

import 'ds_tokens.dart';

/// The voice line: a flat rule that breaks into small spikes where the mic
/// heard something. [levels] are 0..1, oldest first (the controller keeps the
/// last 27). With no levels it is a quiet baseline.
class VoiceLine extends StatelessWidget {
  const VoiceLine({super.key, required this.levels, this.height = 56, this.color, this.demo = false});

  final List<double> levels;
  final double height;
  final Color? color;

  /// Draw a fixed illustrative pattern (paywall), not live levels.
  final bool demo;

  static const demoLevels = [
    0.0, 0.0, 0.0, 0.0, 0.6, 0.9, 0.5, 0.0, 0.0, 0.0, 1.0, 0.7, 0.0, 0.0,
    0.7, 0.5, 0.0, 0.0, 0.0, 0.8, 0.6, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0,
  ];

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _VoicePainter(demo ? demoLevels : levels, color ?? c.accent, c.line),
      ),
    );
  }
}

class _VoicePainter extends CustomPainter {
  _VoicePainter(this.levels, this.color, this.line);
  final List<double> levels;
  final Color color;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;
    canvas.drawLine(Offset(0, mid), Offset(size.width, mid), Paint()
      ..color = line
      ..strokeWidth = 1);
    final p = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(0, mid);
    if (levels.isEmpty) {
      path.lineTo(size.width, mid);
    } else {
      final step = size.width / levels.length;
      for (var i = 0; i < levels.length; i++) {
        final x0 = i * step;
        final v = levels[i].clamp(0.0, 1.0);
        if (v < .08) {
          path.lineTo(x0 + step, mid);
          continue;
        }
        // Three zig-zags per loud slot, tallest in the middle.
        final a = v * (size.height / 2 - 2);
        final seg = step / 4;
        path
          ..lineTo(x0 + seg * .5, mid)
          ..lineTo(x0 + seg * 1, mid - a * .7)
          ..lineTo(x0 + seg * 1.6, mid + a * .5)
          ..lineTo(x0 + seg * 2.1, mid - a)
          ..lineTo(x0 + seg * 2.7, mid + a * .9)
          ..lineTo(x0 + seg * 3.3, mid - a * .4)
          ..lineTo(x0 + seg * 3.7, mid)
          ..lineTo(x0 + step, mid);
      }
    }
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_VoicePainter old) => old.levels != levels || old.color != color;
}
