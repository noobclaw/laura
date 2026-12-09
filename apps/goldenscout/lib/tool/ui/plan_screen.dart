
import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../astro.dart';
import '../location_store.dart';
import 'almanac.dart';
import 'dial.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'home_shell.dart';
import 'paywall_screen.dart';
import 'share_screen.dart';

/// Plan the light for another date: a week strip, the full calendar, the
/// date's dial and the next seven days. Dates other than today are Pro; the
/// chosen place and date survive the paywall.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key, required this.store, required this.onSpots});
  final LocationStore store;
  final VoidCallback onSpots;

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  late DateTime _date = _today;

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  LocationStore get store => widget.store;

  Future<void> _choose(DateTime d) async {
    if (d != _today && !store.pro) {
      await showPaywall(context, store,
          reason: tr(zh: '规划今天以外的日期是 Pro 功能。地点和日期都会保留。', en: 'Planning dates other than today is part of Pro. Your place and date stay selected.'));
      if (!store.pro || !mounted) return;
    }
    setState(() => _date = d);
    // Counted at most once a day: flicking through dates in one sitting is
    // not three separate times the app helped.
    noteCoreActionOncePerDay();
  }

  Future<void> _calendar() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked != null) await _choose(DateTime(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final a = Almanac.of(store, date: _date);
    if (a == null) return NoPlace(onSpots: widget.onSpots, store: store);
    final strip = [for (var i = 0; i < 7; i++) _today.add(Duration(days: i))];
    final week = [for (var i = 0; i < 7; i++) _date.add(Duration(days: i))];
    return Column(children: [
      _bar(context, c),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Row(children: [
              Expanded(child: Text(monthYear(_date), style: display(20, FontWeight.w600, color: c.ink))),
              DsLink(label: tr(zh: '日历', en: 'Calendar'), icon: Icons.calendar_today_outlined, color: c.ink, onPressed: _calendar),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              for (var i = 0; i < strip.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Semantics(
                    selected: strip[i] == _date,
                    button: true,
                    label: weekdayDay(strip[i]),
                    child: GestureDetector(
                      onTap: () => _choose(strip[i]),
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: strip[i] == _date ? c.soft : c.paper,
                          borderRadius: BorderRadius.circular(DsRadius.control),
                          border: Border.all(color: strip[i] == _date ? c.ink : c.line, width: strip[i] == _date ? 1.5 : 1),
                        ),
                        child: Text('${strip[i].day}', style: sys(14, FontWeight.w500, color: c.ink, tabular: true)),
                      ),
                    ),
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 10),
            Text('${placeName(store)} · ${zoneLabel(a.day)}', style: sys(11, FontWeight.w400, color: c.muted)),
            const SizedBox(height: 8),
            Center(child: LightDial(day: a.day, atMinute: a.minute, sunAz: a.sun.azimuth, sunAlt: a.sun.altitude, size: 220)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text(tr(zh: '接下来七天', en: 'Next seven days'), style: display(18, FontWeight.w600, color: c.ink))),
              if (!store.pro)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
                  child: Text('Pro', style: sys(11, FontWeight.w600, color: c.ink)),
                ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(flex: 3, child: Text(tr(zh: '日期', en: 'Date'), style: sys(12, FontWeight.w400, color: c.muted))),
              Expanded(flex: 5, child: Text(tr(zh: '傍晚黄金时段', en: 'Golden hour PM'), textAlign: TextAlign.center, style: sys(12, FontWeight.w400, color: c.muted))),
              Expanded(flex: 3, child: Text(tr(zh: '日落', en: 'Sunset'), textAlign: TextAlign.right, style: sys(12, FontWeight.w400, color: c.muted))),
            ]),
            for (final (i, d) in week.indexed)
              if (store.pro || i == 0) _weekRow(c, d) else if (i == 1) _locked(c),
            const SizedBox(height: 10),
            Text(
              tr(zh: '未来日期使用同一套离线星历计算。极昼、极夜时会显示「无日出／日落」。', en: 'Future dates use the same offline ephemeris. Polar days display “No sunrise / sunset” as appropriate.'),
              style: sys(11, FontWeight.w400, color: c.muted),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _bar(BuildContext context, DsColors c) => SizedBox(
        height: 56,
        child: Row(children: [
          const SizedBox(width: 54),
          Expanded(child: Text(tr(zh: '规划光线', en: 'Plan the light'), textAlign: TextAlign.center, style: sys(17, FontWeight.w600, color: c.ink))),
          IconButton(
            tooltip: tr(zh: '分享', en: 'Share'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareScreen(store: store, date: _date))),
            icon: Icon(Icons.ios_share, color: c.ink, size: 22),
          ),
          const SizedBox(width: 6),
        ]),
      );

  Widget _weekRow(DsColors c, DateTime d) {
    final isHere = store.activeName == LocationStore.currentLocationKey;
    final day = computeDayLight(d, store.activeLat!, store.activeLon!, deviceZone: isHere);
    // Polar night can still have a golden window (the sun peaks between
    // −4° and +6°); range() shows "—" when there is none.
    final golden = range(day, day.goldenStartPm, day.goldenEndPm);
    final sunset = day.polarDay || day.polarNight ? tr(zh: '无日落', en: 'No sunset') : clock(day, day.sunset.time);
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
      child: Row(children: [
        Expanded(flex: 3, child: Text(shortDay(d), style: sys(13, FontWeight.w400, color: c.ink))),
        Expanded(flex: 5, child: Text(golden, textAlign: TextAlign.center, style: display(14, FontWeight.w600, color: c.ink, tabular: true))),
        Expanded(flex: 3, child: Text(sunset, textAlign: TextAlign.right, style: display(14, FontWeight.w600, color: c.ink, tabular: true))),
      ]),
    );
  }

  Widget _locked(DsColors c) => Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
        child: Row(children: [
          Icon(Icons.lock_outline, size: 16, color: c.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(tr(zh: '其余六天随 Pro 解锁', en: 'The other six days come with Pro'), style: sys(13, FontWeight.w400, color: c.muted))),
          DsLink(label: tr(zh: '了解 Pro', en: 'See Pro'), color: c.ink, onPressed: () => showPaywall(context, store)),
        ]),
      );
}
