import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../astro.dart';
import '../location_store.dart';
import '../sensors.dart';
import 'almanac.dart';
import 'compass_screen.dart';
import 'dial.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'plan_screen.dart';
import 'paywall_screen.dart';
import 'settings_screen.dart';
import 'share_screen.dart';
import 'spots_screen.dart';

/// Today / Plan / Spots with a quiet underlined tab bar.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store, required this.sensors, required this.dayChange});
  final LocationStore store;
  final SensorHub sensors;
  final Listenable dayChange;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The marker and the countdown move with the clock.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    _refreshHere();
  }

  bool _refreshing = false;

  /// "Current location" means where the phone is now, not where it was when
  /// the button was last tapped: re-fix quietly at launch and on every return
  /// to the foreground (only if location is already allowed).
  Future<void> _refreshHere() async {
    final store = widget.store;
    if (!store.loaded) {
      void once() {
        if (!store.loaded) return;
        store.removeListener(once);
        _refreshHere();
      }
      store.addListener(once);
      return;
    }
    if (_refreshing || store.activeName != LocationStore.currentLocationKey) return;
    _refreshing = true;
    try {
      final fix = await SensorHub.quietFix();
      if (fix == null || !mounted) return;
      if (store.activeName != LocationStore.currentLocationKey) return; // user picked a spot meanwhile
      final moved = (fix.lat - (store.activeLat ?? 999)).abs() > 0.01 ||
          (fix.lon - (store.activeLon ?? 999)).abs() > 0.01;
      if (moved) store.useCurrentLocation(fix.lat, fix.lon);
    } finally {
      _refreshing = false;
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.sensors.stopCompass();
    super.dispose();
  }

  /// The magnetometer runs only while the compass page is open (see
  /// CompassScreen); stop it if the app leaves the foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) widget.sensors.stopCompass();
    if (state == AppLifecycleState.resumed) _refreshHere();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.store, widget.dayChange]),
      builder: (context, _) {
        if (!widget.store.loaded) return Scaffold(backgroundColor: c.bg);
        final pages = [
          TodayScreen(store: widget.store, sensors: widget.sensors, onSpots: () => setState(() => _tab = 2)),
          PlanScreen(store: widget.store, onSpots: () => setState(() => _tab = 2)),
          SpotsScreen(store: widget.store, onDone: () => setState(() => _tab = 0)),
        ];
        return Scaffold(
          backgroundColor: c.bg,
          body: SafeArea(bottom: false, child: IndexedStack(index: _tab, children: pages)),
          bottomNavigationBar: _TabBar(index: _tab, onTap: (i) => setState(() => _tab = i)),
        );
      },
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final items = [
      (Icons.wb_sunny_outlined, tr(zh: '今日', en: 'Today')),
      (Icons.calendar_today_outlined, tr(zh: '规划', en: 'Plan')),
      (Icons.location_on_outlined, tr(zh: '机位', en: 'Spots')),
    ];
    return Container(
      decoration: BoxDecoration(color: c.bg, border: Border(top: BorderSide(color: c.line))),
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).viewPadding.bottom),
      child: Row(children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: Semantics(
              selected: i == index,
              button: true,
              child: InkWell(
                onTap: () => onTap(i),
                child: Container(
                  height: 52,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: i == index ? c.ink : Colors.transparent, width: 2)),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(items[i].$1, size: 19, color: i == index ? c.ink : c.muted),
                    const SizedBox(width: 6),
                    Text(items[i].$2, style: sys(14, i == index ? FontWeight.w600 : FontWeight.w400, color: i == index ? c.ink : c.muted)),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Place header shared by Today: app caption, place switch, Share, More.
class PlaceHeader extends StatelessWidget {
  const PlaceHeader({super.key, required this.store, required this.onSpots, this.onShare});
  final LocationStore store;
  final VoidCallback onSpots;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
      child: Row(children: [
        Expanded(
          child: Semantics(
            button: true,
            label: tr(zh: '切换机位', en: 'Switch spot'),
            child: InkWell(
              onTap: onSpots,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('GoldenScout', style: sys(11, FontWeight.w400, color: c.muted)),
                Row(children: [
                  Flexible(
                    child: Text(placeName(store),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: display(18, FontWeight.w600, color: c.ink)),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down, size: 20, color: c.ink),
                ]),
              ]),
            ),
          ),
        ),
        if (onShare != null)
          IconButton(tooltip: tr(zh: '分享', en: 'Share'), onPressed: onShare, icon: Icon(Icons.ios_share, color: c.ink, size: 22)),
        IconButton(
          tooltip: tr(zh: '设置', en: 'Settings'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store))),
          icon: Icon(Icons.more_horiz, color: c.muted),
        ),
      ]),
    );
  }
}

/// A label · value row of the day's schedule.
class ScheduleRow extends StatelessWidget {
  const ScheduleRow(this.label, this.value, {super.key, this.dense = false});
  final String label;
  final String value;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      constraints: BoxConstraints(minHeight: dense ? 32 : 40),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Row(children: [
        Expanded(child: Text(label, style: sys(14, FontWeight.w400, color: c.ink))),
        Text(value, style: display(15, FontWeight.w600, color: c.ink, tabular: true)),
      ]),
    );
  }
}

String inLabel(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  if (h == 0) return tr(zh: '$m 分钟后', en: 'In $m min');
  return tr(zh: '$h 小时 $m 分钟后', en: 'In $h h $m min');
}

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.store, required this.sensors, required this.onSpots});
  final LocationStore store;
  final SensorHub sensors;
  final VoidCallback onSpots;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final a = Almanac.of(store);
    if (a == null) return NoPlace(onSpots: onSpots, store: store);
    final day = a.day;
    final next = a.nextGolden;
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        PlaceHeader(store: store, onSpots: onSpots, onShare: () => push(ShareScreen(store: store))),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Text('${weekdayDay(day.date)} · ${zoneLabel(day)}', style: sys(12, FontWeight.w400, color: c.muted)),
        ),
        const SizedBox(height: 8),
        Center(
          child: Semantics(
            button: true,
            hint: tr(zh: '打开太阳和月亮方向', en: 'Opens sun and moon direction'),
            child: GestureDetector(
              onTap: () => push(CompassScreen(store: store, sensors: sensors)),
              child: LightDial(day: day, atMinute: a.minute, sunAz: a.sun.azimuth, sunAlt: a.sun.altitude, size: 230),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: _NextEvent(a: a, next: next),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            Container(height: 1, color: c.line),
            if (day.polarNight || day.polarDay)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: DsNote(
                  text: day.polarNight
                      ? tr(zh: '极夜：今天太阳不会升到地平线以上，所以没有日出、日落时间。', en: 'Polar night: the sun stays below the horizon today, so there is no sunrise or sunset time.')
                      : tr(zh: '极昼：今天太阳不会落下，所以没有日出、日落时间。', en: 'Midnight sun: the sun does not set today, so there is no sunrise or sunset time.'),
                ),
              ),
            ScheduleRow(tr(zh: '清晨蓝调', en: 'Blue hour AM'), range(day, day.dawnCivil, day.goldenStartAm)),
            ScheduleRow(
                '${tr(zh: '日出', en: 'Sunrise')}${day.sunrise.azimuth == null ? '' : ' · ${day.sunrise.azimuth!.round()}°'}', clock(day, day.sunrise.time)),
            ScheduleRow(tr(zh: '清晨黄金时段', en: 'Golden hour AM'), range(day, day.goldenStartAm, day.goldenEndAm)),
            ScheduleRow(
                '${tr(zh: '正午', en: 'Solar noon')}${day.noonAltitude == null ? '' : tr(zh: ' · 最高 ${day.noonAltitude!.toStringAsFixed(1)}°', en: ' · ${day.noonAltitude!.toStringAsFixed(1)}° max')}',
                clock(day, day.solarNoon)),
            ScheduleRow(tr(zh: '傍晚黄金时段', en: 'Golden hour PM'), range(day, day.goldenStartPm, day.goldenEndPm)),
            ScheduleRow(
                '${tr(zh: '日落', en: 'Sunset')}${day.sunset.azimuth == null ? '' : ' · ${day.sunset.azimuth!.round()}°'}', clock(day, day.sunset.time)),
            ScheduleRow(tr(zh: '傍晚蓝调', en: 'Blue hour PM'), range(day, day.goldenEndPm, day.duskCivil)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
          child: MoonLine(a: a, store: store),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Text(tr(zh: '离线星历 · 不需要网络', en: 'Offline ephemeris · No network needed'), style: sys(11, FontWeight.w400, color: c.muted)),
        ),
      ],
    );
  }
}

class _NextEvent extends StatelessWidget {
  const _NextEvent({required this.a, required this.next});
  final Almanac a;
  final ({String label, LightMoment start, LightMoment end})? next;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final n = next;
    if (n == null) {
      final d = a.day;
      final none = d.goldenStartAm.time == null && d.goldenEndAm.time == null && d.goldenStartPm.time == null && d.goldenEndPm.time == null;
      if (d.polarNight || d.polarDay || none) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            d.polarNight
                ? tr(zh: '极夜:太阳今天不会升起', en: 'Polar night: the sun does not rise today')
                : d.polarDay
                    ? tr(zh: '极昼:太阳今天不会落下', en: 'Midnight sun: the sun does not set today')
                    : tr(zh: '今天这里没有黄金时段', en: 'No golden hour here today'),
            style: sys(13, FontWeight.w400, color: c.muted),
          ),
          const SizedBox(height: 2),
          Text(tr(zh: '去「规划」看看其他日子', en: 'Check other days in Plan'), style: display(24, FontWeight.w600, color: c.ink)),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr(zh: '今天的黄金时段已经过去', en: 'Today’s golden hours have passed'), style: sys(13, FontWeight.w400, color: c.muted)),
        const SizedBox(height: 2),
        Text(tr(zh: '去「规划」看明天', en: 'See tomorrow in Plan'), style: display(24, FontWeight.w600, color: c.ink)),
      ]);
    }
    final start = a.day.instantOf(n.start.time!);
    final end = a.day.instantOf(n.end.time!);
    final ongoing = a.isToday && start.isBefore(a.now) && end.isAfter(a.now);
    final head = !a.isToday
        ? n.label
        : ongoing
            ? tr(zh: '正在进行 · ${n.label}', en: 'Now · ${n.label}')
            : tr(zh: '下一个 · ${n.label}', en: 'Next · ${n.label}');
    final big = !a.isToday
        ? clock(a.day, n.start.time)
        : ongoing
            ? tr(zh: '还剩 ${end.difference(a.now).inMinutes} 分钟', en: '${end.difference(a.now).inMinutes} min left')
            : inLabel(start.difference(a.now));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(head, style: sys(13, FontWeight.w400, color: c.muted)),
      const SizedBox(height: 2),
      Text.rich(TextSpan(children: [
        TextSpan(text: big, style: display(30, FontWeight.w600, color: c.ink, tabular: true)),
        TextSpan(
          text: ' · ${clock(a.day, ongoing ? n.end.time : n.start.time)}',
          style: display(16, FontWeight.w400, color: c.ink, tabular: true),
        ),
      ])),
    ]);
  }
}

/// "New Moon · <1% lit" and Moon details (rise/set are Pro).
class MoonLine extends StatelessWidget {
  const MoonLine({super.key, required this.a, required this.store});
  final Almanac a;
  final LocationStore store;

  Future<void> _details(BuildContext context) async {
    if (!store.pro) {
      await showPaywall(context, store, reason: tr(zh: '月升、月落和月亮方向是 Pro 功能。', en: 'Moonrise, moonset and the Moon’s direction are part of Pro.'));
      if (!store.pro || !context.mounted) return;
    }
    final c = DsColors.of(context);
    final t = a.moonTimes;
    String fmt(DateTime? x) => x == null ? '—' : clock(a.day, x);
    await dsSheet<void>(
      context,
      title: tr(zh: '月亮', en: 'Moon'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ScheduleRow(tr(zh: '月相', en: 'Phase'), '${phaseLabel(a.phase.name)} · ${litLabel(a.phase)}'),
        ScheduleRow(tr(zh: '月升', en: 'Moonrise'), fmt(t.rise)),
        ScheduleRow(tr(zh: '月落', en: 'Moonset'), fmt(t.set)),
        ScheduleRow(tr(zh: '现在的方向', en: 'Direction now'), '${a.moon.azimuth.round()}° · ${a.moon.altitude.toStringAsFixed(1)}°'),
        if (t.rise == null || t.set == null) ...[
          const SizedBox(height: 12),
          Text(
            tr(zh: '这一天月亮没有升起或落下的时刻（它整天都在地平线上方或下方），所以显示「—」。', en: 'On this day the Moon does not cross the horizon in one direction, so that time shows “—”.'),
            style: sys(13, FontWeight.w400, color: c.muted),
          ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Row(children: [
      Icon(Icons.dark_mode_outlined, size: 19, color: c.ink),
      const SizedBox(width: 8),
      Expanded(child: Text('${phaseLabel(a.phase.name)} · ${litLabel(a.phase)}', style: sys(14, FontWeight.w400, color: c.ink))),
      DsLink(
        label: tr(zh: '月亮详情', en: 'Moon details'),
        color: c.ink,
        trailingIcon: Icons.chevron_right,
        onPressed: () => _details(context),
      ),
    ]);
  }
}

class NoPlace extends StatelessWidget {
  const NoPlace({super.key, required this.onSpots, this.store});
  final VoidCallback onSpots;

  /// When given, a More button reaches Settings (restore, language, Pro)
  /// before any place exists.
  final LocationStore? store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (store != null)
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: tr(zh: '设置', en: 'Settings'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store!))),
              icon: Icon(Icons.more_horiz, color: c.muted),
            ),
          )
        else
          const SizedBox(height: 40),
        Text(tr(zh: '先选一个地方', en: 'Pick a place first'), style: display(28, FontWeight.w600, color: c.ink)),
        const SizedBox(height: 10),
        Text(
          tr(zh: '用当前位置，或输入机位的经纬度。光线全部在这台手机上计算。', en: 'Use your current location or enter a spot’s coordinates. The light is calculated on this phone.'),
          style: DsText.body(c).copyWith(color: c.muted),
        ),
        const SizedBox(height: 20),
        DsButton(label: tr(zh: '选择地点', en: 'Choose a place'), icon: Icons.location_on_outlined, onPressed: onSpots),
      ]),
    );
  }
}
