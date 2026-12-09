import '../../core/l10n.dart';
import '../models.dart';

String _two(int n) => n.toString().padLeft(2, '0');

DateTime _d(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);

String get _lang => AppLanguage.effectiveCode;

/// Languages that write a decimal comma ("5,7").
bool get _commaDecimal => const {'de', 'fr', 'es', 'pt', 'it'}.contains(_lang);

/// Languages that write day/month with CJK counters ("12月8日", "12월 8일").
bool get _cjk => const {'zh', 'zht', 'ja', 'ko'}.contains(_lang);

const _months = <String, List<String>>{
  'en': ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'],
  'de': ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'],
  'fr': ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'],
  'es': ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'],
  'pt': ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'],
  'it': ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'],
};
const _monthsShort = <String, List<String>>{
  'en': ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
  'de': ['Jan.', 'Feb.', 'März', 'Apr.', 'Mai', 'Juni', 'Juli', 'Aug.', 'Sept.', 'Okt.', 'Nov.', 'Dez.'],
  'fr': ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'],
  'es': ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sept', 'oct', 'nov', 'dic'],
  'pt': ['jan.', 'fev.', 'mar.', 'abr.', 'mai.', 'jun.', 'jul.', 'ago.', 'set.', 'out.', 'nov.', 'dez.'],
  'it': ['gen', 'feb', 'mar', 'apr', 'mag', 'giu', 'lug', 'ago', 'set', 'ott', 'nov', 'dic'],
};
const _weekdays = <String, List<String>>{
  'en': ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
  'zh': ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'],
  'zht': ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'],
  'ja': ['月曜日', '火曜日', '水曜日', '木曜日', '金曜日', '土曜日', '日曜日'],
  'ko': ['월요일', '화요일', '수요일', '목요일', '금요일', '토요일', '일요일'],
  'de': ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'],
  'fr': ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'],
  'es': ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'],
  'pt': ['segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado', 'domingo'],
  'it': ['lunedì', 'martedì', 'mercoledì', 'giovedì', 'venerdì', 'sabato', 'domenica'],
};

String _month(int m) => (_months[_lang] ?? _months['en']!)[m - 1];
String _monthShort(int m) => (_monthsShort[_lang] ?? _monthsShort['en']!)[m - 1];
String _weekday(DateTime d) => (_weekdays[_lang] ?? _weekdays['en']!)[d.weekday - 1];

/// A decimal number with the language's separator: "5.7" / "5,7".
String dec(double v, [int digits = 1]) {
  final s = v.toStringAsFixed(digits);
  return _commaDecimal ? s.replaceAll('.', ',') : s;
}

/// A percentage: "12.3%" / "12,3 %" (de, fr, es put a no-break space before
/// the sign). [digits] null = a whole number.
String pct(num v, [int? digits]) {
  final n = digits == null ? '${v.round()}' : dec(v.toDouble(), digits);
  return const {'de', 'fr', 'es'}.contains(_lang) ? '$n %' : '$n%';
}

/// Day and month: "8 December" / "8. Dezember" / "8 de diciembre" /
/// "12月8日" / "12월 8일". [short] uses the abbreviated month.
String dayMonth(DateTime d, {bool short = false}) {
  if (_cjk) return _lang == 'ko' ? '${d.month}월 ${d.day}일' : '${d.month}月${d.day}日';
  final m = short ? _monthShort(d.month) : _month(d.month);
  return switch (_lang) {
    'de' => '${d.day}. $m',
    'es' || 'pt' => short ? '${d.day} $m' : '${d.day} de $m',
    _ => '${d.day} $m',
  };
}

/// Two days as a span: "7–8 December" / "30 Nov – 1 Dec" / "12月7–8日".
String daySpan(DateTime a, DateTime b) {
  if (a.month != b.month || a.year != b.year) {
    if (_cjk) return '${dayMonth(a)}–${dayMonth(b)}';
    return '${dayMonth(a, short: true)} – ${dayMonth(b, short: true)}';
  }
  if (_cjk) return _lang == 'ko' ? '${a.month}월 ${a.day}–${b.day}일' : '${a.month}月${a.day}–${b.day}日';
  final m = _month(a.month);
  return switch (_lang) {
    'de' => '${a.day}.–${b.day}. $m',
    'es' || 'pt' => '${a.day}–${b.day} de $m',
    _ => '${a.day}–${b.day} $m',
  };
}

/// "Tuesday, 8 December" / "12月8日 星期二".
String todayLine(DateTime d) => switch (_lang) {
      'zh' || 'zht' || 'ja' || 'ko' => '${dayMonth(d)} ${_weekday(d)}',
      'fr' || 'it' => '${_weekday(d)} ${dayMonth(d)}',
      _ => '${_weekday(d)}, ${dayMonth(d)}',
    };

/// "05:12".
String clock(int ms) {
  final d = _d(ms);
  return '${_two(d.hour)}:${_two(d.minute)}';
}

/// The night as the two dates it spans: "7–8 December" / "12月7–8日".
/// A night that starts after midnight belongs to the evening before.
String nightRange(SleepSession s) {
  var a = _d(s.startMs);
  if (a.hour < 12) a = a.subtract(const Duration(days: 1));
  return daySpan(a, a.add(const Duration(days: 1)));
}

/// "7 Dec 23:08 → 8 Dec 06:32".
String windowLine(SleepSession s) {
  final a = _d(s.startMs), b = _d(s.endMs);
  return '${dayMonth(a, short: true)} ${clock(s.startMs)} → ${dayMonth(b, short: true)} ${clock(s.endMs)}';
}

/// "December 2026" / "2026年12月" / "diciembre de 2026".
String monthLine(int ms) {
  final d = _d(ms);
  return switch (_lang) {
    'zh' || 'zht' || 'ja' => '${d.year}年${d.month}月',
    'ko' => '${d.year}년 ${d.month}월',
    'es' || 'pt' => '${_month(d.month)} de ${d.year}',
    _ => '${_month(d.month)} ${d.year}',
  };
}

/// "7h 24m", "43m", "43s".
String hm(int ms) {
  final sec = ms ~/ 1000;
  final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, s = sec % 60;
  if (h > 0) return tr(zh: '$h小时${_two(m)}分', en: '${h}h ${_two(m)}m', zht: '$h小時${_two(m)}分', ja: '$h時間${_two(m)}分', ko: '$h시간 ${_two(m)}분', de: '$h Std. ${_two(m)} Min.', fr: '$h h ${_two(m)} min', es: '$h h ${_two(m)} min', pt: '$h h ${_two(m)} min', it: '$h h ${_two(m)} min');
  if (m > 0) return tr(zh: '$m分钟', en: '${m}m', zht: '$m分鐘', ja: '$m分', ko: '$m분', de: '$m Min.', fr: '$m min', es: '$m min', pt: '$m min', it: '$m min');
  return tr(zh: '$s秒', en: '${s}s', zht: '$s秒', ja: '$s秒', ko: '$s초', de: '$s Sek.', fr: '$s s', es: '$s s', pt: '$s s', it: '$s s');
}

/// "1 event" / "19 events" (plural where the language has one).
String eventsWord(int n) => tr(zh: '$n 次', en: '$n ${n == 1 ? 'event' : 'events'}', zht: '$n 次', ja: '$n回', ko: '$n회', de: '$n ${n == 1 ? 'Ereignis' : 'Ereignisse'}', fr: '$n ${n < 2 ? 'épisode' : 'épisodes'}', es: '$n ${n == 1 ? 'episodio' : 'episodios'}', pt: '$n ${n == 1 ? 'episódio' : 'episódios'}', it: '$n ${n == 1 ? 'episodio' : 'episodi'}');

/// Event length: "1m 08s" / "43s" / "1.4s". Under ten seconds a tenth is
/// shown — a 1.4 s snore used to read "1s", the same as a 1.0 s one.
String eventLength(int ms) {
  if (ms < 9950) {
    final t = dec(ms / 1000);
    return tr(zh: '$t秒', en: '${t}s', zht: '$t秒', ja: '$t秒', ko: '$t초', de: '$t Sek.', fr: '$t s', es: '$t s', pt: '$t s', it: '$t s');
  }
  final sec = (ms / 1000).round();
  final m = sec ~/ 60, s = sec % 60;
  if (m > 0) return tr(zh: '$m分${_two(s)}秒', en: '${m}m ${_two(s)}s', zht: '$m分${_two(s)}秒', ja: '$m分${_two(s)}秒', ko: '$m분 ${_two(s)}초', de: '$m Min. ${_two(s)} Sek.', fr: '$m min ${_two(s)} s', es: '$m min ${_two(s)} s', pt: '$m min ${_two(s)} s', it: '$m min ${_two(s)} s');
  return tr(zh: '$s秒', en: '${s}s', zht: '$s秒', ja: '$s秒', ko: '$s초', de: '$s Sek.', fr: '$s s', es: '$s s', pt: '$s s', it: '$s s');
}

/// Running clock "02:14:32".
String elapsed(int ms) {
  final sec = ms ~/ 1000;
  return '${_two(sec ~/ 3600)}:${_two((sec % 3600) ~/ 60)}:${_two(sec % 60)}';
}

/// dBFS with a real minus sign: "−18.2 dBFS".
String dbfs(double v, {int digits = 1}) => '${v < 0 ? '−' : ''}${dec(v.abs(), digits)} dBFS';

String bandWord(SnoreBand b) => switch (b) {
      SnoreBand.quiet => tr(zh: '安静', en: 'Quiet', zht: '安靜', ja: '静か', ko: '조용함', de: 'Ruhig', fr: 'Calme', es: 'Tranquila', pt: 'Tranquila', it: 'Tranquilla'),
      SnoreBand.mild => tr(zh: '轻微', en: 'Mild', zht: '輕微', ja: '軽め', ko: '약함', de: 'Leicht', fr: 'Léger', es: 'Leve', pt: 'Leve', it: 'Lieve'),
      SnoreBand.moderate => tr(zh: '中等', en: 'Moderate', zht: '中等', ja: '中程度', ko: '보통', de: 'Mittel', fr: 'Modéré', es: 'Moderado', pt: 'Moderado', it: 'Moderato'),
      SnoreBand.loud => tr(zh: '响亮', en: 'Loud', zht: '響亮', ja: '大きい', ko: '큼', de: 'Laut', fr: 'Fort', es: 'Fuerte', pt: 'Forte', it: 'Forte'),
    };

/// "Snore index 5.7/h · score 18".
String nightSummary(SleepSession s) => tr(
      zh: '鼾声指数 ${dec(s.snoreIndexPerHour)}/时 · 评分 ${s.score}',
      en: 'Snore index ${dec(s.snoreIndexPerHour)}/h · score ${s.score}',
      zht: '鼾聲指數 ${dec(s.snoreIndexPerHour)}/時 · 評分 ${s.score}',
      ja: 'いびき指数 ${dec(s.snoreIndexPerHour)}/時 · スコア ${s.score}',
      ko: '코골이 지수 ${dec(s.snoreIndexPerHour)}/시간 · 점수 ${s.score}',
      de: 'Schnarchindex ${dec(s.snoreIndexPerHour)}/h · Wert ${s.score}',
      fr: 'Indice ${dec(s.snoreIndexPerHour)}/h · score ${s.score}',
      es: 'Índice ${dec(s.snoreIndexPerHour)}/h · puntuación ${s.score}',
      pt: 'Índice ${dec(s.snoreIndexPerHour)}/h · pontuação ${s.score}',
      it: 'Indice ${dec(s.snoreIndexPerHour)}/h · punteggio ${s.score}',
    );

/// Sensitivity word for a 0–1 slider value.
String sensitivityWord(double v) => v < 0.34
    ? tr(zh: '低', en: 'Low', zht: '低', ja: '低', ko: '낮음', de: 'Niedrig', fr: 'Basse', es: 'Baja', pt: 'Baixa', it: 'Bassa')
    : v < 0.67
        ? tr(zh: '中', en: 'Medium', zht: '中', ja: '中', ko: '보통', de: 'Mittel', fr: 'Moyenne', es: 'Media', pt: 'Média', it: 'Media')
        : tr(zh: '高', en: 'High', zht: '高', ja: '高', ko: '높음', de: 'Hoch', fr: 'Haute', es: 'Alta', pt: 'Alta', it: 'Alta');
