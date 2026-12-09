import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../models.dart';
import '../recording_screen.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';
import 'history_screen.dart';
import 'paywall_screen.dart';
import 'report_screen.dart';
import 'ridge.dart';
import 'settings_screen.dart';
import 'trends_screen.dart';

void openReport(BuildContext context, AutoSnoreStore store, SleepSession s) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReportScreen(session: s, store: store)));

void openTrends(BuildContext context, AutoSnoreStore store) {
  if (!store.pro) {
    showPaywall(context, store,
        reason: tr(zh: '跨夜趋势是 Pro 功能。', en: 'Night-to-night trends are part of Pro.'));
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrendsScreen(store: store)));
}

/// Home: last night's ridge, the three most recent nights and one primary
/// action — Start night recording.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});
  final AutoSnoreStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AutoSnoreStore get store => widget.store;

  /// A double tap used to open two recording screens, each grabbing the mic.
  bool _starting = false;

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      if (!store.briefingSeen) {
        final go = await dsSheet<bool>(
          context,
          title: tr(zh: '睡前三件事', en: 'Three things before you sleep'),
          builder: (ctx) => const _Briefing(),
        );
        if (go != true || !mounted) return;
        store.markBriefingSeen();
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordingScreen(store: store)));
    } finally {
      _starting = false;
    }
  }

  void _more() {
    final c = DsColors.of(context);
    dsSheet<void>(
      context,
      title: tr(zh: '更多', en: 'More'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        DsRow(
          title: tr(zh: '全部夜晚', en: 'Your nights'),
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () {
            Navigator.pop(ctx);
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => HistoryScreen(store: store)));
          },
        ),
        DsRow(
          title: tr(zh: '跨夜趋势', en: 'Night-to-night trends'),
          subtitle: store.pro ? null : 'Pro',
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () {
            Navigator.pop(ctx);
            openTrends(context, store);
          },
        ),
        DsRow(
          title: tr(zh: '设置', en: 'Settings'),
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () {
            Navigator.pop(ctx);
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store)));
          },
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            if (!store.loaded) return const SizedBox.shrink();
            if (store.recoveredOnLaunch) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                store.acknowledgeRecovery();
                dsToast(
                  context,
                  tr(
                    zh: '上次记录没有正常结束,已按最后一次保存的进度找回,标为「提前结束」。',
                    en: 'Last night did not end normally. It was restored from its last checkpoint and marked “ended early”.',
                  ),
                  long: true,
                );
              });
            }
            final last = store.sessions.isEmpty ? null : store.sessions.first;
            final recent = store.visibleSessions.take(3).toList();
            return Column(children: [
              SizedBox(
                height: 56,
                child: Row(children: [
                  const SizedBox(width: 24),
                  Expanded(child: Text(tr(zh: '鼾声记录', en: 'AutoSnore'), style: display(20, FontWeight.w400, color: c.ink))),
                  IconButton(
                    tooltip: tr(zh: '更多', en: 'More'),
                    onPressed: _more,
                    icon: Icon(Icons.more_horiz, color: c.muted),
                  ),
                  const SizedBox(width: 10),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 12),
                  children: [
                    Text(todayLine(DateTime.now()), style: sys(13, FontWeight.w400, color: c.muted)),
                    const SizedBox(height: 10),
                    Text(
                      last == null
                          ? tr(zh: '今晚开始第一夜。', en: 'Your first night starts here.')
                          : tr(zh: '昨晚的样子。', en: 'Last night’s pattern.'),
                      style: display(30, FontWeight.w600, height: 36, color: c.ink),
                    ),
                    const SizedBox(height: 24),
                    if (last != null) _LastNightCard(session: last, onOpen: () => openReport(context, store, last)) else _FirstNight(),
                    if (recent.isNotEmpty) ...[
                      const SizedBox(height: 30),
                      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                        Expanded(child: Text(tr(zh: '最近几晚', en: 'Recent nights'), style: display(20, FontWeight.w600, color: c.ink))),
                        DsLink(
                          label: tr(zh: '历史', en: 'History'),
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HistoryScreen(store: store))),
                        ),
                      ]),
                      const SizedBox(height: 4),
                      for (final s in recent) NightRow(session: s, onTap: () => openReport(context, store, s)),
                      const SizedBox(height: 16),
                      if (!store.pro)
                      Text(
                        tr(
                          zh: '免费版显示最近 ${AutoSnoreStore.freeSessionLimit} 晚。不保存任何音频。',
                          en: 'Free shows ${AutoSnoreStore.freeSessionLimit} nights. No audio is kept.',
                        ),
                        style: sys(12, FontWeight.w400, color: c.muted),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
                child: DsButton(
                  label: tr(zh: '开始记录今晚', en: 'Start night recording'),
                  icon: Icons.mic_none_rounded,
                  onPressed: _start,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: DsLink(
                  label: store.pro ? tr(zh: '查看趋势', en: 'See trends') : tr(zh: '查看趋势 · Pro', en: 'See trends · Pro'),
                  onPressed: () => openTrends(context, store),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _LastNightCard extends StatelessWidget {
  const _LastNightCard({required this.session, required this.onOpen});
  final SleepSession session;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr(zh: '昨晚', en: 'Last night'), style: display(19, FontWeight.w500, color: c.ink))),
          BandTag(session: session),
        ]),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 42),
          child: NightRidge(session: session, height: 80, labelSize: 9),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: Text(
              tr(
                zh: '${session.snoreCount} 次 · ${hm(session.listenedMs)}',
                en: '${eventsWord(session.snoreCount)} · ${hm(session.listenedMs)}',
              ),
              style: sys(14, FontWeight.w400, color: c.muted, tabular: true),
            ),
          ),
          DsLink(label: tr(zh: '打开报告', en: 'Open report'), trailingIcon: Icons.chevron_right, onPressed: onOpen),
        ]),
      ]),
    );
  }
}

/// "Mild · 18/100" pill.
class BandTag extends StatelessWidget {
  const BandTag({super.key, required this.session});
  final SleepSession session;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(999)),
      child: Text('${bandWord(session.band)} · ${session.score}/100',
          style: sys(12, FontWeight.w600, color: c.accent, tabular: true)),
    );
  }
}

class NightRow extends StatelessWidget {
  const NightRow({super.key, required this.session, required this.onTap});
  final SleepSession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [
          Expanded(
            flex: 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(nightRange(session), style: display(16, FontWeight.w400, color: c.ink))),
                if (session.endedEarly) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.timelapse, size: 15, color: c.muted, semanticLabel: tr(zh: '提前结束', en: 'Ended early')),
                ],
              ]),
              const SizedBox(height: 6),
              Text(nightSummary(session), style: sys(13, FontWeight.w400, color: c.muted, tabular: true)),
            ]),
          ),
          Expanded(
            flex: 3,
            child: Text(hm(session.listenedMs), style: sys(14, FontWeight.w400, color: c.muted, tabular: true)),
          ),
          Icon(Icons.chevron_right, color: c.ink, size: 22),
        ]),
      ),
    );
  }
}

class _FirstNight extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget step(IconData i, String t) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: 20, color: c.accent),
            const SizedBox(width: 12),
            Expanded(child: Text(t, style: sys(15, FontWeight.w400, height: 21, color: c.ink))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        step(Icons.bedtime_outlined, tr(zh: '睡前把手机放在床头、接上电源。', en: 'Put the phone by your bed and keep it charging.')),
        step(Icons.mic_none_rounded, tr(zh: '点「开始记录今晚」。响度在本机分析,不保存音频。', en: 'Tap Start night recording. Loudness is analysed on the phone; no audio is kept.')),
        step(Icons.wb_twilight, tr(zh: '早上这里会出现昨晚的鼾声图。', en: 'In the morning, last night’s pattern appears here.')),
      ]),
    );
  }
}

class _Briefing extends StatelessWidget {
  const _Briefing();

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final ios = Platform.isIOS;
    Widget item(IconData icon, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
              child: Icon(icon, color: c.accent, size: 21),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: display(16, FontWeight.w500, color: c.ink)),
                const SizedBox(height: 3),
                Text(body, style: sys(13, FontWeight.w400, height: 19, color: c.muted)),
              ]),
            ),
          ]),
        );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      item(Icons.power_outlined, tr(zh: '插上电', en: 'Plug it in'),
          tr(zh: '整夜收音会耗电,别让手机半夜关机。', en: 'Listening all night uses battery; don’t let the phone die at 3 am.')),
      item(
        ios ? Icons.lock_outline : Icons.brightness_low_outlined,
        ios ? tr(zh: '可以锁屏', en: 'You can lock the screen') : tr(zh: '屏幕会保持常亮', en: 'The screen stays on'),
        ios
            ? tr(zh: '记录在后台继续。屏幕朝下放在床头即可。', en: 'Recording continues in the background. Put the phone face down on the nightstand.')
            : tr(zh: '安卓不能后台录音,App 会让屏幕常亮。别按电源键锁屏(会结束记录),把亮度调到最低,屏幕朝下放。', en: 'Android can’t record in the background, so the screen stays awake. Don’t press the power button (that ends the night); turn brightness down and lay it face down.'),
      ),
      item(
        Icons.do_not_disturb_on_outlined,
        tr(zh: '打开勿扰', en: 'Turn on Do Not Disturb'),
        ios
            ? tr(zh: '来电会打断录音,通话结束后自动继续,中断时段会标出来。', en: 'A call interrupts listening; it resumes afterwards and the gap is shown in the report.')
            : tr(zh: '切到别的 App 或接电话会结束今晚的记录(已录部分保留)。', en: 'Switching apps or taking a call ends the night (what was recorded is kept).'),
      ),
      const SizedBox(height: 6),
      DsButton(label: tr(zh: '知道了,开始记录', en: 'Got it, start recording'), onPressed: () => Navigator.pop(context, true)),
    ]);
  }
}
