import 'package:flutter/material.dart';

import '../core/l10n.dart';

/// A single tracked day: either a countdown to a future date or a count-up
/// since a past date. Anniversaries/birthdays set [yearlyRepeat] so the target
/// rolls forward to the next occurrence automatically.
class CountdownEvent {
  CountdownEvent({
    required this.id,
    required this.title,
    required this.date,
    this.emoji = '📅',
    this.colorValue = 0xFFE7625F,
    this.pinned = false,
    this.yearlyRepeat = false,
    this.note = '',
  });

  final String id;
  String title;

  /// Anchor date (date-only semantics; time part is ignored).
  DateTime date;
  String emoji;
  int colorValue;
  bool pinned;

  /// When true the event repeats every year (birthdays, anniversaries) and the
  /// effective target is the next occurrence on or after today.
  bool yearlyRepeat;
  String note;

  /// The ink this day is drawn in. Days saved before the 2026-12 redesign
  /// keep their stored value; it is shown as the matching new ink.
  Color get color => Color(inkOf(colorValue));

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'date': date.toIso8601String(),
        'emoji': emoji,
        'color': colorValue,
        'pinned': pinned,
        'yearly': yearlyRepeat,
        'note': note,
      };

  static CountdownEvent fromJson(Map<String, dynamic> j) => CountdownEvent(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? '',
        date: DateTime.parse(j['date'] as String),
        emoji: (j['emoji'] as String?) ?? '📅',
        colorValue: (j['color'] as int?) ?? 0xFFE7625F,
        pinned: (j['pinned'] as bool?) ?? false,
        yearlyRepeat: (j['yearly'] as bool?) ?? false,
        note: (j['note'] as String?) ?? '',
      );
}

/// Strip a [DateTime] to date-only in the local calendar.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole-day difference between two dates, DST-safe (computed in UTC so a
/// clock change never adds/removes an hour that flips the day count).
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// Clamp (month, day) into a valid date of [year]. Handles Feb 29 in non-leap
/// years by falling back to the last valid day of that month (Feb 28).
DateTime clampToMonth(int year, int month, int day) {
  final lastDay = DateTime(year, month + 1, 0).day; // day 0 => last day of month
  return DateTime(year, month, day <= lastDay ? day : lastDay);
}

/// Next yearly occurrence of [anchor]'s month/day on or after [today].
/// An anchor still in the future is itself the next occurrence: a wedding on
/// 1 March 2028 marked "repeat yearly" counts down to 2028, not to 1 March
/// 2027 (a day that is not an anniversary of anything yet).
DateTime nextYearlyOccurrence(DateTime anchor, DateTime today) {
  final t = dateOnly(today);
  final a = dateOnly(anchor);
  if (a.isAfter(t)) return a;
  var candidate = clampToMonth(t.year, anchor.month, anchor.day);
  if (candidate.isBefore(t)) {
    candidate = clampToMonth(t.year + 1, anchor.month, anchor.day);
  }
  return candidate;
}

/// The date the countdown actually points at right now (rolls forward for
/// yearly-repeating events).
DateTime effectiveDate(CountdownEvent e, DateTime today) =>
    e.yearlyRepeat ? nextYearlyOccurrence(e.date, today) : dateOnly(e.date);

/// Computed status of an event relative to [today].
class EventStatus {
  const EventStatus({required this.days, required this.target});

  /// Whole days from today to the effective target. Positive = future,
  /// 0 = today, negative = past.
  final int days;
  final DateTime target;

  bool get isToday => days == 0;
  bool get isFuture => days > 0;
  bool get isPast => days < 0;

  int get absDays => days.abs();
}

EventStatus statusOf(CountdownEvent e, DateTime today) {
  final target = effectiveDate(e, today);
  return EventStatus(days: daysBetween(today, target), target: target);
}

/// Fraction elapsed (0..1) through the current cycle toward the effective
/// target, or null when there is no meaningful origin to measure from.
///
/// For yearly-repeating events the cycle runs from the previous occurrence to
/// the next one, so the indicator fills steadily as the anniversary
/// approaches. One-off dates have no natural start point (and past count-ups
/// keep growing without a ceiling), so they return null and skip the viz.
double? progressOf(CountdownEvent e, DateTime today) {
  if (!e.yearlyRepeat) return null;
  // Before the first occurrence there is no previous one to measure from.
  if (dateOnly(e.date).isAfter(dateOnly(today))) return null;
  final target = nextYearlyOccurrence(e.date, today);
  final prev = clampToMonth(target.year - 1, e.date.month, e.date.day);
  final total = daysBetween(prev, target);
  if (total <= 0) return null;
  final elapsed = daysBetween(prev, today);
  return (elapsed / total).clamp(0.0, 1.0);
}

/// Sort key: pinned first, then nearest upcoming (incl. today) ascending, then
/// past events by how recent they are (closest to today first).
int compareEvents(CountdownEvent a, CountdownEvent b, DateTime today) {
  if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
  final sa = statusOf(a, today);
  final sb = statusOf(b, today);
  final aPast = sa.isPast;
  final bPast = sb.isPast;
  if (aPast != bPast) return aPast ? 1 : -1; // upcoming block before past block
  if (aPast) {
    // both past: most recent (days closest to 0, i.e. largest/least-negative) first
    return sb.days.compareTo(sa.days);
  }
  // both upcoming: soonest first
  return sa.days.compareTo(sb.days);
}

/// Sorted copy of [events] for display.
List<CountdownEvent> sortedEvents(List<CountdownEvent> events, DateTime today) {
  final copy = [...events];
  copy.sort((a, b) => compareEvents(a, b, today));
  return copy;
}

/// The eight ink colors offered in the editor (Pro unlocks the full set).
/// Muted stationery inks from the 2026-12 redesign (design/ui/tokens.md).
const List<int> kEventColors = [
  0xFFE7625F, // coral (default / brand)
  0xFFDC8B3F, // orange
  0xFFBE9A32, // ochre
  0xFF5B8B68, // green
  0xFF6E88A5, // blue
  0xFF907A9F, // violet
  0xFFBA7890, // rose
  0xFF8A8173, // stone
];

/// Saturated colors of the pre-redesign palette, by slot.
const List<int> _legacyColors = [
  0xFFE7625F, 0xFFEF8E3E, 0xFFF2B705, 0xFF4CAF82,
  0xFF3E9CE7, 0xFF7C6FE0, 0xFFE06FAE, 0xFF6D7A8C,
];

/// A stored color value as an ink of the current palette (legacy values map
/// slot for slot; anything else passes through).
int inkOf(int value) {
  final i = _legacyColors.indexOf(value);
  return i >= 0 ? kEventColors[i] : value;
}

/// The first two colors are always free; the rest need Pro.
const int kFreeColorCount = 2;

/// Emoji presets shown in the editor.
const List<String> kEventEmojis = [
  '✈️', '🎂', '🎓', '🏠', '❤️', '⛰️', '📅', '💼', '🎉',
  '💍', '👶', '🩺', '📝', '🏃', '🌟', '🎯', '🎄',
];

/// Localized weekday label for a date (周一 … 周日 / Mon … Sun).
String weekdayLabel(DateTime d) {
  const zhNames = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  const enNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final i = (d.weekday - 1) % 7;
  return tr(zh: zhNames[i], en: enNames[i]);
}
