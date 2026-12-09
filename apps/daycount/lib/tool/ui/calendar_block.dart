import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../models.dart';
import 'ds_tokens.dart';
import 'format.dart';

/// Hairline dashed rule — the perforation of the tear-off calendar page.
class DashedRule extends StatelessWidget {
  const DashedRule({super.key, this.color, this.vertical = false});
  final Color? color;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final col = color ?? DsColors.of(context).line;
    return CustomPaint(
      size: vertical ? const Size(1, double.infinity) : const Size(double.infinity, 1),
      painter: _DashPainter(col, vertical),
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color, this.vertical);
  final Color color;
  final bool vertical;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    final len = vertical ? size.height : size.width;
    for (double x = 0; x < len; x += 7) {
      final end = (x + 4).clamp(0, len).toDouble();
      if (vertical) {
        canvas.drawLine(Offset(.5, x), Offset(.5, end), p);
      } else {
        canvas.drawLine(Offset(x, .5), Offset(end, .5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// Paper surface with the tear-off page edge underneath (tokens.md: x0 y6
/// blur0 background, x0 y7 blur0 separator).
BoxDecoration paperSheet(DsColors c, {double radius = DsRadius.card}) => BoxDecoration(
      color: c.paper,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: c.line),
      boxShadow: [
        BoxShadow(color: c.line, offset: const Offset(0, 7)),
        BoxShadow(color: c.bg, offset: const Offset(0, 6)),
      ],
    );

/// The big day count. Young Serif's figures are proportional, so changing
/// counts use the system face with tabular figures; the day itself reads
/// "Today" in the display face instead of a zero.
class BigCount extends StatelessWidget {
  const BigCount({super.key, required this.status, this.size = 142, this.color});
  final EventStatus status;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final col = color ?? c.ink;
    if (status.isToday) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: size * .18),
        child: Text(tr(zh: '今天', en: 'Today', zht: '今天', ja: '今日', ko: '오늘', de: 'Heute', fr: 'Aujourd’hui', es: 'Hoy', pt: 'Hoje', it: 'Oggi'),
            style: display(size * .58, FontWeight.w400, color: c.accent, height: size * .7)),
      );
    }
    return Text(
      '${status.absDays}',
      maxLines: 1,
      style: sys(size, FontWeight.w400, height: size * 1.04, color: col, tabular: true)
          .copyWith(letterSpacing: -size * .03),
    );
  }
}

/// The pinned / nearest day as a page of a desk calendar: date and pin tag
/// above a perforation, the count, the count word and the title.
class CalendarBlock extends StatelessWidget {
  const CalendarBlock({super.key, required this.event, required this.today, this.onTap});

  final CountdownEvent event;
  final DateTime today;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final s = statusOf(event, today);
    return Semantics(
      button: onTap != null,
      label: countPhrase(event, s),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: paperSheet(c),
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 26),
          child: Column(
            children: [
              SizedBox(
                height: 32,
                child: Row(children: [
                  Expanded(
                    child: Text(blockDate(s.target, today),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sys(14, FontWeight.w400, color: c.muted)),
                  ),
                  if (event.pinned) ...[
                    Icon(Icons.push_pin_outlined, size: 16, color: c.accent),
                    const SizedBox(width: 8),
                    Text(tr(zh: '已置顶', en: 'Pinned', zht: '已置頂', ja: '固定中', ko: '고정됨', de: 'Angeheftet', fr: 'Épinglé', es: 'Fijado', pt: 'Fixado', it: 'Fissato'), style: sys(14, FontWeight.w500, color: c.accent)),
                  ],
                ]),
              ),
              const SizedBox(height: 10),
              DashedRule(color: c.line),
              const SizedBox(height: 18),
              FittedBox(fit: BoxFit.scaleDown, child: BigCount(status: s)),
              if (!s.isToday) ...[
                const SizedBox(height: 4),
                Text(countWord(s), style: sys(14, FontWeight.w400, color: c.muted)),
              ],
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '${event.emoji} ', style: emojiStyle(24)),
                  TextSpan(text: displayTitle(event)),
                ]),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: display(28, FontWeight.w400, height: 36, color: c.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
