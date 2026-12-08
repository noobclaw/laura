import '../../core/l10n.dart';
import '../models.dart';

/// Date and count wording for the paper-calendar redesign. No intl package:
/// the app only speaks English and Chinese, so the names are spelled out.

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

String monthName(int m) => _monthsLong[m - 1];

/// "Today · 8 December 2026" / "今天 · 2026年12月8日"
String todayLine(DateTime d) => tr(
      zh: '今天 · ${d.year}年${d.month}月${d.day}日',
      en: 'Today · ${d.day} ${_monthsLong[d.month - 1]} ${d.year}',
    );

/// Calendar block header: "Thu, 31 December" / "12月31日，星期四".
/// The year is added when it is not the current one.
String blockDate(DateTime d, DateTime today) {
  final y = d.year != today.year;
  return tr(
    zh: '${y ? '${d.year}年' : ''}${d.month}月${d.day}日，${_zhDays[d.weekday - 1]}',
    en: '${_daysShort[d.weekday - 1]}, ${d.day} ${_monthsLong[d.month - 1]}${y ? ' ${d.year}' : ''}',
  );
}

/// List row date: "Fri, 18 Dec" or "12 Jan · repeats yearly".
String rowDate(CountdownEvent e, EventStatus s, DateTime today) {
  final d = s.target;
  final y = d.year != today.year && !e.yearlyRepeat;
  if (e.yearlyRepeat) {
    return tr(
      zh: '${d.month}月${d.day}日 · 每年重复',
      en: '${d.day} ${_monthsShort[d.month - 1]} · repeats yearly',
    );
  }
  return tr(
    zh: '${y ? '${d.year}年' : ''}${d.month}月${d.day}日 · ${_zhDays[d.weekday - 1]}',
    en: '${_daysShort[d.weekday - 1]}, ${d.day} ${_monthsShort[d.month - 1]}${y ? ' ${d.year}' : ''}',
  );
}

/// Detail header: "Thursday · 31 December 2026" / "星期四 · 2026年12月31日".
String fullDate(DateTime d) => tr(
      zh: '${_zhDays[d.weekday - 1]} · ${d.year}年${d.month}月${d.day}日',
      en: '${_daysLong[d.weekday - 1]} · ${d.day} ${_monthsLong[d.month - 1]} ${d.year}',
    );

/// Widget footer: "31 Dec" / "12月31日".
String shortDate(DateTime d) =>
    tr(zh: '${d.month}月${d.day}日', en: '${d.day} ${_monthsShort[d.month - 1]}');

/// The word under a count: "days until" / "days since" / "天后" / "天前".
String countWord(EventStatus s) {
  if (s.isToday) return tr(zh: '就是今天', en: 'is today');
  if (s.isFuture) {
    return tr(zh: '天后', en: s.absDays == 1 ? 'day until' : 'days until');
  }
  return tr(zh: '天前', en: s.absDays == 1 ? 'day since' : 'days since');
}

/// One phrase for assistive tech: "23 days until Iceland trip".
String countPhrase(CountdownEvent e, EventStatus s) {
  final t = displayTitle(e);
  if (s.isToday) return tr(zh: '$t 就是今天', en: '$t is today');
  return s.isFuture
      ? tr(zh: '距离$t还有 ${s.absDays} 天', en: '${s.absDays} ${countWord(s)} $t')
      : tr(zh: '$t已过去 ${s.absDays} 天', en: '${s.absDays} ${countWord(s)} $t');
}

String displayTitle(CountdownEvent e) =>
    e.title.isEmpty ? tr(zh: '未命名', en: 'Untitled') : e.title;

/// The line under the detail top bar.
String moodLine(EventStatus s) => s.isToday
    ? tr(zh: '就是今天', en: 'Today is the day')
    : s.isFuture
        ? tr(zh: '值得期待的一天', en: 'A day to look forward to')
        : tr(zh: '值得记住的一天', en: 'A day to remember');

/// Weekday initials for the inline calendar, Monday first.
List<String> weekdayInitials() => tr(zh: '一二三四五六日', en: 'MTWTFSS').split('');
