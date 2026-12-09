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
      appBar: DsTopBar(title: tr(zh: '指向 · ${pass.displayName}', en: 'Pointing · ${pass.displayName}', zht: '指向 · ${pass.displayName}', ja: '方向合わせ · ${pass.displayName}', ko: '방향 맞추기 · ${pass.displayName}', de: 'Ausrichten · ${pass.displayName}', fr: 'Viser · ${pass.displayName}', es: 'Apuntar · ${pass.displayName}', pt: 'Apontar · ${pass.displayName}', it: 'Puntamento · ${pass.displayName}')),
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
                ? tr(zh: '这次过境已经结束', en: 'This pass is over', zht: '這次過境已經結束', ja: 'この通過は終わりました', ko: '이번 통과는 끝났습니다', de: 'Dieser Überflug ist vorbei', fr: 'Ce passage est terminé', es: 'Este paso ya terminó', pt: 'Esta passagem já terminou', it: 'Questo passaggio è terminato')
                : noSat
                    ? tr(zh: '这颗卫星已不在目录里', en: 'This satellite is no longer in the catalogue', zht: '這顆衛星已不在目錄中', ja: 'この衛星はカタログにありません', ko: '이 위성은 더 이상 목록에 없습니다', de: 'Dieser Satellit ist nicht mehr im Katalog', fr: 'Ce satellite n’est plus dans le catalogue', es: 'Este satélite ya no está en el catálogo', pt: 'Este satélite não está mais no catálogo', it: 'Questo satellite non è più nel catalogo')
                : azOff == null || elOff == null
                    ? tr(zh: '面向 ${targetAz.round()}°，抬高 ${targetEl.round()}°', en: 'Face ${targetAz.round()}°, ${targetEl.round()}° up', zht: '面向 ${targetAz.round()}°，抬高 ${targetEl.round()}°', ja: '${targetAz.round()}° を向き、${targetEl.round()}° 見上げる', ko: '${targetAz.round()}° 방향, ${targetEl.round()}° 위로', de: 'Richtung ${targetAz.round()}°, ${targetEl.round()}° hoch', fr: 'Visez ${targetAz.round()}°, ${targetEl.round()}° de haut', es: 'Mira a ${targetAz.round()}°, ${targetEl.round()}° hacia arriba', pt: 'Vire para ${targetAz.round()}°, ${targetEl.round()}° para cima', it: 'Girati a ${targetAz.round()}°, ${targetEl.round()}° in alto')
                    : onTarget
                        ? tr(zh: '对准了', en: 'Aligned', zht: '對準了', ja: '合いました', ko: '맞췄습니다', de: 'Ausgerichtet', fr: 'Aligné', es: 'Alineado', pt: 'Alinhado', it: 'Allineato')
                        : _instruction(azOff, elOff);
            final mode = finished
                ? tr(zh: '已结束', en: 'Finished', zht: '已結束', ja: '終了', ko: '종료', de: 'Beendet', fr: 'Terminé', es: 'Terminado', pt: 'Encerrado', it: 'Terminato')
                : noSat
                    ? tr(zh: '无法实时引导:更新轨道数据后再试', en: 'No live guidance: update the orbital data and try again', zht: '無法即時引導：更新軌道資料後再試', ja: 'ライブ案内なし:軌道データを更新して再試行してください', ko: '실시간 안내 불가: 궤도 데이터를 갱신한 뒤 다시 시도하세요', de: 'Keine Live-Führung: Bahndaten aktualisieren und erneut versuchen', fr: 'Pas de guidage en direct : mettez à jour les données orbitales et réessayez', es: 'Sin guía en directo: actualiza los datos orbitales e inténtalo de nuevo', pt: 'Sem guia ao vivo: atualize os dados orbitais e tente de novo', it: 'Nessuna guida dal vivo: aggiorna i dati orbitali e riprova')
                    : inProgress
                    ? tr(zh: '实时引导', en: 'Live guidance', zht: '即時引導', ja: 'ライブ案内', ko: '실시간 안내', de: 'Live-Führung', fr: 'Guidage en direct', es: 'Guía en directo', pt: 'Guia ao vivo', it: 'Guida dal vivo')
                    : tr(zh: '预览：升起点 ${formatClock(pass.start)}', en: 'Preview: rise point at ${formatClock(pass.start)}', zht: '預覽：升起點 ${formatClock(pass.start)}', ja: 'プレビュー:出現 ${formatClock(pass.start)}', ko: '미리보기: 떠오르는 지점 ${formatClock(pass.start)}', de: 'Vorschau: Aufgang ${formatClock(pass.start)}', fr: 'Aperçu : lever à ${formatClock(pass.start)}', es: 'Vista previa: salida a las ${formatClock(pass.start)}', pt: 'Prévia: nascer às ${formatClock(pass.start)}', it: 'Anteprima: sorge alle ${formatClock(pass.start)}');
            return Column(children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(inProgress ? tr(zh: '目标 · 过境中', en: 'Target · during the pass', zht: '目標 · 過境中', ja: '目標 · 通過中', ko: '목표 · 통과 중', de: 'Ziel · während des Überflugs', fr: 'Cible · pendant le passage', es: 'Objetivo · durante el paso', pt: 'Alvo · durante a passagem', it: 'Obiettivo · durante il passaggio') : tr(zh: '目标 · 升起的位置', en: 'Target · where it rises', zht: '目標 · 升起的位置', ja: '目標 · 出現する位置', ko: '목표 · 떠오르는 위치', de: 'Ziel · Aufgangspunkt', fr: 'Cible · point de lever', es: 'Objetivo · punto de salida', pt: 'Alvo · ponto de nascer', it: 'Obiettivo · punto in cui sorge'),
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
                      child: Text(tr(zh: '让瞄准圈对上中心十字', en: 'Aim circle meets centre crosshair', zht: '讓瞄準圈對上中心十字', ja: '照準の円を中央の十字に重ねる', ko: '조준 원을 가운데 십자에 맞추세요', de: 'Zielkreis auf das Fadenkreuz bringen', fr: 'Amenez le cercle sur la croix centrale', es: 'Lleva el círculo a la cruz central', pt: 'Leve o círculo até a cruz central', it: 'Porta il cerchio sul mirino centrale'), style: sys(12, FontWeight.w400, color: c.muted)),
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
                        tr(zh: '目标方位 ${targetAz.round()}° · 仰角 ${targetEl.round()}°', en: 'Target bearing ${targetAz.round()}° · elevation ${targetEl.round()}°', zht: '目標方位 ${targetAz.round()}° · 仰角 ${targetEl.round()}°', ja: '目標の方位 ${targetAz.round()}° · 高度 ${targetEl.round()}°', ko: '목표 방위 ${targetAz.round()}° · 고도 ${targetEl.round()}°', de: 'Ziel: Azimut ${targetAz.round()}° · Höhe ${targetEl.round()}°', fr: 'Cible : azimut ${targetAz.round()}° · hauteur ${targetEl.round()}°', es: 'Objetivo: rumbo ${targetAz.round()}° · altura ${targetEl.round()}°', pt: 'Alvo: rumo ${targetAz.round()}° · altura ${targetEl.round()}°', it: 'Obiettivo: azimut ${targetAz.round()}° · altezza ${targetEl.round()}°'),
                        style: sys(13, FontWeight.w400, color: c.muted, tabular: true),
                      ),
                    ),
                    if (heading != null || pitch != null)
                      Center(
                        child: Text(
                          tr(zh: '手机 ${heading?.round() ?? '—'}° · 倾斜 ${pitch?.round() ?? '—'}°', en: 'Phone ${heading?.round() ?? '—'}° · tilt ${pitch?.round() ?? '—'}°', zht: '手機 ${heading?.round() ?? '—'}° · 傾斜 ${pitch?.round() ?? '—'}°', ja: 'スマホ ${heading?.round() ?? '—'}° · 傾き ${pitch?.round() ?? '—'}°', ko: '휴대폰 ${heading?.round() ?? '—'}° · 기울기 ${pitch?.round() ?? '—'}°', de: 'Telefon ${heading?.round() ?? '—'}° · Neigung ${pitch?.round() ?? '—'}°', fr: 'Téléphone ${heading?.round() ?? '—'}° · inclinaison ${pitch?.round() ?? '—'}°', es: 'Teléfono ${heading?.round() ?? '—'}° · inclinación ${pitch?.round() ?? '—'}°', pt: 'Celular ${heading?.round() ?? '—'}° · inclinação ${pitch?.round() ?? '—'}°', it: 'Telefono ${heading?.round() ?? '—'}° · inclinazione ${pitch?.round() ?? '—'}°'),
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
                        Text(tr(zh: '传感器帮不上忙时', en: 'When the sensors can’t help', zht: '感測器幫不上忙時', ja: 'センサーが使えないとき', ko: '센서를 쓸 수 없을 때', de: 'Wenn die Sensoren nicht helfen', fr: 'Si les capteurs ne suffisent pas', es: 'Si los sensores no ayudan', pt: 'Quando os sensores não ajudam', it: 'Se i sensori non aiutano'), style: display(18, FontWeight.w700, color: c.ink)),
                        const SizedBox(height: 8),
                        Text(
                          tr(
                            zh: '用指南针面向 ${targetAz.round()}°（${compassPointOf(targetAz)}），再抬头约 ${targetEl.round()}°。方位数值一直可用。',
                            en: 'Face ${targetAz.round()}° (${compassPointOf(targetAz)}) with a compass, then look ${targetEl.round()}° above the horizon. The direction values remain available.', zht: '用指南針面向 ${targetAz.round()}°(${compassPointOf(targetAz)})，再抬頭約 ${targetEl.round()}°。方位數值一直可用。', ja: '方位磁針で ${targetAz.round()}°(${compassPointOf(targetAz)})を向き、地平線から ${targetEl.round()}° 見上げてください。数値はいつでも確認できます。', ko: '나침반으로 ${targetAz.round()}°(${compassPointOf(targetAz)})를 향한 뒤 지평선에서 ${targetEl.round()}° 위를 보세요. 방위 수치는 언제든 볼 수 있습니다.', de: 'Mit einem Kompass nach ${targetAz.round()}° (${compassPointOf(targetAz)}) drehen und ${targetEl.round()}° über den Horizont schauen. Die Richtungswerte bleiben sichtbar.', fr: 'Avec une boussole, tournez-vous vers ${targetAz.round()}° (${compassPointOf(targetAz)}) puis regardez ${targetEl.round()}° au-dessus de l’horizon. Les valeurs restent affichées.', es: 'Con una brújula, mira a ${targetAz.round()}° (${compassPointOf(targetAz)}) y luego ${targetEl.round()}° sobre el horizonte. Los valores siguen a la vista.', pt: 'Com uma bússola, vire para ${targetAz.round()}° (${compassPointOf(targetAz)}) e olhe ${targetEl.round()}° acima do horizonte. Os valores continuam visíveis.', it: 'Con una bussola girati a ${targetAz.round()}° (${compassPointOf(targetAz)}), poi guarda ${targetEl.round()}° sopra l’orizzonte. I valori restano visibili.',
                          ),
                          style: sys(14, FontWeight.w400, height: 20, color: c.muted),
                        ),
                        if (declination == 0 && !SensorHub.headingIsTrueNorth) ...[
                          const SizedBox(height: 8),
                          Text(
                            tr(zh: '观测点还没填磁偏角，手机读到的是磁北，可能偏几度。', en: 'No magnetic declination set for this site, so the phone reads magnetic north and may be a few degrees off.', zht: '觀測點還沒填磁偏角，手機讀到的是磁北，可能偏幾度。', ja: 'この観測地には磁気偏角が未設定のため、スマホは磁北を読み、数度ずれることがあります。', ko: '이 관측지에는 자기 편각이 없어 휴대폰이 자북을 읽으며 몇 도 어긋날 수 있습니다.', de: 'Für diesen Standort ist keine Missweisung eingetragen; das Telefon liest magnetisch Nord und kann einige Grad abweichen.', fr: 'Aucune déclinaison magnétique pour ce lieu : le téléphone lit le nord magnétique et peut dévier de quelques degrés.', es: 'Este lugar no tiene declinación magnética: el teléfono lee el norte magnético y puede desviarse unos grados.', pt: 'Este local não tem declinação magnética: o celular lê o norte magnético e pode errar alguns graus.', it: 'Nessuna declinazione magnetica per questo luogo: il telefono legge il nord magnetico e può sbagliare di qualche grado.'),
                            style: sys(12, FontWeight.w400, color: c.muted),
                          ),
                        ],
                      ]),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr(zh: '只有卫星真的在头顶时才显示实时标记，否则显示的是预览时刻。', en: 'Guidance only shows a current marker while the pass is actually overhead. Otherwise it shows a preview time, not “live”.', zht: '只有衛星真的在頭頂時才顯示即時標記，否則顯示的是預覽時刻。', ja: '衛星が実際に頭上にあるときだけ現在位置を表示し、それ以外はプレビュー時刻を表示します。', ko: '위성이 실제로 머리 위에 있을 때만 현재 위치를 표시하고, 그 밖에는 미리보기 시각을 보여 줍니다.', de: 'Eine aktuelle Markierung gibt es nur, während der Satellit wirklich über dir ist; sonst siehst du eine Vorschauzeit.', fr: 'Le repère en direct n’apparaît que pendant le passage réel ; sinon, une heure d’aperçu est affichée.', es: 'La marca en directo solo aparece durante el paso real; si no, se muestra una hora de vista previa.', pt: 'A marca ao vivo só aparece durante a passagem real; fora dela, aparece um horário de prévia.', it: 'Il segno dal vivo appare solo durante il passaggio reale; altrimenti vedi un orario di anteprima.'),
                      style: sys(11, FontWeight.w400, color: c.muted),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: DsButton(secondary: true, label: tr(zh: '回到过境', en: 'Return to pass', zht: '回到過境', ja: '通過に戻る', ko: '통과로 돌아가기', de: 'Zurück zum Überflug', fr: 'Retour au passage', es: 'Volver al paso', pt: 'Voltar à passagem', it: 'Torna al passaggio'), onPressed: () => Navigator.of(context).pop()),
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
    if (a > 2) parts.add(azOff > 0 ? tr(zh: '右 $a°', en: '$a° right', zht: '右 $a°', ja: '右へ $a°', ko: '오른쪽 $a°', de: '$a° rechts', fr: '$a° à droite', es: '$a° a la derecha', pt: '$a° à direita', it: '$a° a destra') : tr(zh: '左 $a°', en: '$a° left', zht: '左 $a°', ja: '左へ $a°', ko: '왼쪽 $a°', de: '$a° links', fr: '$a° à gauche', es: '$a° a la izquierda', pt: '$a° à esquerda', it: '$a° a sinistra'));
    if (e > 2) parts.add(elOff > 0 ? tr(zh: '上 $e°', en: '$e° up', zht: '上 $e°', ja: '上へ $e°', ko: '위 $e°', de: '$e° hoch', fr: '$e° plus haut', es: '$e° arriba', pt: '$e° acima', it: '$e° su') : tr(zh: '下 $e°', en: '$e° down', zht: '下 $e°', ja: '下へ $e°', ko: '아래 $e°', de: '$e° runter', fr: '$e° plus bas', es: '$e° abajo', pt: '$e° abaixo', it: '$e° giù'));
    return parts.isEmpty ? tr(zh: '稳住', en: 'Hold steady', zht: '穩住', ja: 'そのまま', ko: '그대로 유지', de: 'Ruhig halten', fr: 'Ne bougez plus', es: 'Mantén la posición', pt: 'Segure firme', it: 'Tieni fermo') : parts.join(' · ');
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
