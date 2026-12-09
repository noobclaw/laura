import '../../core/l10n.dart';
import '../models.dart';

String _two(int n) => n.toString().padLeft(2, '0');

const _monthsEn = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _monthsShortEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _daysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _daysZh = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];

DateTime _d(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);

/// "Tuesday, 8 December" / "12月8日 星期二".
String todayLine(DateTime d) => tr(
      zh: '${d.month}月${d.day}日 ${_daysZh[d.weekday - 1]}',
      en: '${_daysEn[d.weekday - 1]}, ${d.day} ${_monthsEn[d.month - 1]}',
    );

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
  final b = a.add(const Duration(days: 1));
  if (a.month == b.month) {
    return tr(zh: '${a.month}月${a.day}–${b.day}日', en: '${a.day}–${b.day} ${_monthsEn[a.month - 1]}');
  }
  return tr(
    zh: '${a.month}月${a.day}日–${b.month}月${b.day}日',
    en: '${a.day} ${_monthsShortEn[a.month - 1]} – ${b.day} ${_monthsShortEn[b.month - 1]}',
  );
}

/// "7 Dec 23:08 → 8 Dec 06:32".
String windowLine(SleepSession s) {
  final a = _d(s.startMs), b = _d(s.endMs);
  String day(DateTime d) => tr(zh: '${d.month}月${d.day}日', en: '${d.day} ${_monthsShortEn[d.month - 1]}');
  return '${day(a)} ${clock(s.startMs)} → ${day(b)} ${clock(s.endMs)}';
}

/// "December 2026" / "2026年12月".
String monthLine(int ms) {
  final d = _d(ms);
  return tr(zh: '${d.year}年${d.month}月', en: '${_monthsEn[d.month - 1]} ${d.year}');
}

/// "7h 24m", "43m", "1m 08s", "43s".
String hm(int ms) {
  final sec = ms ~/ 1000;
  final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, s = sec % 60;
  if (h > 0) return tr(zh: '$h小时${_two(m)}分', en: '${h}h ${_two(m)}m');
  if (m > 0) return tr(zh: '$m分钟', en: '${m}m');
  return tr(zh: '$s秒', en: '${s}s');
}

/// "1 event" / "19 events" (English plural; Chinese has none).
String eventsWord(int n) => tr(zh: '$n 次', en: '$n ${n == 1 ? 'event' : 'events'}');

/// Event length: "1m 08s" / "43s" / "1.4s". Under ten seconds a tenth is
/// shown — a 1.4 s snore used to read "1s", the same as a 1.0 s one.
String eventLength(int ms) {
  if (ms < 9950) {
    final t = (ms / 1000).toStringAsFixed(1);
    return tr(zh: '$t秒', en: '${t}s');
  }
  final sec = (ms / 1000).round();
  final m = sec ~/ 60, s = sec % 60;
  if (m > 0) return tr(zh: '$m分${_two(s)}秒', en: '${m}m ${_two(s)}s');
  return tr(zh: '$s秒', en: '${s}s');
}

/// Running clock "02:14:32".
String elapsed(int ms) {
  final sec = ms ~/ 1000;
  return '${_two(sec ~/ 3600)}:${_two((sec % 3600) ~/ 60)}:${_two(sec % 60)}';
}

/// dBFS with a real minus sign: "−18.2 dBFS".
String dbfs(double v, {int digits = 1}) => '${v < 0 ? '−' : ''}${v.abs().toStringAsFixed(digits)} dBFS';

String bandWord(SnoreBand b) => switch (b) {
      SnoreBand.quiet => tr(zh: '安静', en: 'Quiet'),
      SnoreBand.mild => tr(zh: '轻微', en: 'Mild'),
      SnoreBand.moderate => tr(zh: '中等', en: 'Moderate'),
      SnoreBand.loud => tr(zh: '响亮', en: 'Loud'),
    };

/// "Snore index 5.7/h · score 18".
String nightSummary(SleepSession s) => tr(
      zh: '鼾声指数 ${s.snoreIndexPerHour.toStringAsFixed(1)}/时 · 评分 ${s.score}',
      en: 'Snore index ${s.snoreIndexPerHour.toStringAsFixed(1)}/h · score ${s.score}',
    );

/// Sensitivity word for a 0–1 slider value.
String sensitivityWord(double v) => v < 0.34
    ? tr(zh: '低', en: 'Low')
    : v < 0.67
        ? tr(zh: '中', en: 'Medium')
        : tr(zh: '高', en: 'High');
