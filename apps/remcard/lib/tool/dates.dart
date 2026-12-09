import '../core/l10n.dart';

// Calendar wording for the ten app languages, written out by hand (no intl
// dependency). Weekday lists start on Monday (DateTime.weekday 1).

const _days = <String, List<String>>{
  'en': ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
  'zh': ['一', '二', '三', '四', '五', '六', '日'],
  'zht': ['一', '二', '三', '四', '五', '六', '日'],
  'ja': ['月', '火', '水', '木', '金', '土', '日'],
  'ko': ['월요일', '화요일', '수요일', '목요일', '금요일', '토요일', '일요일'],
  'de': ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'],
  'fr': ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'],
  'es': ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'],
  'pt': ['Segunda-feira', 'Terça-feira', 'Quarta-feira', 'Quinta-feira', 'Sexta-feira', 'Sábado', 'Domingo'],
  'it': ['Lunedì', 'Martedì', 'Mercoledì', 'Giovedì', 'Venerdì', 'Sabato', 'Domenica'],
};

const _months = <String, List<String>>{
  'en': ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
    'November', 'December'],
  'de': ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober',
    'November', 'Dezember'],
  'fr': ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre',
    'novembre', 'décembre'],
  'es': ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre',
    'noviembre', 'diciembre'],
  'pt': ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro',
    'novembro', 'dezembro'],
  'it': ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre',
    'novembre', 'dicembre'],
};

const _shortMonths = <String, List<String>>{
  'en': ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
  'de': ['Jan.', 'Feb.', 'März', 'Apr.', 'Mai', 'Juni', 'Juli', 'Aug.', 'Sept.', 'Okt.', 'Nov.', 'Dez.'],
  'fr': ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'],
  'es': ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'],
  'pt': ['jan.', 'fev.', 'mar.', 'abr.', 'mai.', 'jun.', 'jul.', 'ago.', 'set.', 'out.', 'nov.', 'dez.'],
  'it': ['gen', 'feb', 'mar', 'apr', 'mag', 'giu', 'lug', 'ago', 'set', 'ott', 'nov', 'dic'],
};

/// Today's header line: "Tuesday, 8 December" / "12月8日，星期二" /
/// "12月8日(火)" / "Dienstag, 8. Dezember" …
String longDateLine(DateTime d) {
  final code = AppLanguage.effectiveCode;
  final day = (_days[code] ?? _days['en']!)[d.weekday - 1];
  final m = d.month;
  return switch (code) {
    'zh' => '$m月${d.day}日，星期$day',
    'zht' => '$m月${d.day}日 星期$day',
    'ja' => '$m月${d.day}日($day)',
    'ko' => '$m월 ${d.day}일 $day',
    'de' => '$day, ${d.day}. ${_months['de']![m - 1]}',
    'fr' => '$day ${d.day} ${_months['fr']![m - 1]}',
    'es' => '$day, ${d.day} de ${_months['es']![m - 1]}',
    'pt' => '$day, ${d.day} de ${_months['pt']![m - 1]}',
    'it' => '$day ${d.day} ${_months['it']![m - 1]}',
    _ => '$day, ${d.day} ${_months['en']![m - 1]}',
  };
}

/// A day and month without the year: "8 Dec" / "12月8日" / "8. Dez." …
String shortDate(DateTime d) {
  final code = AppLanguage.effectiveCode;
  final m = d.month;
  return switch (code) {
    'zh' || 'zht' || 'ja' => '$m月${d.day}日',
    'ko' => '$m월 ${d.day}일',
    'de' => '${d.day}. ${_shortMonths['de']![m - 1]}',
    'fr' || 'es' || 'it' => '${d.day} ${_shortMonths[code]![m - 1]}',
    'pt' => '${d.day} de ${_shortMonths['pt']![m - 1]}',
    _ => '${d.day} ${_shortMonths['en']![m - 1]}',
  };
}
