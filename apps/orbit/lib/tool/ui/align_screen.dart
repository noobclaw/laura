import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../astro.dart';
import '../models.dart';
import '../sensors.dart';
import '../sgp4.dart';
import '../store.dart';
import '../ui_common.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'passes_screen.dart';

/// Pointing: the target's bearing and elevation, the phone's attitude, and a
/// plain instruction. Live guidance only while the pass is actually overhead;
/// before it, the rise point is shown and labelled as a preview.
class AlignScreen extends StatefulWidget {
  const AlignScreen({super.key, required this.pass, required this.store, required this.sensors});
  final SatPass pass;
  final OrbitStore store;
  final SensorHub sensors;

  @override
  State<AlignScreen> createState() => _AlignScreenState();
}

class _AlignScreenState extends State<AlignScreen> with WidgetsBindingObserver {
  Timer? _tick;
  Sgp4Satellite? _sat;
  SkyFix? _live;
  bool _held = false;

  /// A handheld magnetometer is not better than this, and an uncorrected
  /// declination can add degrees on top; a tighter lock would be theatre.
  static const double _tolerance = 12.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hold();
    for (final e in widget.store.catalog) {
      if (e.id == widget.pass.satId) {
        final s = Sgp4Satellite(e.tle);
        if (s.usable) _sat = s;
      }
    }
    _recompute();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) _recompute();
    });
  }

  void _hold() {
    if (_held) return;
    _held = true;
    widget.sensors.acquire();
  }

  void _release() {
    if (!_held) return;
    _held = false;
    widget.sensors.release();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The magnetometer has no business running in the background.
    if (state == AppLifecycleState.resumed) {
      _hold();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _release();
    }
  }

  void _recompute() {
    final sat = _sat, site = widget.store.site;
    if (sat == null || site == null) {
      setState(() {});
      return;
    }
    setState(() => _live = skyFix(
          sat: sat,
          timeUtc: DateTime.now().toUtc(),
          latDeg: site.latitude,
          lonDeg: site.longitude,
          altKm: site.altitudeKm,
          standardMagnitude: null,
        ));
  }

  @override
  void dispose() {
    _tick?.cancel();
    _release();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final pass = widget.pass;
    final now = DateTime.now();
    final finished = now.isAfter(pass.end);
    final inProgress = now.isAfter(pass.start) && !finished;
    final live = _live;
    // Only a magnetic heading needs the declination; iOS already reports true
    // north, and adding it there would double-correct.
    final declination = SensorHub.headingIsTrueNorth ? 0.0 : (widget.store.site?.magneticDeclinationDeg ?? 0.0);
    final targetAz = inProgress && live != null ? live.look.azimuthDeg : pass.startAzimuth;
    final targetEl = inProgress && live != null ? live.look.elevationDeg : 0.0;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '指向 · ${pass.displayName}', en: 'Pointing · ${pass.displayName}')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: widget.sensors,
          builder: (context, _) {
            final raw = widget.sensors.headingDeg;
            final heading = raw == null ? null : (raw + declination) % 360.0;
            final pitch = widget.sensors.pitchDeg;
            final azOff = heading == null ? null : bearingDelta(heading, targetAz);
            final elOff = pitch == null ? null : targetEl - pitch;
            final onTarget = !finished && azOff != null && elOff != null && azOff.abs() <= _tolerance && elOff.abs() <= _tolerance;
            final noSat = inProgress && _sat == null;
            final headline = finished
                ? tr(zh: '这次过境已经结束', en: 'This pass is over')
                : noSat
                    ? tr(zh: '这颗卫星已不在目录里', en: 'This satellite is no longer in the catalogue')
                : azOff == null || elOff == null
                    ? tr(zh: '面向 ${targetAz.round()}°，抬高 ${targetEl.round()}°', en: 'Face ${targetAz.round()}°, ${targetEl.round()}° up')
                    : onTarget
                        ? tr(zh: '对准了', en: 'Aligned')
                        : _instruction(azOff, elOff);
            final mode = finished
                ? tr(zh: '已结束', en: 'Finished')
                : noSat
                    ? tr(zh: '无法实时引导:更新轨道数据后再试', en: 'No live guidance: update the orbital data and try again')
                    : inProgress
                    ? tr(zh: '实时引导', en: 'Live guidance')
                    : tr(zh: '预览：升起点 ${formatClock(pass.start)}', en: 'Preview: rise point at ${formatClock(pass.start)}');
            return Column(children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(inProgress ? tr(zh: '目标 · 过境中', en: 'Target · during the pass') : tr(zh: '目标 · 升起的位置', en: 'Target · where it rises'),
                            style: sys(13, FontWeight.w400, color: c.muted)),
                      ),
                      Tag(mode),
                    ]),
                    const SizedBox(height: 12),
                    Center(
                      child: Semantics(
                        label: headline,
                        excludeSemantics: true,
                        child: SizedBox(
                          width: 250,
                          height: 250,
                          child: CustomPaint(
                            painter: _AimPainter(
                              azOff: azOff ?? 0,
                              elOff: elOff ?? 0,
                              live: azOff != null && elOff != null,
                              onTarget: onTarget,
                              c: c,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: Text(tr(zh: '让瞄准圈对上中心十字', en: 'Aim circle meets centre crosshair'), style: sys(12, FontWeight.w400, color: c.muted)),
                    ),
                    const SizedBox(height: 22),
                    Center(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (onTarget) ...[Icon(Icons.check_circle, color: c.accent, size: 26), const SizedBox(width: 8)],
                        Flexible(child: Text(headline, textAlign: TextAlign.center, style: display(30, FontWeight.w700, color: c.ink))),
                      ]),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: Text(
                        tr(zh: '目标方位 ${targetAz.round()}° · 仰角 ${targetEl.round()}°', en: 'Target bearing ${targetAz.round()}° · elevation ${targetEl.round()}°'),
                        style: sys(13, FontWeight.w400, color: c.muted, tabular: true),
                      ),
                    ),
                    if (heading != null || pitch != null)
                      Center(
                        child: Text(
                          tr(zh: '手机 ${heading?.round() ?? '—'}° · 倾斜 ${pitch?.round() ?? '—'}°', en: 'Phone ${heading?.round() ?? '—'}° · tilt ${pitch?.round() ?? '—'}°'),
                          style: sys(11, FontWeight.w400, color: c.muted, tabular: true),
                        ),
                      ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: c.paper,
                        borderRadius: BorderRadius.circular(DsRadius.card),
                        border: Border.all(color: c.line),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr(zh: '传感器帮不上忙时', en: 'When the sensors can’t help'), style: display(18, FontWeight.w700, color: c.ink)),
                        const SizedBox(height: 8),
                        Text(
                          tr(
                            zh: '用指南针面向 ${targetAz.round()}°（${compassPointOf(targetAz)}），再抬头约 ${targetEl.round()}°。方位数值一直可用。',
                            en: 'Face ${targetAz.round()}° (${compassPointOf(targetAz)}) with a compass, then look ${targetEl.round()}° above the horizon. The direction values remain available.',
                          ),
                          style: sys(14, FontWeight.w400, height: 20, color: c.muted),
                        ),
                        if (declination == 0 && !SensorHub.headingIsTrueNorth) ...[
                          const SizedBox(height: 8),
                          Text(
                            tr(zh: '观测点还没填磁偏角，手机读到的是磁北，可能偏几度。', en: 'No magnetic declination set for this site, so the phone reads magnetic north and may be a few degrees off.'),
                            style: sys(12, FontWeight.w400, color: c.muted),
                          ),
                        ],
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr(zh: '只有卫星真的在头顶时才显示实时标记，否则显示的是预览时刻。', en: 'Guidance only shows a current marker while the pass is actually overhead. Otherwise it shows a preview time, not “live”.'),
                      style: sys(11, FontWeight.w400, color: c.muted),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: DsButton(secondary: true, label: tr(zh: '回到过境', en: 'Return to pass'), onPressed: () => Navigator.of(context).pop()),
              ),
            ]);
          },
        ),
      ),
    );
  }

  String _instruction(double azOff, double elOff) {
    final parts = <String>[];
    final a = azOff.abs().round(), e = elOff.abs().round();
    if (a > 2) parts.add(azOff > 0 ? tr(zh: '右 $a°', en: '$a° right') : tr(zh: '左 $a°', en: '$a° left'));
    if (e > 2) parts.add(elOff > 0 ? tr(zh: '上 $e°', en: '$e° up') : tr(zh: '下 $e°', en: '$e° down'));
    return parts.isEmpty ? tr(zh: '稳住', en: 'Hold steady') : parts.join(' · ');
  }
}

/// Crosshair in the middle, the target as an arrow ring offset by how far
/// the phone is off (az left/right, el up/down).
class _AimPainter extends CustomPainter {
  _AimPainter({required this.azOff, required this.elOff, required this.live, required this.onTarget, required this.c});
  final double azOff, elOff;
  final bool live, onTarget;
  final DsColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final ctr = size.center(Offset.zero);
    final r = size.width / 2 - 8;
    final line = Paint()
      ..color = c.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(ctr, r, line);
    canvas.drawCircle(ctr, r * .5, line);
    canvas.drawLine(ctr + Offset(-r, 0), ctr + Offset(r, 0), line);
    canvas.drawLine(ctr + Offset(0, -r), ctr + Offset(0, r), line);
    // Where the target sits relative to the phone, clamped to the rim.
    var dx = azOff / 45 * r, dy = -elOff / 45 * r;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len > r - 14) {
      dx = dx / len * (r - 14);
      dy = dy / len * (r - 14);
    }
    final t = ctr + Offset(dx, dy);
    final accent = live ? c.accent : c.muted;
    if (len > 24) {
      final a = math.atan2(dy, dx);
      final tip = ctr + Offset(math.cos(a), math.sin(a)) * (r * .5 + 30);
      final tri = Path()
        ..moveTo(tip.dx + math.cos(a) * 12, tip.dy + math.sin(a) * 12)
        ..lineTo(tip.dx + math.cos(a + 2.4) * 10, tip.dy + math.sin(a + 2.4) * 10)
        ..lineTo(tip.dx + math.cos(a - 2.4) * 10, tip.dy + math.sin(a - 2.4) * 10)
        ..close();
      canvas.drawPath(tri, Paint()..color = c.ink);
    }
    canvas.drawCircle(t, 11, Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = onTarget ? 3 : 1.8);
    canvas.drawLine(t + const Offset(-5, 0), t + const Offset(5, 0), Paint()
      ..color = accent
      ..strokeWidth = 1.5);
    canvas.drawLine(t + const Offset(0, -5), t + const Offset(0, 5), Paint()
      ..color = accent
      ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(_AimPainter old) => old.azOff != azOff || old.elOff != elOff || old.onTarget != onTarget || old.live != live;
}
