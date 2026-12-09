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
      appBar: DsTopBar(title: tr(zh: '太阳和月亮的方向', en: 'Sun & moon direction', zht: '太陽和月亮的方向', ja: '太陽と月の方角', ko: '해와 달의 방향', de: 'Sonne & Mond', fr: 'Soleil et lune', es: 'Sol y luna', pt: 'Sol e lua', it: 'Sole e luna')),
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
                      ? tr(zh: '太阳方位 ${sunAz.round()}°', en: 'Sun at ${sunAz.round()}°', zht: '太陽方位 ${sunAz.round()}°', ja: '太陽の方位 ${sunAz.round()}°', ko: '해 방위 ${sunAz.round()}°', de: 'Sonne bei ${sunAz.round()}°', fr: 'Soleil à ${sunAz.round()}°', es: 'Sol a ${sunAz.round()}°', pt: 'Sol a ${sunAz.round()}°', it: 'Sole a ${sunAz.round()}°')
                      : diff.abs() < 3
                          ? tr(zh: '正对太阳', en: 'Facing the sun', zht: '正對太陽', ja: '太陽の方を向いています', ko: '해를 마주 봄', de: 'Blick zur Sonne', fr: 'Face au soleil', es: 'De cara al sol', pt: 'De frente para o sol', it: 'Rivolto al sole')
                          : diff > 0
                              ? tr(zh: '向右转 ${diff.round()}°', en: 'Turn ${diff.round()}° right', zht: '向右轉 ${diff.round()}°', ja: '右へ ${diff.round()}°', ko: '오른쪽으로 ${diff.round()}°', de: '${diff.round()}° nach rechts', fr: 'Tournez de ${diff.round()}° à droite', es: 'Gira ${diff.round()}° a la derecha', pt: 'Vire ${diff.round()}° à direita', it: 'Gira di ${diff.round()}° a destra')
                              : tr(zh: '向左转 ${(-diff).round()}°', en: 'Turn ${(-diff).round()}° left', zht: '向左轉 ${(-diff).round()}°', ja: '左へ ${(-diff).round()}°', ko: '왼쪽으로 ${(-diff).round()}°', de: '${(-diff).round()}° nach links', fr: 'Tournez de ${(-diff).round()}° à gauche', es: 'Gira ${(-diff).round()}° a la izquierda', pt: 'Vire ${(-diff).round()}° à esquerda', it: 'Gira di ${(-diff).round()}° a sinistra');
                  final day = a.day;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      Text('${placeName(widget.store)} · ${tr(zh: '现在', en: 'Now', zht: '現在', ja: '現在', ko: '지금', de: 'Jetzt', fr: 'Maintenant', es: 'Ahora', pt: 'Agora', it: 'Ora')}, ${two(a.minute ~/ 60)}:${two(a.minute % 60)}',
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
                              ? tr(zh: '暂无指南针读数。iPhone 需要允许定位后才给出方位;没有磁力计的设备也会这样。', en: 'No compass reading yet. iPhone gives a bearing only after location access is allowed; devices without a magnetometer show this too.', zht: '暫無指南針讀數。iPhone 要允許定位後才提供方位；沒有磁力計的裝置也會這樣。', ja: 'まだ方位が取れていません。iPhone は位置情報を許可すると方位を出します。磁気センサーのない端末でもこう表示されます。', ko: '아직 나침반 값이 없습니다. iPhone은 위치 접근을 허용해야 방위를 알려 줍니다. 자력계가 없는 기기도 이렇게 표시됩니다.', de: 'Noch kein Kompasswert. Das iPhone liefert eine Richtung erst mit Standortzugriff; Geräte ohne Magnetometer zeigen das ebenfalls.', fr: 'Pas encore de cap. L’iPhone ne donne un cap qu’avec l’accès à la position ; les appareils sans magnétomètre affichent aussi ceci.', es: 'Aún no hay lectura de brújula. El iPhone solo da el rumbo con acceso a la ubicación; los dispositivos sin magnetómetro también muestran esto.', pt: 'Ainda sem leitura da bússola. O iPhone só informa a direção com acesso à localização; aparelhos sem magnetômetro também mostram isto.', it: 'Nessuna lettura della bussola. L’iPhone fornisce la direzione solo con l’accesso alla posizione; anche i dispositivi senza magnetometro mostrano questo.')
                              : tr(zh: '手机放平。手机朝向 ${heading.round()}°，太阳方位 ${sunAz.round()}°。', en: 'Keep the phone level. Phone bearing ${heading.round()}°, sun direction ${sunAz.round()}°.', zht: '手機放平。手機朝向 ${heading.round()}°，太陽方位 ${sunAz.round()}°。', ja: 'スマホを水平に。端末の向き ${heading.round()}°、太陽の方位 ${sunAz.round()}°。', ko: '휴대폰을 수평으로 드세요. 휴대폰 방위 ${heading.round()}°, 해 방위 ${sunAz.round()}°.', de: 'Telefon waagrecht halten. Telefon ${heading.round()}°, Sonne ${sunAz.round()}°.', fr: 'Tenez le téléphone à plat. Téléphone ${heading.round()}°, soleil ${sunAz.round()}°.', es: 'Mantén el teléfono plano. Teléfono ${heading.round()}°, sol ${sunAz.round()}°.', pt: 'Mantenha o celular nivelado. Celular ${heading.round()}°, sol ${sunAz.round()}°.', it: 'Tieni il telefono in piano. Telefono ${heading.round()}°, sole ${sunAz.round()}°.'),
                          textAlign: TextAlign.center,
                          style: sys(13, FontWeight.w400, color: c.muted),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _Body(tr(zh: '太阳现在', en: 'Sun now', zht: '太陽現在', ja: '現在の太陽', ko: '지금의 해', de: 'Sonne jetzt', fr: 'Soleil maintenant', es: 'Sol ahora', pt: 'Sol agora', it: 'Sole ora'), '${tr(zh: '高度', en: 'Altitude', zht: '高度', ja: '高度', ko: '고도', de: 'Höhe', fr: 'Hauteur', es: 'Altura', pt: 'Altura', it: 'Altezza')} ${dec(a.sun.altitude, 1)}°',
                          '${sunAz.round()}°', Icons.wb_sunny_outlined),
                      _Body(
                          tr(zh: '月亮现在', en: 'Moon now', zht: '月亮現在', ja: '現在の月', ko: '지금의 달', de: 'Mond jetzt', fr: 'Lune maintenant', es: 'Luna ahora', pt: 'Lua agora', it: 'Luna ora'),
                          '${tr(zh: '高度', en: 'Altitude', zht: '高度', ja: '高度', ko: '고도', de: 'Höhe', fr: 'Hauteur', es: 'Altura', pt: 'Altura', it: 'Altezza')} ${dec(a.moon.altitude, 1)}°${a.moon.altitude < 0 ? ' · ${tr(zh: '在地平线下', en: 'below horizon', zht: '在地平線下', ja: '地平線の下', ko: '지평선 아래', de: 'unter dem Horizont', fr: 'sous l’horizon', es: 'bajo el horizonte', pt: 'abaixo do horizonte', it: 'sotto l’orizzonte')}' : ''}',
                          '${a.moon.azimuth.round()}°',
                          Icons.dark_mode_outlined),
                      if (day.sunset.exists)
                        _Body(
                            tr(zh: '日落时的太阳', en: 'Sun at sunset', zht: '日落時的太陽', ja: '日の入りの太陽', ko: '일몰 때의 해', de: 'Sonne bei Sonnenuntergang', fr: 'Soleil au coucher', es: 'Sol en la puesta', pt: 'Sol no pôr do sol', it: 'Sole al tramonto'),
                            '${clock(day, day.sunset.time)} · ${tr(zh: '高度', en: 'altitude', zht: '高度', ja: '高度', ko: '고도', de: 'Höhe', fr: 'altitude', es: 'altura', pt: 'altura', it: 'altezza')} ${dec(SunAltitudes.sunrise, 1)}°',
                            '${day.sunset.azimuth!.round()}°',
                            Icons.wb_twilight_outlined),
                      const SizedBox(height: 16),
                      DsNote(
                        text: Platform.isAndroid
                            ? tr(
                                zh: '安卓手机的指南针指向磁北，方位可能和正北差几度（视所在地的磁偏角）。指南针不可用时，用上面的方位数字配合实体指南针。',
                                en: 'Android compasses point to magnetic north, which can differ from true north by a few degrees where you are. If the compass is unavailable, use the bearing values with a physical compass.', zht: 'Android 手機的指南針指向磁北，方位可能和正北差幾度（視所在地的磁偏角）。指南針無法使用時，用上面的方位數字配合實體指南針。', ja: 'Android のコンパスは磁北を指すため、場所によっては真北と数度ずれます。コンパスが使えないときは、上の方位を手持ちのコンパスと合わせてください。', ko: 'Android 나침반은 자북을 가리켜 지역에 따라 진북과 몇 도 차이가 날 수 있습니다. 나침반을 쓸 수 없으면 위의 방위 값을 실제 나침반과 함께 쓰세요.', de: 'Android-Kompasse zeigen nach magnetisch Nord, das je nach Ort einige Grad von geografisch Nord abweicht. Ohne Kompass nutze die Werte mit einem echten Kompass.', fr: 'Les boussoles Android indiquent le nord magnétique, qui peut différer de quelques degrés du nord géographique. Sans boussole, utilisez ces caps avec une vraie boussole.', es: 'Las brújulas de Android apuntan al norte magnético, que puede diferir unos grados del norte geográfico. Sin brújula, usa estos valores con una brújula física.', pt: 'As bússolas do Android apontam para o norte magnético, que pode diferir alguns graus do norte verdadeiro. Sem bússola, use estes valores com uma bússola física.', it: 'Le bussole Android puntano al nord magnetico, che può differire di alcuni gradi dal nord geografico. Senza bussola, usa questi valori con una bussola fisica.')
                            : tr(zh: '指南针不可用时，用上面的方位数字配合实体指南针。', en: 'If the compass is unavailable, use the bearing values with a physical compass.', zht: '指南針無法使用時，用上面的方位數字配合實體指南針。', ja: 'コンパスが使えないときは、上の方位を手持ちのコンパスと合わせてください。', ko: '나침반을 쓸 수 없으면 위의 방위 값을 실제 나침반과 함께 쓰세요.', de: 'Ohne Kompass nutze die Werte oben mit einem echten Kompass.', fr: 'Sans boussole, utilisez ces caps avec une vraie boussole.', es: 'Sin brújula, usa estos valores con una brújula física.', pt: 'Sem bússola, use estes valores com uma bússola física.', it: 'Senza bussola, usa questi valori con una bussola fisica.'),
                      ),
                      const SizedBox(height: 12),
                      DsButton(secondary: true, label: tr(zh: '回到今日', en: 'Back to today', zht: '回到今日', ja: '今日に戻る', ko: '오늘로 돌아가기', de: 'Zurück zu Heute', fr: 'Retour à aujourd’hui', es: 'Volver a hoy', pt: 'Voltar para hoje', it: 'Torna a oggi'), onPressed: () => Navigator.of(context).pop()),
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
