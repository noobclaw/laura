import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../models.dart';
import '../sensors.dart';
import '../store.dart';
import '../ui_common.dart';
import 'align_screen.dart';
import 'dome.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'passes_screen.dart';

const _monthsLong = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

String _direction(double az) {
  const en = ['north', 'northeast', 'east', 'southeast', 'south', 'southwest', 'west', 'northwest'];
  const zh = ['北方', '东北方', '东方', '东南方', '南方', '西南方', '西方', '西北方'];
  final i = (((az % 360) + 22.5) ~/ 45) % 8;
  return tr(zh: zh[i], en: en[i]);
}

/// Why this pass is or is not worth walking outside for.
String verdict(SatPass p) {
  final partial = p.visible && p.visibleSamples.length < p.track.where((s) => s.elevationDeg > 0).length;
  if (p.visible) {
    return partial
        ? tr(zh: '你这边天已经黑了。卫星中途飞进地球的影子；实线是看得见的那一段。', en: 'Observer in darkness. The satellite crosses into Earth’s shadow partway; the solid track is the visible segment.')
        : tr(zh: '整段都被太阳照着，而你这边天已经够黑：从升起看到落下。', en: 'Sunlit throughout while your own sky is dark: watchable from rise to set.');
  }
  return p.visibility == PassVisibility.daylight
      ? tr(zh: '卫星被太阳照着，但这时你这边天还亮，肉眼看不出来。用无线电或望远镜追踪仍有意义。', en: 'The satellite is sunlit, but your sky is still bright at this hour, so daylight drowns it out. Still useful for radio or a scope.')
      : tr(zh: '整段都在地球的影子里，再黑的天也看不见。在地平线上方不等于看得见。', en: 'It stays in Earth’s shadow for the whole pass, so no sky is dark enough to show it. Above the horizon is not the same as visible.');
}

class PassScreen extends StatelessWidget {
  const PassScreen({super.key, required this.pass, required this.store, required this.sensors});
  final SatPass pass;
  final OrbitStore store;
  final SensorHub sensors;

  int? _nowIndex() {
    final now = DateTime.now();
    if (now.isBefore(pass.start) || now.isAfter(pass.end)) return null;
    var best = 0;
    for (var i = 0; i < pass.track.length; i++) {
      if (pass.track[i].time.toLocal().isBefore(now)) best = i;
    }
    return best;
  }

  void _samples(BuildContext context) {
    final c = DsColors.of(context);
    dsSheet<void>(
      context,
      title: tr(zh: '逐点数据', en: 'Track samples'),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .6),
        child: ListView(shrinkWrap: true, children: [
          _row(c, tr(zh: '时刻', en: 'Time'), tr(zh: '方位', en: 'Az.'), tr(zh: '仰角', en: 'El.'), header: true),
          for (final s in pass.track)
            if (s.elevationDeg >= 0)
              _row(c, formatClock(s.time.toLocal(), seconds: true), '${s.azimuthDeg.round()}°', '${s.elevationDeg.round()}°${s.sunlit ? '' : ' ·'}'),
          const SizedBox(height: 8),
          Text(tr(zh: '「·」表示这一刻卫星在地球阴影里。', en: '“·” marks moments in Earth’s shadow.'), style: sys(12, FontWeight.w400, color: c.muted)),
        ]),
      ),
    );
  }

  Widget _row(DsColors c, String a, String b, String d, {bool header = false, String? first}) => Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [
          if (first != null) Expanded(flex: 3, child: Text(first, style: sys(13, header ? FontWeight.w400 : FontWeight.w600, color: header ? c.muted : c.ink))),
          Expanded(flex: 4, child: Text(a, textAlign: first == null ? TextAlign.left : TextAlign.right, style: header ? sys(12, FontWeight.w400, color: c.muted) : display(13, FontWeight.w500, color: c.ink, tabular: true))),
          Expanded(flex: 2, child: Text(b, textAlign: TextAlign.right, style: header ? sys(12, FontWeight.w400, color: c.muted) : display(13, FontWeight.w500, color: c.ink, tabular: true))),
          Expanded(flex: 2, child: Text(d, textAlign: TextAlign.right, style: header ? sys(12, FontWeight.w400, color: c.muted) : display(13, FontWeight.w500, color: c.ink, tabular: true))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final p = pass;
    final peakSample = p.track.isEmpty
        ? null
        : p.track.reduce((a, b) => a.elevationDeg >= b.elevationDeg ? a : b);
    final zone = DateTime.now().timeZoneName;
    final title = tr(zh: '${p.displayName} · ${p.start.month}月${p.start.day}日', en: '${p.displayName} · ${p.start.day} ${_monthsLong[p.start.month - 1]}');
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: title,
        trailing: IconButton(
          tooltip: tr(zh: '分享', en: 'Share'),
          onPressed: () => SharePlus.instance.share(ShareParams(
            text: tr(
              zh: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)} 起，${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}，最高 ${p.peakElevation.round()}°。— Orbit',
              en: '${p.displayName} ${formatDayHeader(p.start)} at ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, ${p.peakElevation.round()}° peak. — Orbit',
            ),
          )),
          icon: Icon(Icons.ios_share, color: c.ink),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                Row(children: [
                  Expanded(
                    child: Text(tr(zh: '看向${_direction(p.startAzimuth)}。', en: 'Look ${_direction(p.startAzimuth)}.'),
                        style: display(28, FontWeight.w700, color: c.ink)),
                  ),
                  Tag(visibilityWord(p)),
                ]),
                Center(child: SkyDome(pass: p, size: 250, nowIndex: _nowIndex())),
                const SizedBox(height: 10),
                _row(c, tr(zh: '时刻（$zone）', en: 'Time ($zone)'), tr(zh: '方位', en: 'Az.'), tr(zh: '仰角', en: 'El.'), header: true, first: tr(zh: '时刻', en: 'Moment')),
                _row(c, formatClock(p.start, seconds: true), '${p.startAzimuth.round()}°', '${(p.track.isEmpty ? 0 : p.track.first.elevationDeg).round()}°', first: tr(zh: '升起', en: 'Rise')),
                _row(c, formatClock(p.peak, seconds: true), '${p.peakAzimuth.round()}°', '${(peakSample?.elevationDeg ?? p.peakElevation).round()}°', first: tr(zh: '最高', en: 'Peak')),
                _row(c, formatClock(p.end, seconds: true), '${p.endAzimuth.round()}°', '${(p.track.isEmpty ? 0 : p.track.last.elevationDeg).round().clamp(0, 90)}°', first: tr(zh: '落下', en: 'Set')),
                const SizedBox(height: 16),
                DsNote(icon: p.visible ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined, text: verdict(p)),
                if (p.brightestMagnitude != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr(zh: '预计最亮约 ${formatMagnitude(p.brightestMagnitude)} 等，按公开的标准星等估算；雾霾和姿态会让它有出入。', en: 'Estimated peak ${formatMagnitude(p.brightestMagnitude)} mag, from published standard magnitudes; haze and attitude shift it either way.'),
                    style: sys(12, FontWeight.w400, color: c.muted),
                  ),
                ],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: Text(
                      tr(zh: '轨道历元 ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness)}', en: 'Orbital epoch ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness).toLowerCase()}'),
                      style: sys(12, FontWeight.w400, color: c.muted),
                    ),
                  ),
                  DsLink(label: tr(zh: '查看逐点数据', en: 'View samples'), onPressed: () => _samples(context)),
                ]),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: DsButton(
              label: tr(zh: '带我对准它', en: 'Point me to the pass'),
              icon: Icons.my_location,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AlignScreen(pass: p, store: store, sensors: sensors))),
            ),
          ),
        ]),
      ),
    );
  }
}
