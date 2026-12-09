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
    final am = (label: tr(zh: '清晨黄金时段', en: 'Morning golden hour', zht: '清晨黃金時刻', ja: '朝のゴールデンアワー', ko: '아침 골든아워', de: 'Goldene Stunde am Morgen', fr: 'Heure dorée du matin', es: 'Hora dorada de la mañana', pt: 'Hora dourada da manhã', it: 'Ora d’oro del mattino'), start: day.goldenStartAm, end: day.goldenEndAm);
    final pm = (label: tr(zh: '傍晚黄金时段', en: 'Evening golden hour', zht: '傍晚黃金時刻', ja: '夕方のゴールデンアワー', ko: '저녁 골든아워', de: 'Goldene Stunde am Abend', fr: 'Heure dorée du soir', es: 'Hora dorada de la tarde', pt: 'Hora dourada da tarde', it: 'Ora d’oro della sera'), start: day.goldenStartPm, end: day.goldenEndPm);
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
      'New Moon' => tr(zh: '新月', en: 'New Moon', zht: '新月', ja: '新月', ko: '삭', de: 'Neumond', fr: 'Nouvelle lune', es: 'Luna nueva', pt: 'Lua nova', it: 'Luna nuova'),
      'Waxing Crescent' => tr(zh: '娥眉月', en: 'Waxing Crescent', zht: '眉月', ja: '三日月', ko: '초승달', de: 'Zunehmende Sichel', fr: 'Premier croissant', es: 'Luna creciente', pt: 'Lua crescente', it: 'Luna crescente'),
      'First Quarter' => tr(zh: '上弦月', en: 'First Quarter', zht: '上弦月', ja: '上弦の月', ko: '상현달', de: 'Erstes Viertel', fr: 'Premier quartier', es: 'Cuarto creciente', pt: 'Quarto crescente', it: 'Primo quarto'),
      'Waxing Gibbous' => tr(zh: '盈凸月', en: 'Waxing Gibbous', zht: '盈凸月', ja: '十三夜', ko: '차오르는 달', de: 'Zunehmender Mond', fr: 'Gibbeuse croissante', es: 'Gibosa creciente', pt: 'Gibosa crescente', it: 'Gibbosa crescente'),
      'Full Moon' => tr(zh: '满月', en: 'Full Moon', zht: '滿月', ja: '満月', ko: '보름달', de: 'Vollmond', fr: 'Pleine lune', es: 'Luna llena', pt: 'Lua cheia', it: 'Luna piena'),
      'Waning Gibbous' => tr(zh: '亏凸月', en: 'Waning Gibbous', zht: '虧凸月', ja: '寝待月', ko: '기우는 달', de: 'Abnehmender Mond', fr: 'Gibbeuse décroissante', es: 'Gibosa menguante', pt: 'Gibosa minguante', it: 'Gibbosa calante'),
      'Last Quarter' => tr(zh: '下弦月', en: 'Last Quarter', zht: '下弦月', ja: '下弦の月', ko: '하현달', de: 'Letztes Viertel', fr: 'Dernier quartier', es: 'Cuarto menguante', pt: 'Quarto minguante', it: 'Ultimo quarto'),
      'Waning Crescent' => tr(zh: '残月', en: 'Waning Crescent', zht: '殘月', ja: '有明月', ko: '그믐달', de: 'Abnehmende Sichel', fr: 'Dernier croissant', es: 'Luna menguante', pt: 'Lua minguante', it: 'Luna calante'),
      _ => name,
    };

String litLabel(MoonPhase p) {
  final pct = (p.illumination * 100).round();
  final v = pct < 1 ? '<1%' : '$pct%';
  return tr(zh: '照亮 $v', en: '$v lit', zht: '照亮 $v', ja: '輝面 $v', ko: '밝기 $v', de: '$v beleuchtet', fr: '$v éclairée', es: '$v iluminada', pt: '$v iluminada', it: '$v illuminata');
}

String placeName(LocationStore store) =>
    store.activeName == LocationStore.currentLocationKey ? tr(zh: '当前位置', en: 'Current location', zht: '目前位置', ja: '現在地', ko: '현재 위치', de: 'Aktueller Standort', fr: 'Position actuelle', es: 'Ubicación actual', pt: 'Localização atual', it: 'Posizione attuale') : store.activeName;
