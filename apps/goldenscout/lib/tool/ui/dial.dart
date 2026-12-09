import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../core/l10n.dart';
import '../astro.dart';
import 'ds_tokens.dart';

/// Light-band colours, from the sun's altitude (design/ui/tokens.md).
const kNight = Color(0xFF555C60);
const kBlue = Color(0xFF647F92);
const kGolden = Color(0xFFF5A623);
const kDay = Color(0xFFD4D3C5);

Color bandColor(double altitude) => altitude >= SunAltitudes.goldenHigh
    ? kDay
    : altitude >= SunAltitudes.goldenLow
        ? kGolden
        : altitude >= SunAltitudes.civil
            ? kBlue
            : kNight;

String two(int n) => n.toString().padLeft(2, '0');

/// "16:10", or "00:03 +1" when the event falls on the next calendar day.
String clock(DayLight day, DateTime? t) {
  if (t == null) return '—';
  final hm = '${two(t.hour)}:${two(t.minute)}';
  final off = day.dayOffset(t);
  return off == 0 ? hm : '$hm ${off > 0 ? '+' : '−'}${off.abs()}';
}

String range(DayLight day, LightMoment a, LightMoment b) =>
    a.exists && b.exists ? '${clock(day, a.time)}–${clock(day, b.time)}' : '—';

/// "9 December" / "12月9日" / "9. Dezember".
String dayMonth(DateTime d) => fmtDate(d, DateFormat.MMMMd, en: 'd MMMM');

/// "December 2026".
String monthYear(DateTime d) => fmtDate(d, DateFormat.yMMMM, en: 'MMMM y');

/// "Dec 9".
String shortDay(DateTime d) => fmtDate(d, DateFormat.MMMd, en: 'MMM d');

/// "Wed, 9 Dec".
String weekdayDay(DateTime d) => fmtDate(d, DateFormat.MMMEd, en: 'EEE, d MMM');

/// "9 December 2026".
String fullDate(DateTime d) => fmtDate(d, DateFormat.yMMMMd, en: 'd MMMM y');

/// "UTC−08:00", "(estimated)" when the zone comes from longitude.
String zoneLabel(DayLight day) {
  final z = day.zone;
  final sign = z.isNegative ? '−' : '+';
  final h = two(z.inHours.abs()), m = two(z.inMinutes.abs() % 60);
  return 'UTC$sign$h:$m${day.zoneEstimated ? tr(zh: '（按经度估算，无夏令时）', en: ' (estimated, no DST)', zht: '（依經度估算，不含夏令時間）', ja: '（経度から推定・夏時間なし）', ko: ' (경도로 추정, 서머타임 없음)', de: ' (geschätzt, ohne Sommerzeit)', fr: ' (estimé, sans heure d’été)', es: ' (estimada, sin horario de verano)', pt: ' (estimado, sem horário de verão)', it: ' (stimato, senza ora legale)') : ''}';
}

/// The real instant for a wall-clock time on [day]'s calendar date.
DateTime instantAt(DayLight day, int minuteOfDay) {
  final d = day.date;
  final shown = day.zoneEstimated
      ? DateTime.utc(d.year, d.month, d.day, minuteOfDay ~/ 60, minuteOfDay % 60)
      : DateTime(d.year, d.month, d.day, minuteOfDay ~/ 60, minuteOfDay % 60);
  return day.instantOf(shown);
}

/// The 24-hour light dial: 00 at the top, 06 right, 12 bottom, 18 left. The
/// ring is coloured by the sun's actual altitude through the day (night,
/// blue, golden, day); the marker is [at] (a minute of the day).
class LightDial extends StatelessWidget {
  const LightDial({
    super.key,
    required this.day,
    required this.atMinute,
    required this.sunAz,
    required this.sunAlt,
    this.size = 220,
  });

  final DayLight day;
  final int atMinute;
  final double sunAz;
  final double sunAlt;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bands = [
      for (var m = 0; m < 24 * 60; m += 5) bandColor(sunPosition(instantAt(day, m).toUtc(), day.lat, day.lon).altitude),
    ];
    final s = size / 220;
    final shownTime = '${two(atMinute ~/ 60)}:${two(atMinute % 60)}';
    return Semantics(
      label: tr(
        zh: '${dayMonth(day.date)} $shownTime，太阳方位 ${sunAz.round()}°，高度 ${sunAlt.round()}°',
        en: '${dayMonth(day.date)} $shownTime, sun at ${sunAz.round()}°, ${sunAlt.round()}° high', zht: '${dayMonth(day.date)} $shownTime，太陽方位 ${sunAz.round()}°，高度 ${sunAlt.round()}°', ja: '${dayMonth(day.date)} $shownTime、太陽の方位 ${sunAz.round()}°、高度 ${sunAlt.round()}°', ko: '${dayMonth(day.date)} $shownTime, 해 방위 ${sunAz.round()}°, 고도 ${sunAlt.round()}°', de: '${dayMonth(day.date)} $shownTime, Sonne bei ${sunAz.round()}°, ${sunAlt.round()}° hoch', fr: '${dayMonth(day.date)} $shownTime, soleil à ${sunAz.round()}°, ${sunAlt.round()}° de hauteur', es: '${dayMonth(day.date)} $shownTime, sol a ${sunAz.round()}°, ${sunAlt.round()}° de altura', pt: '${dayMonth(day.date)} $shownTime, sol a ${sunAz.round()}°, ${sunAlt.round()}° de altura', it: '${dayMonth(day.date)} $shownTime, sole a ${sunAz.round()}°, alto ${sunAlt.round()}°',
      ),
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _DialPainter(
            bands: bands,
            atMinute: atMinute,
            ink: c.ink,
            muted: c.muted,
            marker: c.paper,
            tick: c.muted.withValues(alpha: .6),
            riseAz: day.sunrise.azimuth,
            setAz: day.sunset.azimuth,
            riseMinute: _minute(day, day.sunrise.time),
            setMinute: _minute(day, day.sunset.time),
            scale: s,
            dark: dark,
          ),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(dayMonth(day.date), style: sys(11 * s, FontWeight.w400, color: c.muted)),
              Text(shownTime, style: display(32 * s, FontWeight.w600, color: c.ink, tabular: true)),
              Text(
                tr(zh: '太阳 ${sunAz.round()}° · 高 ${sunAlt.round()}°', en: 'Sun ${sunAz.round()}° · ${sunAlt.round()}° high', zht: '太陽 ${sunAz.round()}° · 高 ${sunAlt.round()}°', ja: '太陽 ${sunAz.round()}° · 高度 ${sunAlt.round()}°', ko: '해 ${sunAz.round()}° · 고도 ${sunAlt.round()}°', de: 'Sonne ${sunAz.round()}° · ${sunAlt.round()}° hoch', fr: 'Soleil ${sunAz.round()}° · ${sunAlt.round()}° haut', es: 'Sol ${sunAz.round()}° · ${sunAlt.round()}° alto', pt: 'Sol ${sunAz.round()}° · ${sunAlt.round()}° alto', it: 'Sole ${sunAz.round()}° · ${sunAlt.round()}° alto'),
                style: sys(10 * s, FontWeight.w400, color: c.muted, tabular: true),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  static int? _minute(DayLight day, DateTime? t) {
    if (t == null || day.dayOffset(t) != 0) return null;
    return t.hour * 60 + t.minute;
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.bands,
    required this.atMinute,
    required this.ink,
    required this.muted,
    required this.marker,
    required this.tick,
    required this.riseAz,
    required this.setAz,
    required this.riseMinute,
    required this.setMinute,
    required this.scale,
    required this.dark,
  });

  final List<Color> bands;
  final int atMinute;
  final Color ink, muted, marker, tick;
  final double? riseAz, setAz;
  final int? riseMinute, setMinute;
  final double scale;
  final bool dark;

  double _angle(num minute) => minute / (24 * 60) * 2 * math.pi - math.pi / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero);
    final outer = size.width / 2;
    final ringR = outer - 18 * scale;
    final ringW = 13 * scale;

    // Hour ticks outside the ring; longer at 00/06/12/18.
    final tp = Paint()
      ..color = tick
      ..strokeWidth = 1 * scale;
    for (var h = 0; h < 24 * 4; h++) {
      final a = _angle(h * 15);
      final major = h % 24 == 0;
      final hour = h % 4 == 0;
      final r0 = ringR + ringW / 2 + 4 * scale;
      final r1 = r0 + (major ? 9 : hour ? 6 : 3) * scale;
      if (!hour && h % 2 != 0) continue;
      canvas.drawLine(ctr + Offset(math.cos(a), math.sin(a)) * r0, ctr + Offset(math.cos(a), math.sin(a)) * r1, tp);
    }

    // The coloured ring, one arc per 5-minute sample.
    final rect = Rect.fromCircle(center: ctr, radius: ringR);
    final step = 2 * math.pi / bands.length;
    for (var i = 0; i < bands.length; i++) {
      canvas.drawArc(
        rect,
        _angle(i * 5),
        step + 0.004,
        false,
        Paint()
          ..color = bands[i]
          ..style = PaintingStyle.stroke
          ..strokeWidth = ringW,
      );
    }

    void label(String s, double minute, double inset, {double size = 8, Color? color}) {
      final a = _angle(minute);
      final p = TextPainter(
        text: TextSpan(text: s, style: sys(size * scale, FontWeight.w500, color: color ?? muted, tabular: true)),
        textDirection: TextDirection.ltr,
      )..layout();
      final pos = ctr + Offset(math.cos(a), math.sin(a)) * (ringR - inset * scale);
      p.paint(canvas, pos - Offset(p.width / 2, p.height / 2));
    }

    label('00', 0, 20);
    label('06', 6 * 60, 20);
    label('12', 12 * 60, 20);
    label('18', 18 * 60, 20);
    if (riseMinute != null && riseAz != null) label('${riseAz!.round()}°', riseMinute! + 40, 22, color: ink);
    if (setMinute != null && setAz != null) label('${setAz!.round()}°', setMinute! - 40, 22, color: ink);

    // Marker at the shown time.
    final a = _angle(atMinute);
    final m = ctr + Offset(math.cos(a), math.sin(a)) * ringR;
    canvas.drawCircle(m, 6.5 * scale, Paint()..color = marker);
    canvas.drawCircle(
        m,
        6.5 * scale,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * scale);
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.atMinute != atMinute || old.bands != bands || old.ink != ink || old.scale != scale;
}
