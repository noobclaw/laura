import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../models.dart';
import '../sensors.dart';
import '../store.dart';
import '../ui_common.dart';
import 'dome.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'import_screen.dart';
import 'pass_screen.dart';
import 'paywall_screen.dart';
import 'settings_screen.dart';
import 'site_screen.dart';
import 'targets_screen.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _zhDays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Wed, 2 Sep · BST (UTC+1)".
String todayLine(DateTime d) {
  final off = d.timeZoneOffset;
  final sign = off.isNegative ? '−' : '+';
  final h = off.inHours.abs(), m = off.inMinutes.abs() % 60;
  final utc = 'UTC$sign$h${m == 0 ? '' : ':${two(m)}'}';
  return tr(
    zh: '${d.month}月${d.day}日 ${_zhDays[d.weekday - 1]} · ${d.timeZoneName}（$utc）',
    en: '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} · ${d.timeZoneName} ($utc)',
  );
}

/// "18m 40s", "5h 12m", "2d 4h".
String countdown(Duration d) {
  if (d.isNegative) return tr(zh: '正在过境', en: 'Now');
  if (d.inDays >= 1) return tr(zh: '${d.inDays} 天 ${d.inHours % 24} 小时', en: '${d.inDays}d ${d.inHours % 24}h');
  if (d.inHours >= 1) return tr(zh: '${d.inHours} 小时 ${d.inMinutes % 60} 分', en: '${d.inHours}h ${d.inMinutes % 60}m');
  return tr(zh: '${d.inMinutes} 分 ${d.inSeconds % 60} 秒', en: '${d.inMinutes}m ${two(d.inSeconds % 60)}s');
}

/// "7h ago" / "3 days old" for the orbital elements.
String epochAge(double days) {
  if (days < 1) return tr(zh: '${(days * 24).round()} 小时前', en: '${(days * 24).round()}h ago');
  return tr(zh: '${days.round()} 天前', en: '${days.round()} ${days.round() == 1 ? 'day' : 'days'} old');
}

/// How long the satellite is sunlit while above the horizon.
Duration sunlitFor(SatPass p) {
  final v = p.visibleSamples;
  if (v.length < 2) return Duration.zero;
  return v.last.time.difference(v.first.time);
}

String visibilityWord(SatPass p) => switch (p.visibility) {
      PassVisibility.visible => tr(zh: '可见', en: 'Visible'),
      PassVisibility.eclipsed => tr(zh: '在地影中', en: 'Not visible'),
      PassVisibility.daylight => tr(zh: '天太亮', en: 'Not visible'),
    };

/// Home: the next visible pass as a dome and a countdown, then what's coming.
class PassesScreen extends StatefulWidget {
  const PassesScreen({super.key, required this.store, required this.sensors});
  final OrbitStore store;
  final SensorHub sensors;

  @override
  State<PassesScreen> createState() => _PassesScreenState();
}

class _PassesScreenState extends State<PassesScreen> with WidgetsBindingObserver {
  Timer? _tick;

  OrbitStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && store.hasSite && store.forecastIsStale && !store.searching) {
      unawaited(store.refresh());
    }
  }

  void _push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
  void _openPass(SatPass p) {
    // Core action for the store-rating prompt: a pass looked up, counted at
    // most once a day so browsing several passes in one go is one use.
    noteCoreActionOncePerDay();
    _push(PassScreen(pass: p, store: store, sensors: widget.sensors));
  }

  Future<void> _share(SatPass? p) async {
    final site = store.site;
    final text = p == null
        ? tr(zh: '这几天头顶没有可见的过境。— Orbit', en: 'No visible passes overhead in the next few days. — Orbit')
        : tr(
            zh: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)} 起，${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}，最高 ${p.peakElevation.round()}°'
                '${site?.name == null ? '' : '（${site!.name}）'}。— Orbit',
            en: '${p.displayName} ${formatDayHeader(p.start)} at ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, ${p.peakElevation.round()}° peak'
                '${site?.name == null ? '' : ' (${site!.name})'}. — Orbit',
          );
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(text: text, sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        if (!store.loaded) return Scaffold(backgroundColor: c.bg);
        final next = store.nextPass;
        final now = DateTime.now();
        // Finished passes leave the list even before the next refresh.
        final rest = store.passes.where((p) => p != next && p.end.isAfter(now)).toList();
        return Scaffold(
          backgroundColor: c.bg,
          body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: store.refresh,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 28),
                children: [
                  _header(c, next),
                  if (store.searching) LinearProgressIndicator(minHeight: 2, color: c.accent, backgroundColor: c.line),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Text(todayLine(DateTime.now()), style: sys(12, FontWeight.w400, color: c.muted)),
                  ),
                  if (!store.hasSite)
                    _empty(c, tr(zh: '先设定观测点', en: 'Set where you watch from'),
                        tr(zh: '过境时刻取决于你站在哪里。设定观测点后，Orbit 在这台手机上算出接下来的过境。', en: 'Pass times depend on where you stand. Set your site and Orbit works out the passes on this phone.'),
                        tr(zh: '设定观测点', en: 'Set observing site'), () => _push(SiteScreen(store: store)))
                  else if (store.searching && store.passes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(children: [
                        CircularProgressIndicator(color: c.accent, strokeWidth: 2),
                        const SizedBox(height: 14),
                        Text(tr(zh: '正在推算轨道…', en: 'Propagating orbits…'), style: sys(14, FontWeight.w400, color: c.muted)),
                      ]),
                    )
                  else ...[
                    for (final msg in [?store.loadError, ?store.searchError])
                      Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: DsNote(icon: Icons.error_outline, text: msg)),
                    if (store.freshness == ElementFreshness.stale)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                        child: DsNote(
                          icon: Icons.update,
                          text: store.catalogAgeDays > 60
                              ? tr(zh: '轨道数据已经 ${store.catalogAgeDays.round()} 天,低轨卫星(如空间站)的过境时刻和路径可能明显偏离。请到「目标」里粘贴新的 TLE 更新。', en: 'Orbital data is ${store.catalogAgeDays.round()} days old. For low orbits such as the ISS, times and tracks can be far off. Paste fresh TLEs under Targets.')
                              : tr(zh: '轨道数据已超过 30 天，过境时刻可能偏差几分钟。到「目标」里粘贴新的 TLE 即可更新。', en: 'Orbital data is over 30 days old, so times may drift by minutes. Paste fresh TLEs under Targets.'),
                        ),
                      ),
                    if (next != null) _hero(c, next) else _quiet(c),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 12, 4),
                      child: Row(children: [
                        Expanded(child: Text(tr(zh: '接下来', en: 'Coming up'), style: display(19, FontWeight.w700, color: c.ink))),
                        DsLink(label: tr(zh: '目标', en: 'Targets'), trailingIcon: Icons.chevron_right, onPressed: () => _push(TargetsScreen(store: store))),
                      ]),
                    ),
                    for (final p in rest) _row(c, p),
                    if (store.passesTruncated && store.passes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                        child: Text(
                          tr(zh: '列表已满 ${store.passes.length} 条，只到 ${formatDayHeader(store.passes.last.start)}。缩短预报天数可以看得更全。', en: 'The list is capped at ${store.passes.length} entries, up to ${formatDayHeader(store.passes.last.start)}. Shorten the forecast window to see a complete range.'),
                          style: sys(12, FontWeight.w400, color: c.muted),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Text(tr(zh: '实线：被阳光照亮 · 虚线：在地球阴影里', en: 'Solid: sunlit · Dashed: in Earth’s shadow'), style: sys(11, FontWeight.w400, color: c.muted)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header(DsColors c, SatPass? next) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
        child: Row(children: [
          Expanded(
            child: Semantics(
              button: true,
              label: tr(zh: '切换观测点', en: 'Switch observing site'),
              child: InkWell(
                onTap: () => _push(SiteScreen(store: store)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Orbit', style: sys(11, FontWeight.w400, color: c.muted)),
                  Row(children: [
                    Flexible(
                      child: Text(siteName(store),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: display(18, FontWeight.w600, color: c.ink)),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.keyboard_arrow_down, size: 20, color: c.ink),
                  ]),
                ]),
              ),
            ),
          ),
          IconButton(
            tooltip: tr(zh: '分享', en: 'Share'),
            // Nothing true to share until passes for a site are computed.
            onPressed: store.hasSite && !store.searching ? () => _share(next) : null,
            icon: Icon(Icons.ios_share, color: c.ink, size: 22),
          ),
          IconButton(
            tooltip: tr(zh: '设置', en: 'Settings'),
            onPressed: () => _push(SettingsScreen(store: store)),
            icon: Icon(Icons.more_horiz, color: c.muted),
          ),
        ]),
      );

  Widget _hero(DsColors c, SatPass p) {
    final now = DateTime.now();
    final running = p.start.isBefore(now);
    final left = (running ? p.end : p.start).difference(now);
    final lit = sunlitFor(p);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(running ? tr(zh: '正在过境', en: 'Passing now') : p.visible ? tr(zh: '下一次可见过境', en: 'Next visible pass') : tr(zh: '下一次过境', en: 'Next pass'),
                style: display(28, FontWeight.w700, color: c.ink)),
          ),
          Tag(tr(zh: '轨道 ${epochAge(store.catalogAgeDays)}', en: 'Epoch ${epochAge(store.catalogAgeDays)}')),
        ]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(p.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(20, FontWeight.w400, color: c.ink))),
          Text(running ? tr(zh: '还剩 ${countdown(left)}', en: '${countdown(left)} left') : countdown(left),
              style: display(30, FontWeight.w400, color: c.ink, tabular: true)),
        ]),
        Center(
          child: Semantics(
            button: true,
            label: tr(zh: '打开过境详情', en: 'Open pass details'),
            child: GestureDetector(onTap: () => _openPass(p), child: SkyDome(pass: p, size: 200)),
          ),
        ),
        Row(children: [
          Expanded(
            child: Text('${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)} · ${p.peakElevation.round()}°',
                style: display(17, FontWeight.w500, color: c.ink)),
          ),
          if (p.brightestMagnitude != null) Tag(tr(zh: '约 ${formatMagnitude(p.brightestMagnitude)} 等', en: 'est. ${formatMagnitude(p.brightestMagnitude)} mag')),
        ]),
        const SizedBox(height: 4),
        Text(
          lit == Duration.zero
              ? tr(zh: '${formatClock(p.start)} 升起', en: 'Rises ${formatClock(p.start)}')
              : tr(zh: '${formatClock(p.start)} 升起 · 过境中被照亮 ${formatDuration(lit)}', en: 'Rises ${formatClock(p.start)} · sunlit for ${formatDuration(lit)} of the pass'),
          style: sys(13, FontWeight.w400, color: c.muted),
        ),
        const SizedBox(height: 14),
        DsButton(label: tr(zh: '打开过境与指向', en: 'Open pass & pointing'), icon: Icons.arrow_forward, onPressed: () => _openPass(p)),
      ]),
    );
  }

  Widget _quiet(DsColors c) => _empty(
        c,
        tr(zh: '这几天头顶很安静', en: 'A quiet few nights overhead'),
        tr(zh: '未来 ${store.windowDays} 天内，这里没有够亮、够高的可见过境。可以拉长预报天数，或在设置里包含看不见的过境。', en: 'No bright, high-enough visible passes here in the next ${store.windowDays} days. Widen the forecast window, or include passes you can’t see in Settings.'),
        store.pro ? tr(zh: '更新轨道数据', en: 'Update orbital data') : tr(zh: '了解 Pro：最长 10 天', en: 'See Pro: up to 10 days'),
        () => store.pro ? _push(ImportScreen(store: store)) : showPaywall(context, store),
      );

  Widget _empty(DsColors c, String title, String body, String action, VoidCallback onAction) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: display(26, FontWeight.w700, color: c.ink)),
          const SizedBox(height: 8),
          Text(body, style: DsText.body(c).copyWith(color: c.muted)),
          const SizedBox(height: 16),
          DsButton(secondary: true, label: action, onPressed: onAction),
        ]),
      );

  Widget _row(DsColors c, SatPass p) => Semantics(
        button: true,
        label: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)}, ${visibilityWord(p)}',
        excludeSemantics: true,
        child: InkWell(
          onTap: () => _openPass(p),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
            child: Row(children: [
              MiniArc(pass: p),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '${p.displayName} ', style: sys(15, FontWeight.w700, color: c.ink)),
                    TextSpan(
                      text: _dayPrefix(p.start) + formatClock(p.start),
                      style: display(15, FontWeight.w500, color: c.ink, tabular: true),
                    ),
                  ])),
                  const SizedBox(height: 2),
                  Text(tr(zh: '最高 ${p.peakElevation.round()}° · ${formatDuration(p.duration)}', en: '${p.peakElevation.round()}° peak · ${formatDuration(p.duration)}'),
                      style: sys(12, FontWeight.w400, color: c.muted)),
                ]),
              ),
              Text(visibilityWord(p), style: sys(12, FontWeight.w500, color: p.visible ? c.accent : c.muted)),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, size: 20, color: c.muted),
            ]),
          ),
        ),
      );

  String _dayPrefix(DateTime t) {
    final now = DateTime.now();
    final d = DateTime(t.year, t.month, t.day).difference(DateTime(now.year, now.month, now.day)).inDays;
    return d == 0 ? '' : '${formatDayHeader(t)} ';
  }
}

String siteName(OrbitStore store) {
  final s = store.site;
  if (s == null) return tr(zh: '还没有观测点', en: 'No site yet');
  return s.name?.isNotEmpty == true ? s.name! : '${s.latitude.toStringAsFixed(3)}, ${s.longitude.toStringAsFixed(3)}';
}

/// Small soft tag ("Epoch 7h ago", "Visible").
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
      child: Text(text, style: sys(11, FontWeight.w600, color: c.accent)),
    );
  }
}
