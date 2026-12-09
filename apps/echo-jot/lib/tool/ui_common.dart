import 'package:intl/intl.dart';

import '../core/l10n.dart';
import 'dictation_language.dart';
import 'note.dart';
import 'transcript_text.dart';

String _two(int n) => n.toString().padLeft(2, '0');

const _monthsShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsLong = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _zhDays = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];

/// "1:04" / "12:03" — tabular figures in the theme keep it from jittering.
String formatElapsed(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${_two(s)}';
}

/// The intl locale when the language has no hand-set date forms, else null.
String? get _intl => switch (AppLanguage.effectiveCode) {
      'en' || 'zh' || 'zht' => null,
      _ => intlLocale,
    };

/// "10:32" today, "Yesterday", else "3 Dec" / "12月3日".
String formatNoteStamp(DateTime when) {
  final now = DateTime.now();
  final sameDay = now.year == when.year && now.month == when.month && now.day == when.day;
  if (sameDay) return '${_two(when.hour)}:${_two(when.minute)}';
  final y = now.subtract(const Duration(days: 1));
  if (y.year == when.year && y.month == when.month && y.day == when.day) {
    return tr(zh: '昨天', en: 'Yesterday', zht: '昨天', ja: '昨日', ko: '어제', de: 'Gestern', fr: 'Hier', es: 'Ayer', pt: 'Ontem', it: 'Ieri');
  }
  final year = when.year != now.year;
  if (_intl != null) return DateFormat(year ? DateFormat.YEAR_ABBR_MONTH_DAY : DateFormat.ABBR_MONTH_DAY, _intl).format(when);
  return tr(
    zh: '${year ? '${when.year}年' : ''}${when.month}月${when.day}日',
    en: '${when.day} ${_monthsShort[when.month - 1]}${year ? ' ${when.year}' : ''}',
  );
}

/// "8 Dec 2026 · 10:32" / "2026年12月8日 10:32".
String formatFullStamp(DateTime when) {
  if (_intl != null) {
    return '${DateFormat.yMMMd(_intl).format(when)} · ${_two(when.hour)}:${_two(when.minute)}';
  }
  return tr(
    zh: '${when.year}年${when.month}月${when.day}日 ${_two(when.hour)}:${_two(when.minute)}',
    en: '${when.day} ${_monthsShort[when.month - 1]} ${when.year} · ${_two(when.hour)}:${_two(when.minute)}',
  );
}

/// "Tuesday, 8 December" / "12月8日 星期二".
String formatTodayLine(DateTime d) {
  if (_intl != null) return DateFormat.MMMMEEEEd(_intl).format(d);
  return tr(
    zh: '${d.month}月${d.day}日 ${_zhDays[d.weekday - 1]}',
    en: '${_days[d.weekday - 1]}, ${d.day} ${_monthsLong[d.month - 1]}',
  );
}

/// "42 字" / "42 words" — CJK counts characters, Latin counts words, and the
/// singular is used where the language has one.
String formatLength(int units, {required bool cjk}) {
  final one = units == 1;
  if (cjk) {
    return tr(
        zh: '$units 字', en: one ? '1 char' : '$units chars', zht: '$units 字', ja: '$units 文字', ko: '$units자',
        de: one ? '1 Zeichen' : '$units Zeichen', fr: one ? '1 caractère' : '$units caractères',
        es: one ? '1 carácter' : '$units caracteres', pt: one ? '1 caractere' : '$units caracteres',
        it: one ? '1 carattere' : '$units caratteri');
  }
  return tr(
      zh: '$units 词', en: one ? '1 word' : '$units words', zht: '$units 詞', ja: '$units 語', ko: '$units단어',
      de: one ? '1 Wort' : '$units Wörter', fr: one ? '1 mot' : '$units mots', es: one ? '1 palabra' : '$units palabras',
      pt: one ? '1 palavra' : '$units palavras', it: one ? '1 parola' : '$units parole');
}

String lengthOf(String text) {
  final cjk = isCjkText(text);
  return formatLength(countUnits(text, cjk: cjk), cjk: cjk);
}

/// Timeline meta: "2:14 · 246 words · 10:32".
String noteMeta(Note n) =>
    [formatElapsed(Duration(milliseconds: n.durationMs)), lengthOf(n.text), formatNoteStamp(n.createdAt)].join(' · ');

/// Detail meta: "2:14 · 246 words · English (US)".
String noteDetailMeta(Note n, String text) => [
      formatElapsed(Duration(milliseconds: n.durationMs)),
      lengthOf(text),
      if (n.language.isNotEmpty) DictationLanguage.label(n.language),
    ].join(' · ');

/// What the timeline shows under the title: the text after the first
/// sentence (the title already says that), or nothing when it is all title.
String noteExcerpt(Note n) {
  final t = n.text.trim();
  final m = RegExp(r'^[^。！？!?.…\n]*[。！？!?.…]+\s*').firstMatch(t);
  final rest = m == null ? '' : t.substring(m.end).trim();
  // A one-sentence note whose title was cut short: show it whole, or the
  // end of the sentence is never visible on the timeline.
  if (rest.isEmpty && n.title.endsWith('…')) return t;
  return rest;
}
