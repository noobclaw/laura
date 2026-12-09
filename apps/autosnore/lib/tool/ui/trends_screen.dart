import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../export.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';

enum _Period { thisWeek, lastWeek, month }

/// Night-to-night trends (Pro): snore events per hour, one bar per night,
/// compared with the period before — and only fairly when the detection
/// setting did not change.
class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key, required this.store, this.now});
  final AutoSnoreStore store;
  final DateTime? now;

  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends State<TrendsScreen> {
  _Period period = _Period.thisWeek;

  (DateTime, DateTime) _range(_Period p, DateTime today) {
    final end = DateTime(today.year, today.month, today.day).add(const Duration(days: 1));
    return switch (p) {
      _Period.thisWeek => (end.subtract(const Duration(days: 7)), end),
      _Period.lastWeek => (end.subtract(const Duration(days: 14)), end.subtract(const Duration(days: 7))),
      _Period.month => (end.subtract(const Duration(days: 30)), end),
    };
  }

  /// A night counts for the morning it ends on.
  List<SleepSession> _in(DateTime a, DateTime b) => widget.store.sessions
      .where((s) {
        final e = DateTime.fromMillisecondsSinceEpoch(s.endMs);
        return !e.isBefore(a) && e.isBefore(b);
      })
      .toList()
    ..sort((x, y) => x.startMs.compareTo(y.startMs));

  /// Events per hour across the period, weighted by hours listened: a
  /// two-minute test with one snore would otherwise count as 30/h and drag
  /// a week's average with it.
  static double _avg(List<SleepSession> n) {
    var events = 0.0, hours = 0.0;
    for (final s in n) {
      final h = s.listenedMs / 3600000.0;
      events += s.snoreIndexPerHour * h;
      hours += h;
    }
    return hours <= 0 ? 0 : events / hours;
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final today = widget.now ?? DateTime.now();
    final (a, b) = _range(period, today);
    final nights = _in(a, b);
    final last = b.subtract(const Duration(days: 1));
    final span = b.difference(a).inDays;
    final (pa, pb) = (a.subtract(Duration(days: span)), a);
    final prev = _in(pa, pb);
    final avg = _avg(nights), prevAvg = _avg(prev);
    // Mornings with a recording: two recordings in one night (a test, then
    // the real night) are one night, so the count never exceeds the span.
    final nightsCovered = nights.map((s) {
      final e = DateTime.fromMillisecondsSinceEpoch(s.endMs);
      return DateTime(e.year, e.month, e.day);
    }).toSet().length;
    final sens = nights.map((s) => (s.sensitivity * 100).round()).toSet();
    final allSens = {...sens, ...prev.map((s) => (s.sensitivity * 100).round())};
    final same = allSens.length <= 1;
    final title = switch (period) {
      _Period.thisWeek => tr(zh: '这一周', en: 'Your week'),
      _Period.lastWeek => tr(zh: '上一周', en: 'Previous week'),
      _Period.month => tr(zh: '这个月', en: 'Your month'),
    };
    final prevWord = switch (period) {
      _Period.month => tr(zh: '上个 30 天', en: 'the 30 days before'),
      _ => tr(zh: '前一周', en: 'the week before'),
    };
    String change() {
      if (prev.isEmpty || prevAvg == 0) return tr(zh: '$prevWord没有可比的记录。', en: 'No nights to compare in $prevWord.');
      final pct = ((avg - prevAvg) / prevAvg * 100).round();
      if (pct == 0) return tr(zh: '与$prevWord持平(${prevAvg.toStringAsFixed(1)})。', en: 'Level with ${prevAvg.toStringAsFixed(1)} in $prevWord.');
      return pct < 0
          ? tr(zh: '比$prevWord的 ${prevAvg.toStringAsFixed(1)} 下降 ${-pct}%。', en: 'Down ${-pct}% from ${prevAvg.toStringAsFixed(1)} in $prevWord.')
          : tr(zh: '比$prevWord的 ${prevAvg.toStringAsFixed(1)} 上升 $pct%。', en: 'Up $pct% from ${prevAvg.toStringAsFixed(1)} in $prevWord.');
    }

    Widget row(String k, String v) => Container(
          constraints: const BoxConstraints(minHeight: 62),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            Expanded(child: Text(k, style: display(15, FontWeight.w500, color: c.ink))),
            Text(v, style: sys(15, FontWeight.w400, color: c.ink, tabular: true)),
          ]),
        );
    final sensWord = nights.isEmpty
        ? '—'
        : sens.length == 1
            ? tr(zh: '${sensitivityWord(nights.first.sensitivity)} · 未改动', en: '${sensitivityWord(nights.first.sensitivity)} · unchanged')
            : tr(zh: '期间改动过', en: 'Changed in this period');

    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: '跨夜趋势', en: 'Night-to-night trends'),
        trailing: IconButton(
          tooltip: tr(zh: '导出趋势 CSV', en: 'Export trend CSV'),
          onPressed: nights.isEmpty ? null : () => _export(context, nights),
          icon: Icon(Icons.ios_share, color: c.ink, size: 22),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
              children: [
                Row(children: [
                  Expanded(child: Text(title, style: display(30, FontWeight.w600, height: 36, color: c.ink))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(999)),
                    child: Text('Pro', style: sys(12, FontWeight.w600, color: c.accent)),
                  ),
                ]),
                const SizedBox(height: 10),
                Text(
                  tr(
                    zh: '${a.month}月${a.day}日–${last.month}月${last.day}日 · 每小时鼾声事件',
                    en: '${a.month == last.month ? '${a.day}' : '${a.day} ${monthLine(a.millisecondsSinceEpoch).split(' ').first}'}–${last.day} ${monthLine(last.millisecondsSinceEpoch).split(' ').first} · snore events per hour',
                  ),
                  style: sys(13, FontWeight.w400, color: c.muted),
                ),
                const SizedBox(height: 20),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final p in _Period.values)
                    // DsChip centres its label and so fills the width it is
                    // given; in a Wrap that made every chip a full-width row.
                    IntrinsicWidth(
                      child: DsChip(
                        label: switch (p) {
                          _Period.thisWeek => tr(zh: '本周', en: 'This week'),
                          _Period.lastWeek => tr(zh: '上周', en: 'Previous week'),
                          _Period.month => tr(zh: '30 天', en: 'Month'),
                        },
                        selected: p == period,
                        onTap: () => setState(() => period = p),
                      ),
                    ),
                ]),
                const SizedBox(height: 22),
                if (nights.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Text(tr(zh: '这段时间没有记录。', en: 'No nights recorded in this period.'),
                        textAlign: TextAlign.center, style: sys(15, FontWeight.w400, color: c.muted)),
                  )
                else
                  _Bars(nights: nights),
                const SizedBox(height: 24),
                Text(
                  tr(zh: '平均每小时 ${avg.toStringAsFixed(1)} 次', en: '${avg.toStringAsFixed(1)} events per hour'),
                  style: display(20, FontWeight.w600, color: c.ink),
                ),
                const SizedBox(height: 8),
                Text(change(), style: sys(15, FontWeight.w400, color: c.muted)),
                const SizedBox(height: 14),
                row(tr(zh: '记录的夜晚', en: 'Nights recorded'), tr(zh: '$nightsCovered / $span', en: '$nightsCovered of $span')),
                row(tr(zh: '灵敏度', en: 'Sensitivity'), sensWord),
                row(tr(zh: '对比口径', en: 'Comparison'),
                    same ? tr(zh: '相同检测设置', en: 'Same detection setting') : tr(zh: '设置不同 · 仅供参考', en: 'Different settings · compare with care')),
                const SizedBox(height: 18),
                DsNote(
                  text: tr(
                    zh: '请对比摆放位置和灵敏度相近的记录。换了位置或灵敏度,检测到的内容也会不同。',
                    en: 'Compare recordings made with similar placement and sensitivity. A different setup changes what is detected.',
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
            child: DsButton(
              label: tr(zh: '导出趋势 CSV', en: 'Export trend CSV'),
              icon: Icons.download_outlined,
              secondary: true,
              onPressed: nights.isEmpty ? null : () => _export(context, nights),
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _export(BuildContext context, List<SleepSession> nights) async {
    final ok = await shareTrendCsv(nights);
    if (!ok && context.mounted) dsToast(context, tr(zh: '导出失败,请重试。', en: 'Export failed. Please try again.'), long: true);
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.nights});
  final List<SleepSession> nights;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final maxV = nights.map((s) => s.snoreIndexPerHour).fold<double>(0, math.max);
    final top = math.max(10.0, (maxV / 5).ceil() * 5.0);
    const h = 180.0;
    final label = sys(10, FontWeight.w400, color: c.muted, tabular: true);
    return Semantics(
      label: tr(zh: '${nights.length} 晚的每小时鼾声事件柱状图', en: 'Bar chart of snore events per hour for ${nights.length} nights'),
      child: ExcludeSemantics(
        child: Column(children: [
          SizedBox(
            height: h,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                width: 22,
                child: Stack(children: [
                  Positioned(top: 0, left: 0, child: Text(top.toStringAsFixed(0), style: label)),
                  Positioned(top: h / 2 - 6, left: 0, child: Text((top / 2).toStringAsFixed(0), style: label)),
                ]),
              ),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(border: Border(left: BorderSide(color: c.line), bottom: BorderSide(color: c.line))),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (int i = 0; i < nights.length; i++)
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: (nights[i].snoreIndexPerHour / top).clamp(0.02, 1.0),
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: nights.length > 10 ? 8 : 22,
                              decoration: BoxDecoration(
                                color: i == nights.length - 1 ? c.accent : c.soft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const SizedBox(width: 28),
            for (int i = 0; i < nights.length; i++)
              Expanded(
                child: Text(
                  nights.length > 10 && i % 5 != 0 && i != nights.length - 1 ? '' : '${DateTime.fromMillisecondsSinceEpoch(nights[i].endMs).day}',
                  textAlign: TextAlign.center,
                  style: label,
                ),
              ),
            const SizedBox(width: 6),
          ]),
        ]),
      ),
    );
  }
}
