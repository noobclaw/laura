import '../../core/l10n.dart';
import '../astro.dart';
import '../location_store.dart';

/// Everything the screens show for one place, one date and one moment.
class Almanac {
  Almanac._(this.day, this.minute, this.sun, this.moon, this.phase, this.moonTimes, this.isToday, this.now);

  final DayLight day;

  /// The shown wall-clock minute of the day (now on today, the same time of
  /// day on another date).
  final int minute;
  final SkyPosition sun;
  final SkyPosition moon;
  final MoonPhase phase;
  final MoonTimes moonTimes;
  final bool isToday;
  final DateTime now;

  /// [date] is a calendar day; null = today.
  static Almanac? of(LocationStore store, {DateTime? date}) {
    if (!store.hasActive) return null;
    final lat = store.activeLat!, lon = store.activeLon!;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = date ?? today;
    final isHere = store.activeName == LocationStore.currentLocationKey;
    final day = computeDayLight(d, lat, lon, deviceZone: isHere);
    // The place's own wall clock for "now".
    final shownNow = day.zoneEstimated ? now.toUtc().add(day.zone) : now;
    final minute = shownNow.hour * 60 + shownNow.minute;
    final instant = day.zoneEstimated
        ? day.instantOf(DateTime.utc(d.year, d.month, d.day, minute ~/ 60, minute % 60))
        : DateTime(d.year, d.month, d.day, minute ~/ 60, minute % 60);
    final utc = instant.toUtc();
    return Almanac._(
      day,
      minute,
      sunPosition(utc, lat, lon),
      moonPosition(utc, lat, lon),
      moonPhase(utc),
      computeMoonTimes(d, lat, lon, deviceZone: isHere),
      d == today,
      now,
    );
  }

  /// The next golden window still ahead (today), else the evening one.
  ({String label, LightMoment start, LightMoment end})? get nextGolden {
    final amOk = day.goldenStartAm.exists && day.goldenEndAm.exists;
    final pmOk = day.goldenStartPm.exists && day.goldenEndPm.exists;
    final am = (label: tr(zh: '清晨黄金时段', en: 'Morning golden hour'), start: day.goldenStartAm, end: day.goldenEndAm);
    final pm = (label: tr(zh: '傍晚黄金时段', en: 'Evening golden hour'), start: day.goldenStartPm, end: day.goldenEndPm);
    if (isToday) {
      if (amOk && day.instantOf(day.goldenEndAm.time!).isAfter(now)) return am;
      if (pmOk && day.instantOf(day.goldenEndPm.time!).isAfter(now)) return pm;
      return null;
    }
    return pmOk ? pm : (amOk ? am : null);
  }
}

/// Moon phase names are stable English keys in astro.dart.
String phaseLabel(String name) => switch (name) {
      'New Moon' => tr(zh: '新月', en: name),
      'Waxing Crescent' => tr(zh: '娥眉月', en: name),
      'First Quarter' => tr(zh: '上弦月', en: name),
      'Waxing Gibbous' => tr(zh: '盈凸月', en: name),
      'Full Moon' => tr(zh: '满月', en: name),
      'Waning Gibbous' => tr(zh: '亏凸月', en: name),
      'Last Quarter' => tr(zh: '下弦月', en: name),
      'Waning Crescent' => tr(zh: '残月', en: name),
      _ => name,
    };

String litLabel(MoonPhase p) {
  final pct = (p.illumination * 100).round();
  final v = pct < 1 ? '<1%' : '$pct%';
  return tr(zh: '照亮 $v', en: '$v lit');
}

String placeName(LocationStore store) =>
    store.activeName == LocationStore.currentLocationKey ? tr(zh: '当前位置', en: 'Current location') : store.activeName;
