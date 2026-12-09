import 'l10n.dart';

/// Dates and directions in the user's language. Lists follow the order of
/// [AppLanguage.choices]: en, zh, zht, ja, ko, de, fr, es, pt, it.

const _monthsShort = <List<String>>[
  ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
  [], [], [], [], // CJK use numbers
  ['Jan.', 'Feb.', 'März', 'Apr.', 'Mai', 'Juni', 'Juli', 'Aug.', 'Sept.', 'Okt.', 'Nov.', 'Dez.'],
  ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'],
  ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'],
  ['jan.', 'fev.', 'mar.', 'abr.', 'mai.', 'jun.', 'jul.', 'ago.', 'set.', 'out.', 'nov.', 'dez.'],
  ['gen', 'feb', 'mar', 'apr', 'mag', 'giu', 'lug', 'ago', 'set', 'ott', 'nov', 'dic'],
];

const _monthsLong = <List<String>>[
  ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'],
  [], [], [], [],
  ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'],
  ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'],
  ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'],
  ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'],
  ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'],
];

const _weekdays = <List<String>>[
  ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
  ['周一', '周二', '周三', '周四', '周五', '周六', '周日'],
  ['週一', '週二', '週三', '週四', '週五', '週六', '週日'],
  ['月', '火', '水', '木', '金', '土', '日'],
  ['월', '화', '수', '목', '금', '토', '일'],
  ['Mo.', 'Di.', 'Mi.', 'Do.', 'Fr.', 'Sa.', 'So.'],
  ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'],
  ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'],
  ['seg.', 'ter.', 'qua.', 'qui.', 'sex.', 'sáb.', 'dom.'],
  ['lun', 'mar', 'mer', 'gio', 'ven', 'sab', 'dom'],
];

/// "Dec 9", "12月9日", "9. Dez.", "9 déc." …
String dayMonthShort(DateTime d) {
  final m = d.month, day = d.day;
  return byLang<String Function()>([
    () => '${_monthsShort[0][m - 1]} $day',
    () => '$m月$day日',
    () => '$m月$day日',
    () => '$m月$day日',
    () => '$m월 $day일',
    () => '$day. ${_monthsShort[5][m - 1]}',
    () => '$day ${_monthsShort[6][m - 1]}',
    () => '$day ${_monthsShort[7][m - 1]}',
    () => '$day de ${_monthsShort[8][m - 1]}',
    () => '$day ${_monthsShort[9][m - 1]}',
  ])();
}

/// "9 December", "12月9日", "9. Dezember", "9 de diciembre" …
String dayMonthLong(DateTime d) {
  final m = d.month, day = d.day;
  return byLang<String Function()>([
    () => '$day ${_monthsLong[0][m - 1]}',
    () => '$m月$day日',
    () => '$m月$day日',
    () => '$m月$day日',
    () => '$m월 $day일',
    () => '$day. ${_monthsLong[5][m - 1]}',
    () => '$day ${_monthsLong[6][m - 1]}',
    () => '$day de ${_monthsLong[7][m - 1]}',
    () => '$day de ${_monthsLong[8][m - 1]}',
    () => '$day ${_monthsLong[9][m - 1]}',
  ])();
}

/// "Wed, 9 Dec", "12月9日 周三", "12月9日(水)", "Mi., 9. Dez." …
String weekdayDayMonth(DateTime d) {
  final wd = byLang(_weekdays)[d.weekday - 1];
  final m = d.month, day = d.day;
  return byLang<String Function()>([
    () => '$wd, $day ${_monthsShort[0][m - 1]}',
    () => '$m月$day日 $wd',
    () => '$m月$day日 $wd',
    () => '$m月$day日($wd)',
    () => '$m월 $day일 ($wd)',
    () => '$wd, $day. ${_monthsShort[5][m - 1]}',
    () => '$wd $day ${_monthsShort[6][m - 1]}',
    () => '$wd, $day ${_monthsShort[7][m - 1]}',
    () => '$wd, $day de ${_monthsShort[8][m - 1]}',
    () => '$wd $day ${_monthsShort[9][m - 1]}',
  ])();
}

/// Sixteen-point compass abbreviations, clockwise from north.
const _compass16 = <List<String>>[
  ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW'],
  ['北', '北东北', '东北', '东东北', '东', '东东南', '东南', '南东南', '南', '南西南', '西南', '西西南', '西', '西西北', '西北', '北西北'],
  ['北', '北東北', '東北', '東東北', '東', '東東南', '東南', '南東南', '南', '南西南', '西南', '西西南', '西', '西西北', '西北', '北西北'],
  ['北', '北北東', '北東', '東北東', '東', '東南東', '南東', '南南東', '南', '南南西', '南西', '西南西', '西', '西北西', '北西', '北北西'],
  ['북', '북북동', '북동', '동북동', '동', '동남동', '남동', '남남동', '남', '남남서', '남서', '서남서', '서', '서북서', '북서', '북북서'],
  ['N', 'NNO', 'NO', 'ONO', 'O', 'OSO', 'SO', 'SSO', 'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW'],
  ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSO', 'SO', 'OSO', 'O', 'ONO', 'NO', 'NNO'],
  ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSO', 'SO', 'OSO', 'O', 'ONO', 'NO', 'NNO'],
  ['N', 'NNE', 'NE', 'ENE', 'L', 'ESE', 'SE', 'SSE', 'S', 'SSO', 'SO', 'OSO', 'O', 'ONO', 'NO', 'NNO'],
  ['N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', 'S', 'SSO', 'SO', 'OSO', 'O', 'ONO', 'NO', 'NNO'],
];

String compass16(double azimuthDeg) {
  var a = azimuthDeg % 360.0;
  if (a < 0) a += 360.0;
  return byLang(_compass16)[((a + 11.25) ~/ 22.5) % 16];
}

/// Eight directions as words, for "Look west." style sentences.
const _compass8Words = <List<String>>[
  ['north', 'northeast', 'east', 'southeast', 'south', 'southwest', 'west', 'northwest'],
  ['北方', '东北方', '东方', '东南方', '南方', '西南方', '西方', '西北方'],
  ['北方', '東北方', '東方', '東南方', '南方', '西南方', '西方', '西北方'],
  ['北', '北東', '東', '南東', '南', '南西', '西', '北西'],
  ['북쪽', '북동쪽', '동쪽', '남동쪽', '남쪽', '남서쪽', '서쪽', '북서쪽'],
  ['Norden', 'Nordosten', 'Osten', 'Südosten', 'Süden', 'Südwesten', 'Westen', 'Nordwesten'],
  ['le nord', 'le nord-est', 'l’est', 'le sud-est', 'le sud', 'le sud-ouest', 'l’ouest', 'le nord-ouest'],
  ['norte', 'noreste', 'este', 'sureste', 'sur', 'suroeste', 'oeste', 'noroeste'],
  ['norte', 'nordeste', 'leste', 'sudeste', 'sul', 'sudoeste', 'oeste', 'noroeste'],
  ['nord', 'nord-est', 'est', 'sud-est', 'sud', 'sud-ovest', 'ovest', 'nord-ovest'],
];

String compass8Word(double azimuthDeg) {
  final i = (((azimuthDeg % 360) + 22.5) ~/ 45) % 8;
  return byLang(_compass8Words)[i];
}
