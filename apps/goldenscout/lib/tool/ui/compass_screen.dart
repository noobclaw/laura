import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../astro.dart';
import '../location_store.dart';
import '../sensors.dart';
import 'almanac.dart';
import 'dial.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Sun and Moon direction now, sunset direction, the phone's bearing and a
/// plain turn instruction. The rose turns with the measured heading; without
/// a compass the numbers stay and the page says how to use them.
class CompassScreen extends StatefulWidget {
  const CompassScreen({super.key, required this.store, required this.sensors});
  final LocationStore store;
  final SensorHub sensors;

  @override
  State<CompassScreen> createState() => _CompassScreenState();
}

class _CompassScreenState extends State<CompassScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.sensors.startCompass();
    // The sun moves about 0.25° a minute; someone waiting here for sunset
    // must not be steered by a bearing from when the page opened.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  Timer? _tick;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Live again after the app returns; no stale "turn 12° right" meanwhile.
    if (state == AppLifecycleState.resumed) {
      widget.sensors.startCompass();
    } else if (state == AppLifecycleState.paused) {
      widget.sensors.stopCompass();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.sensors.stopCompass();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final a = Almanac.of(widget.store);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '太阳和月亮的方向', en: 'Sun & moon direction')),
      body: SafeArea(
        top: false,
        child: a == null
            ? const SizedBox()
            : ListenableBuilder(
                listenable: widget.sensors,
                builder: (context, _) {
                  final heading = widget.sensors.heading;
                  final sunAz = a.sun.azimuth;
                  final diff = heading == null ? null : ((sunAz - heading + 540) % 360) - 180;
                  final turn = diff == null
                      ? tr(zh: '太阳方位 ${sunAz.round()}°', en: 'Sun at ${sunAz.round()}°')
                      : diff.abs() < 3
                          ? tr(zh: '正对太阳', en: 'Facing the sun')
                          : diff > 0
                              ? tr(zh: '向右转 ${diff.round()}°', en: 'Turn ${diff.round()}° right')
                              : tr(zh: '向左转 ${(-diff).round()}°', en: 'Turn ${(-diff).round()}° left');
                  final day = a.day;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      Text('${placeName(widget.store)} · ${tr(zh: '现在', en: 'Now')}, ${two(a.minute ~/ 60)}:${two(a.minute % 60)}',
                          style: sys(13, FontWeight.w400, color: c.muted)),
                      const SizedBox(height: 16),
                      Center(
                        child: Semantics(
                          label: turn,
                          excludeSemantics: true,
                          child: SizedBox(
                            width: 240,
                            height: 240,
                            child: CustomPaint(
                              painter: _RosePainter(
                                heading: heading ?? 0,
                                sunAz: sunAz,
                                moonAz: a.moon.azimuth,
                                setAz: day.sunset.azimuth,
                                ink: c.ink,
                                muted: c.muted,
                                line: c.line,
                                paper: c.paper,
                                live: heading != null,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(child: Text(turn, style: display(30, FontWeight.w600, color: c.ink))),
                      const SizedBox(height: 6),
                      Center(
                        child: Text(
                          heading == null
                              ? tr(zh: '暂无指南针读数。iPhone 需要允许定位后才给出方位;没有磁力计的设备也会这样。', en: 'No compass reading yet. iPhone gives a bearing only after location access is allowed; devices without a magnetometer show this too.')
                              : tr(zh: '手机放平。手机朝向 ${heading.round()}°，太阳方位 ${sunAz.round()}°。', en: 'Keep the phone level. Phone bearing ${heading.round()}°, sun direction ${sunAz.round()}°.'),
                          textAlign: TextAlign.center,
                          style: sys(13, FontWeight.w400, color: c.muted),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _Body(tr(zh: '太阳现在', en: 'Sun now'), tr(zh: '高度 ${a.sun.altitude.toStringAsFixed(1)}°', en: 'Altitude ${a.sun.altitude.toStringAsFixed(1)}°'),
                          '${sunAz.round()}°', Icons.wb_sunny_outlined),
                      _Body(
                          tr(zh: '月亮现在', en: 'Moon now'),
                          tr(zh: '高度 ${a.moon.altitude.toStringAsFixed(1)}°${a.moon.altitude < 0 ? ' · 在地平线下' : ''}',
                              en: 'Altitude ${a.moon.altitude.toStringAsFixed(1)}°${a.moon.altitude < 0 ? ' · below horizon' : ''}'),
                          '${a.moon.azimuth.round()}°',
                          Icons.dark_mode_outlined),
                      if (day.sunset.exists)
                        _Body(
                            tr(zh: '日落时的太阳', en: 'Sun at sunset'),
                            '${clock(day, day.sunset.time)} · ${tr(zh: '高度', en: 'altitude')} ${SunAltitudes.sunrise.toStringAsFixed(1)}°',
                            '${day.sunset.azimuth!.round()}°',
                            Icons.wb_twilight_outlined),
                      const SizedBox(height: 16),
                      DsNote(
                        text: Platform.isAndroid
                            ? tr(
                                zh: '安卓手机的指南针指向磁北，方位可能和正北差几度（视所在地的磁偏角）。指南针不可用时，用上面的方位数字配合实体指南针。',
                                en: 'Android compasses point to magnetic north, which can differ from true north by a few degrees where you are. If the compass is unavailable, use the bearing values with a physical compass.')
                            : tr(zh: '指南针不可用时，用上面的方位数字配合实体指南针。', en: 'If the compass is unavailable, use the bearing values with a physical compass.'),
                      ),
                      const SizedBox(height: 12),
                      DsButton(secondary: true, label: tr(zh: '回到今日', en: 'Back to today'), onPressed: () => Navigator.of(context).pop()),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.title, this.sub, this.value, this.icon);
  final String title, sub, value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: sys(15, FontWeight.w600, color: c.ink)),
            Text(sub, style: sys(12, FontWeight.w400, color: c.muted)),
          ]),
        ),
        Text(value, style: display(16, FontWeight.w500, color: c.ink, tabular: true)),
        const SizedBox(width: 8),
        Icon(icon, size: 18, color: c.ink),
      ]),
    );
  }
}

/// A rose that turns so the top is where the phone points. Sun = filled
/// disc, Moon = ring, sunset = dashed ray.
class _RosePainter extends CustomPainter {
  _RosePainter({
    required this.heading,
    required this.sunAz,
    required this.moonAz,
    required this.setAz,
    required this.ink,
    required this.muted,
    required this.line,
    required this.paper,
    required this.live,
  });

  final double heading, sunAz, moonAz;
  final double? setAz;
  final Color ink, muted, line, paper;
  final bool live;

  Offset _at(Offset c, double az, double r) {
    final a = (az - heading - 90) * math.pi / 180;
    return c + Offset(math.cos(a), math.sin(a)) * r;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    final tick = Paint()
      ..color = muted
      ..strokeWidth = 1;
    for (var d = 0; d < 360; d += 5) {
      final len = d % 90 == 0 ? 12.0 : d % 30 == 0 ? 8.0 : 4.0;
      canvas.drawLine(_at(c, d.toDouble(), r), _at(c, d.toDouble(), r - len), tick);
    }
    for (final (az, s) in [(0.0, 'N'), (90.0, 'E'), (180.0, 'S'), (270.0, 'W')]) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: sys(12, FontWeight.w600, color: muted)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, _at(c, az, r - 26) - Offset(tp.width / 2, tp.height / 2));
    }
    // Phone direction: a fixed line straight up.
    canvas.drawLine(c, c + Offset(0, -(r - 40)), Paint()
      ..color = live ? ink : line
      ..strokeWidth = 2);
    if (setAz != null) {
      final p = Paint()
        ..color = kGolden
        ..strokeWidth = 2;
      final end = _at(c, setAz!, r - 34);
      for (double t = 0; t < 1; t += .1) {
        canvas.drawLine(Offset.lerp(c, end, t)!, Offset.lerp(c, end, t + .05)!, p);
      }
    }
    final moon = _at(c, moonAz, r - 46);
    canvas.drawCircle(moon, 8, Paint()..color = paper);
    canvas.drawCircle(moon, 8, Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5);
    final sun = _at(c, sunAz, r - 46);
    canvas.drawLine(c, sun, Paint()
      ..color = ink
      ..strokeWidth = 1.5);
    canvas.drawCircle(sun, 13, Paint()..color = paper);
    canvas.drawCircle(sun, 13, Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    canvas.drawCircle(c, 4, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_RosePainter old) => old.heading != heading || old.sunAz != sunAz || old.live != live;
}
