import 'package:intl/intl.dart';

import '../../core/l10n.dart';
import '../models.dart';

/// Date and count wording for the paper-calendar redesign. English and
/// Chinese keep their hand-set forms; the other languages use the locale's
/// own date patterns (intl, initialised in main.dart).

const _monthsLong = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _daysLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _daysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _zhDays = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];

/// The intl locale when the language has no hand-set date forms, else null.
String? get _intl => switch (AppLanguage.effectiveCode) {
      'en' || 'zh' || 'zht' => null,
      _ => intlLocale,
    };

String _fmt(String skeleton, DateTime d) => DateFormat(skeleton, _intl).format(d);

/// "9 December 2026" / "2026年12月9日" / "9. Dezember 2026" — the date field.
String longDate(DateTime d) => _intl != null
    ? DateFormat.yMMMMd(_intl).format(d)
    : tr(zh: '${d.year}年${d.month}月${d.day}日', en: '${d.day} ${_monthsLong[d.month - 1]} ${d.year}');

/// "December 2026" — the inline calendar's title.
String monthTitle(DateTime d) => _intl != null
    ? DateFormat.yMMMM(_intl).format(d)
    : tr(zh: '${d.year}年${d.month}月', en: '${_monthsLong[d.month - 1]} ${d.year}');

/// "Today · 8 December 2026" / "今天 · 2026年12月8日"
String todayLine(DateTime d) {
  final today = tr(
      zh: '今天', en: 'Today', zht: '今天', ja: '今日', ko: '오늘', de: 'Heute', fr: 'Aujourd’hui', es: 'Hoy', pt: 'Hoje', it: 'Oggi');
  return '$today · ${longDate(d)}';
}

/// Calendar block header: "Thu, 31 December" / "12月31日，星期四".
/// The year is added when it is not the current one.
String blockDate(DateTime d, DateTime today) {
  final y = d.year != today.year;
  if (_intl != null) return _fmt(y ? DateFormat.YEAR_MONTH_WEEKDAY_DAY : DateFormat.MONTH_WEEKDAY_DAY, d);
  return tr(
    zh: '${y ? '${d.year}年' : ''}${d.month}月${d.day}日，${_zhDays[d.weekday - 1]}',
    en: '${_daysShort[d.weekday - 1]}, ${d.day} ${_monthsLong[d.month - 1]}${y ? ' ${d.year}' : ''}',
  );
}

String _repeatsYearly() => tr(
      zh: '每年重复',
      en: 'repeats yearly',
      zht: '每年重複',
      ja: '毎年',
      ko: '매년 반복',
      de: 'jährlich',
      fr: 'chaque année',
      es: 'cada año',
      pt: 'todo ano',
      it: 'ogni anno',
    );

/// List row date: "Fri, 18 Dec" or "12 Jan · repeats yearly".
String rowDate(CountdownEvent e, EventStatus s, DateTime today) {
  final d = s.target;
  final y = d.year != today.year && !e.yearlyRepeat;
  if (e.yearlyRepeat) {
    final day = _intl != null ? _fmt(DateFormat.ABBR_MONTH_DAY, d) : tr(zh: '${d.month}月${d.day}日', en: '${d.day} ${_monthsShort[d.month - 1]}');
    return '$day · ${_repeatsYearly()}';
  }
  if (_intl != null) return _fmt(y ? DateFormat.YEAR_ABBR_MONTH_WEEKDAY_DAY : DateFormat.ABBR_MONTH_WEEKDAY_DAY, d);
  return tr(
    zh: '${y ? '${d.year}年' : ''}${d.month}月${d.day}日 · ${_zhDays[d.weekday - 1]}',
    en: '${_daysShort[d.weekday - 1]}, ${d.day} ${_monthsShort[d.month - 1]}${y ? ' ${d.year}' : ''}',
  );
}

/// Detail header: "Thursday · 31 December 2026" / "星期四 · 2026年12月31日".
String fullDate(DateTime d) {
  if (_intl != null) return '${_fmt(DateFormat.WEEKDAY, d)} · ${longDate(d)}';
  return tr(
    zh: '${_zhDays[d.weekday - 1]} · ${d.year}年${d.month}月${d.day}日',
    en: '${_daysLong[d.weekday - 1]} · ${d.day} ${_monthsLong[d.month - 1]} ${d.year}',
  );
}

/// Widget footer: "31 Dec" / "12月31日".
String shortDate(DateTime d) => _intl != null
    ? _fmt(DateFormat.ABBR_MONTH_DAY, d)
    : tr(zh: '${d.month}月${d.day}日', en: '${d.day} ${_monthsShort[d.month - 1]}');

/// The word under a count: "days until" / "days since" / "天后" / "天前".
String countWord(EventStatus s) {
  if (s.isToday) {
    return tr(
        zh: '就是今天', en: 'is today', zht: '就是今天', ja: '今日', ko: '오늘', de: 'ist heute', fr: 'c’est aujourd’hui', es: 'es hoy', pt: 'é hoje', it: 'è oggi');
  }
  final one = s.absDays == 1;
  if (s.isFuture) {
    return tr(
      zh: '天后',
      en: one ? 'day until' : 'days until',
      zht: '天後',
      ja: '日後',
      ko: '일 남음',
      de: one ? 'Tag bis' : 'Tage bis',
      fr: one ? 'jour avant' : 'jours avant',
      es: one ? 'día para' : 'días para',
      pt: one ? 'dia até' : 'dias até',
      it: one ? 'giorno a' : 'giorni a',
    );
  }
  return tr(
    zh: '天前',
    en: one ? 'day since' : 'days since',
    zht: '天前',
    ja: '日前',
    ko: '일 지남',
    de: one ? 'Tag seit' : 'Tage seit',
    fr: one ? 'jour depuis' : 'jours depuis',
    es: one ? 'día desde' : 'días desde',
    pt: one ? 'dia desde' : 'dias desde',
    it: one ? 'giorno da' : 'giorni da',
  );
}

/// The line under the big count: "days until Iceland trip" / "天后 · 冰岛之旅".
String countTitle(EventStatus s, String title) => tr(
      zh: '${countWord(s)} · $title',
      en: '${countWord(s)} $title',
      zht: '${countWord(s)} · $title',
      ja: '${countWord(s)} · $title',
      ko: '${countWord(s)} · $title',
    );

/// One phrase for assistive tech: "23 days until Iceland trip".
String countPhrase(CountdownEvent e, EventStatus s) {
  final t = displayTitle(e);
  final n = s.absDays;
  if (s.isToday) {
    return tr(
        zh: '$t 就是今天', en: '$t is today', zht: '$t 就是今天', ja: '$tは今日', ko: '$t 오늘', de: '$t ist heute', fr: '$t, c’est aujourd’hui', es: '$t es hoy', pt: '$t é hoje', it: '$t è oggi');
  }
  return s.isFuture
      ? tr(
          zh: '距离$t还有 $n 天',
          en: '$n ${countWord(s)} $t',
          zht: '距離$t還有 $n 天',
          ja: '$tまであと$n日',
          ko: '$t까지 $n일',
          de: 'Noch $n ${n == 1 ? 'Tag' : 'Tage'} bis $t',
          fr: '$n ${countWord(s)} $t',
          es: '$n ${countWord(s)} $t',
          pt: '$n ${countWord(s)} $t',
          it: '$n ${countWord(s)} $t',
        )
      : tr(
          zh: '$t已过去 $n 天',
          en: '$n ${countWord(s)} $t',
          zht: '$t已過去 $n 天',
          ja: '$tから$n日',
          ko: '$t부터 $n일 지남',
          de: '$n ${countWord(s)} $t',
          fr: '$n ${countWord(s)} $t',
          es: '$n ${countWord(s)} $t',
          pt: '$n ${countWord(s)} $t',
          it: '$n ${countWord(s)} $t',
        );
}

String displayTitle(CountdownEvent e) => e.title.isEmpty
    ? tr(zh: '未命名', en: 'Untitled', zht: '未命名', ja: '無題', ko: '제목 없음', de: 'Ohne Titel', fr: 'Sans titre', es: 'Sin título', pt: 'Sem título', it: 'Senza titolo')
    : e.title;

/// The line under the detail top bar.
String moodLine(EventStatus s) => s.isToday
    ? tr(zh: '就是今天', en: 'Today is the day', zht: '就是今天', ja: 'いよいよ今日', ko: '바로 오늘이에요', de: 'Heute ist es so weit', fr: 'C’est le jour J', es: 'Hoy es el día', pt: 'Hoje é o dia', it: 'Oggi è il giorno')
    : s.isFuture
        ? tr(zh: '值得期待的一天', en: 'A day to look forward to', zht: '值得期待的一天', ja: '待ち遠しい日', ko: '기다려지는 날', de: 'Ein Tag zum Vorfreuen', fr: 'Un jour à attendre', es: 'Un día para esperar', pt: 'Um dia para esperar', it: 'Un giorno da aspettare')
        : tr(zh: '值得记住的一天', en: 'A day to remember', zht: '值得記住的一天', ja: '忘れたくない日', ko: '기억하고 싶은 날', de: 'Ein Tag zum Erinnern', fr: 'Un jour à retenir', es: 'Un día para recordar', pt: 'Um dia para lembrar', it: 'Un giorno da ricordare');

/// Weekday initials for the inline calendar, Monday first.
List<String> weekdayInitials() {
  if (_intl != null) {
    // 2024-01-01 was a Monday.
    return [for (var i = 0; i < 7; i++) DateFormat('EEEEE', _intl).format(DateTime(2024, 1, 1 + i))];
  }
  return tr(zh: '一二三四五六日', en: 'MTWTFSS').split('');
}
