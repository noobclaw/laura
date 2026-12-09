import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../export.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';
import 'paywall_screen.dart';
import 'ridge.dart';

/// Morning report for one night. Score is a relative snore score (lower is
/// quieter), never a sleep-quality percentage; gaps and early ends are said.
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key, required this.session, required this.store});
  final SleepSession session;
  final AutoSnoreStore store;

  Future<void> _csv(BuildContext context) async {
    if (!store.pro) {
      await showPaywall(context, store, reason: tr(zh: 'CSV 导出是 Pro 功能。', en: 'CSV export is part of Pro.'));
      if (!store.pro) return;
    }
    final ok = await shareSessionCsv(session);
    if (!ok && context.mounted) {
      dsToast(context, tr(zh: '导出失败,请重试。', en: 'Export failed. Please try again.'), long: true);
    }
  }

  void _delete(BuildContext context) async {
    final c = DsColors.of(context);
    final yes = await dsSheet<bool>(
      context,
      title: tr(zh: '删除这一晚?', en: 'Delete this night?'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr(zh: '报告和事件列表都会删除。可以立即撤销。', en: 'The report and its event list are removed. You can undo right after.'),
            style: sys(15, FontWeight.w400, height: 21, color: c.muted)),
        const SizedBox(height: 20),
        DsButton(label: tr(zh: '删除', en: 'Delete'), danger: true, secondary: true, onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 10),
        DsButton(label: tr(zh: '保留', en: 'Keep'), onPressed: () => Navigator.pop(ctx, false)),
      ]),
    );
    if (yes != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    store.deleteSession(session.id);
    Navigator.of(context).pop();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      duration: const Duration(seconds: 8),
      content: Text(tr(zh: '已删除这一晚', en: 'Night deleted'), style: sys(14, FontWeight.w500, color: c.bg)),
      action: SnackBarAction(label: tr(zh: '撤销', en: 'Undo'), textColor: c.soft, onPressed: () => store.addSession(session)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final s = session;
    final loud = s.loudest;
    Widget row(String k, String v) => Container(
          constraints: const BoxConstraints(minHeight: 50),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            Expanded(child: Text(k, style: display(15, FontWeight.w500, color: c.ink))),
            Text(v, style: sys(15, FontWeight.w400, color: c.ink, tabular: true)),
          ]),
        );
    final byLoudness = [...s.events]..sort((a, b) => b.peakDb.compareTo(a.peakDb));
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: '晨间报告', en: 'Morning report'),
        trailing: IconButton(
          tooltip: tr(zh: '分享报告', en: 'Share report'),
          onPressed: () => showShareSheet(context, s),
          icon: Icon(Icons.ios_share, color: c.ink, size: 22),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
              children: [
                Text(windowLine(s), style: sys(13, FontWeight.w400, color: c.muted, tabular: true)),
                if (s.endedEarly) ...[
                  const SizedBox(height: 12),
                  DsNote(
                    icon: Icons.timelapse,
                    text: Platform.isIOS
                        ? tr(zh: '这一晚没有正常结束(App 被关闭或手机重启),报告只覆盖到最后一次保存。', en: 'This night did not end normally (the app was closed or the phone restarted). The report covers up to the last checkpoint.')
                        : tr(zh: '记录提前结束了(App 离开了前台),报告只覆盖到那一刻。', en: 'Recording ended early (the app left the foreground). The report covers up to that moment.'),
                  ),
                ],
                // Any booked gap is a real one (the watchdog only books
                // stalls of 5 s or more): say so, even for a short call.
                if (s.interruptedMs > 0) ...[
                  const SizedBox(height: 12),
                  DsNote(
                    icon: Icons.mic_off_outlined,
                    text: tr(
                      zh: '有 ${hm(s.interruptedMs)} 麦克风没有收到声音(来电或系统打断)。次数、占比和评分只按实际收音的时间计算;中断发生在哪一段没有记录,图上无法标出。',
                      en: 'The microphone heard nothing for ${hm(s.interruptedMs)} (a call or the system interrupted it). Counts, share and score use listened time only; when the gap happened is not recorded, so the chart cannot mark it.',
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  ScoreRing(score: s.score, size: 120),
                  const SizedBox(width: 26),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(bandWord(s.band), style: display(30, FontWeight.w600, color: c.ink)),
                      const SizedBox(height: 8),
                      Text(tr(zh: '鼾声评分 / 100', en: 'Snore score / 100'), style: sys(13, FontWeight.w400, color: c.muted)),
                      const SizedBox(height: 3),
                      Text(tr(zh: '越低越安静。', en: 'Lower means quieter.'), style: sys(13, FontWeight.w400, color: c.muted)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                row(tr(zh: '实际收音时长', en: 'Time listened'), hm(s.listenedMs)),
                row(tr(zh: '鼾声次数 / 指数', en: 'Snore events / index'),
                    tr(zh: '${s.snoreCount} / 每小时 ${s.snoreIndexPerHour.toStringAsFixed(1)}', en: '${s.snoreCount} / ${s.snoreIndexPerHour.toStringAsFixed(1)} per h')),
                row(tr(zh: '打鼾时长', en: 'Time snoring'), '${hm(s.totalSnoreMs)} · ${s.snorePercent.toStringAsFixed(1)}%'),
                row(tr(zh: '最响时刻', en: 'Loudest moment'), loud == null ? '—' : '${clock(loud.startMs)} · ${dbfs(loud.peakDb)}'),
                const SizedBox(height: 26),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Expanded(child: Text(tr(zh: '整夜', en: 'Through the night'), style: display(20, FontWeight.w600, color: c.ink))),
                  Text(tr(zh: '实际收音 ${hm(s.listenedMs)}', en: '${hm(s.listenedMs)} listened'), style: sys(11, FontWeight.w400, color: c.muted)),
                ]),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: NightRidge(session: s, height: 98, labelSize: 10),
                ),
                if (s.snoreCount >= 2) ...[
                  const SizedBox(height: 16),
                  _Rhythm(session: s),
                ],
                const SizedBox(height: 26),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Expanded(child: Text(tr(zh: '检测到的事件', en: 'Detected events'), style: display(20, FontWeight.w600, color: c.ink))),
                  if (s.events.isNotEmpty)
                    DsLink(
                      label: tr(zh: '${s.snoreCount} 次', en: '${s.snoreCount} events'),
                      trailingIcon: Icons.chevron_right,
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventsScreen(session: s))),
                    ),
                ]),
                const SizedBox(height: 6),
                if (s.events.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(tr(zh: '没有记录到明显的鼾声。安静的一夜。', en: 'No clear snoring was detected. A quiet night.'),
                        style: sys(15, FontWeight.w400, color: c.muted)),
                  )
                else
                  for (final e in byLoudness.take(3)) EventLine(event: e),
                const SizedBox(height: 18),
                Center(
                  child: DsLink(
                    label: tr(zh: '删除这一晚', en: 'Delete this night'),
                    icon: Icons.delete_outline,
                    color: c.danger,
                    onPressed: () => _delete(context),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
            child: Row(children: [
              Expanded(child: DsButton(label: tr(zh: '分享报告', en: 'Share report'), icon: Icons.ios_share, onPressed: () => showShareSheet(context, s))),
              const SizedBox(width: 12),
              Expanded(child: DsButton(label: tr(zh: '导出 CSV', en: 'Export CSV'), icon: Icons.download_outlined, secondary: true, onPressed: () => _csv(context))),
            ]),
          ),
        ]),
      ),
    );
  }
}

class EventLine extends StatelessWidget {
  const EventLine({super.key, required this.event});
  final SnoreEvent event;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final st = sys(14, FontWeight.w400, color: c.ink, tabular: true);
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Row(children: [
        Expanded(child: Text(clock(event.startMs), style: st)),
        Expanded(child: Text(eventLength(event.durationMs), style: st, textAlign: TextAlign.center)),
        Expanded(child: Text(dbfs(event.peakDb), style: st, textAlign: TextAlign.right)),
      ]),
    );
  }
}

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key, required this.session});
  final SleepSession session;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '检测到的事件', en: 'Detected events')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Text(tr(zh: '按时间排序 · 峰值为设备相对 dBFS', en: 'In time order · peaks are device-relative dBFS'), style: sys(13, FontWeight.w400, color: c.muted)),
            const SizedBox(height: 8),
            for (final e in session.events) EventLine(event: e),
          ],
        ),
      ),
    );
  }
}

class _Rhythm extends StatelessWidget {
  const _Rhythm({required this.session});
  final SleepSession session;

  @override
  Widget build(BuildContext context) {
    final r = session.rhythmicCount, n = session.snoreCount;
    final rhythmic = r / n >= 0.5;
    return DsNote(
      icon: rhythmic ? Icons.graphic_eq : Icons.scatter_plot_outlined,
      text: rhythmic
          ? tr(zh: '声音成规律节奏,更像持续打鼾($n 次中 $r 次成节律)。', en: 'Sounds came in a steady rhythm, more like sustained snoring ($r of $n in rhythm).')
          : tr(zh: '声音比较零散,更像偶发的环境声($n 次中 $r 次成节律)。', en: 'Sounds were scattered, more like occasional room noise ($r of $n in rhythm).'),
    );
  }
}

/// Score ring: a soft track with the score's share drawn in accent.
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, this.size = 120});
  final int score;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Semantics(
      label: tr(zh: '鼾声评分 $score / 100', en: 'Snore score $score out of 100'),
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(score / 100, c.accent, c.soft),
          child: Center(child: ExcludeSemantics(child: Text('$score', style: display(size * .3, FontWeight.w500, color: c.ink, tabular: true)))),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.ink, this.track);
  final double v;
  final Color ink, track;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * .085;
    final r = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()..color = track..style = PaintingStyle.stroke..strokeWidth = w);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v.clamp(0.0, 1.0), false,
        Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = w..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.v != v || old.ink != ink;
}

// ---------------------------------------------------------------- share image

/// Share sheet: a 1080×1350 image. Date and exact times are hidden unless the
/// user turns them on; the user chooses which metrics go on the card.
Future<void> showShareSheet(BuildContext context, SleepSession s) {
  return dsSheet<void>(context, title: tr(zh: '分享报告', en: 'Share report'), builder: (ctx) => _ShareBody(session: s));
}

class _ShareBody extends StatefulWidget {
  const _ShareBody({required this.session});
  final SleepSession session;

  @override
  State<_ShareBody> createState() => _ShareBodyState();
}

class _ShareBodyState extends State<_ShareBody> {
  final _key = GlobalKey();
  bool date = false, score = true, events = true, busy = false;

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1080 / 360);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/autosnore-night.png');
      await f.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
      await shareFiles(ShareParams(files: [XFile(f.path, mimeType: 'image/png')]));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) dsToast(context, tr(zh: '分享失败,请重试。', en: 'Could not share. Please try again.'), long: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget toggle(String t, bool v, ValueChanged<bool> on) => SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(t, style: sys(15, FontWeight.w400, color: c.ink)),
          value: v,
          onChanged: (x) => setState(() => on(x)),
        );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: SizedBox(
          width: 180,
          height: 225,
          child: FittedBox(
            child: RepaintBoundary(
              key: _key,
              child: ShareCard(session: widget.session, showDate: date, showScore: score, showEvents: events),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      toggle(tr(zh: '显示日期和时间', en: 'Show date and times'), date, (x) => date = x),
      toggle(tr(zh: '显示评分', en: 'Show score'), score, (x) => score = x),
      toggle(tr(zh: '显示事件次数', en: 'Show event count'), events, (x) => events = x),
      const SizedBox(height: 12),
      DsButton(label: tr(zh: '分享图片', en: 'Share image'), icon: Icons.ios_share, onPressed: busy ? null : _share),
    ]);
  }
}

/// The 360×450 card, captured at 3× → 1080×1350. Always the light palette.
class ShareCard extends StatelessWidget {
  const ShareCard({super.key, required this.session, this.showDate = false, this.showScore = true, this.showEvents = true});
  final SleepSession session;
  final bool showDate, showScore, showEvents;

  @override
  Widget build(BuildContext context) {
    const c = DsColors.light;
    final s = session;
    return Theme(
      data: Theme.of(context).copyWith(extensions: const [DsColors.light]),
      child: Container(
        width: 360,
        height: 450,
        color: c.bg,
        padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(zh: '鼾声记录', en: 'AutoSnore'), style: display(16, FontWeight.w400, color: c.muted)),
          const SizedBox(height: 14),
          Text(showDate ? windowLine(s) : tr(zh: '一夜的样子', en: 'One night’s pattern'),
              style: display(22, FontWeight.w600, color: c.ink)),
          const Spacer(),
          NightRidge(session: s, height: 110, showAxis: showDate, showLoudest: showDate, labelSize: 9),
          const Spacer(),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (showScore) ...[
              Text('${s.score}', style: display(48, FontWeight.w600, height: 50, color: c.ink, tabular: true)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${bandWord(s.band)}\n${tr(zh: '鼾声评分 / 100', en: 'snore score / 100')}', style: sys(12, FontWeight.w400, height: 16, color: c.muted)),
              ),
            ],
            const Spacer(),
            if (showEvents)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(tr(zh: '${s.snoreCount} 次事件', en: '${s.snoreCount} events'), style: sys(14, FontWeight.w600, color: c.accent)),
              ),
          ]),
          const SizedBox(height: 14),
          Text(tr(zh: '在本机分析 · 不保存音频', en: 'Analysed on the phone · no audio kept'), style: sys(10, FontWeight.w400, color: c.muted)),
        ]),
      ),
    );
  }
}
