import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../../core/locale_format.dart';
import '../models.dart';
import '../sensors.dart';
import '../store.dart';
import '../ui_common.dart';
import 'align_screen.dart';
import 'dome.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'passes_screen.dart';

String _direction(double az) => compass8Word(az);

/// Why this pass is or is not worth walking outside for.
String verdict(SatPass p) {
  final partial = p.visible && p.visibleSamples.length < p.track.where((s) => s.elevationDeg > 0).length;
  if (p.visible) {
    return partial
        ? tr(zh: '你这边天已经黑了。卫星中途飞进地球的影子；实线是看得见的那一段。', en: 'Observer in darkness. The satellite crosses into Earth’s shadow partway; the solid track is the visible segment.', zht: '你這邊天已經黑了。衛星中途飛進地球的影子；實線是看得見的那一段。', ja: '観測地は暗くなっています。衛星は途中で地球の影に入り、実線が見える区間です。', ko: '관측지는 이미 어둡습니다. 위성이 도중에 지구 그림자로 들어가며, 실선이 보이는 구간입니다.', de: 'Bei dir ist es dunkel. Der Satellit taucht unterwegs in den Erdschatten ein; die durchgezogene Linie ist der sichtbare Teil.', fr: 'Il fait nuit chez vous. Le satellite entre dans l’ombre de la Terre en cours de route ; le tracé plein est la partie visible.', es: 'Ya es de noche donde estás. El satélite entra en la sombra terrestre a mitad del paso; la línea continua es el tramo visible.', pt: 'Já está escuro aí. O satélite entra na sombra da Terra no meio da passagem; a linha contínua é o trecho visível.', it: 'Da te è buio. Il satellite entra nell’ombra terrestre durante il passaggio; la linea piena è il tratto visibile.')
        : tr(zh: '整段都被太阳照着，而你这边天已经够黑：从升起看到落下。', en: 'Sunlit throughout while your own sky is dark: watchable from rise to set.', zht: '整段都被太陽照亮，而你這邊天已經夠黑：從升起看到落下。', ja: 'ずっと日が当たっていて、観測地は十分暗いので、出現から消えるまで見えます。', ko: '내내 햇빛을 받고 관측지는 충분히 어두워, 떠서 질 때까지 볼 수 있습니다.', de: 'Durchgehend sonnenbeschienen, während dein Himmel dunkel ist: vom Aufgang bis zum Untergang zu sehen.', fr: 'Éclairé tout du long pendant que votre ciel est sombre : visible du lever au coucher.', es: 'Iluminado todo el tiempo mientras tu cielo está oscuro: visible de la salida a la puesta.', pt: 'Iluminado o tempo todo enquanto o seu céu está escuro: visível do nascer ao ocaso.', it: 'Illuminato per tutto il passaggio mentre il tuo cielo è buio: visibile da quando sorge a quando tramonta.');
  }
  return p.visibility == PassVisibility.daylight
      ? tr(zh: '卫星被太阳照着，但这时你这边天还亮，肉眼看不出来。用无线电或望远镜追踪仍有意义。', en: 'The satellite is sunlit, but your sky is still bright at this hour, so daylight drowns it out. Still useful for radio or a scope.', zht: '衛星被太陽照亮，但這時你這邊天還亮，肉眼看不出來。用無線電或望遠鏡追蹤仍有意義。', ja: '衛星には日が当たっていますが、この時刻は空がまだ明るく、肉眼では見えません。無線や望遠鏡での追跡には役立ちます。', ko: '위성은 햇빛을 받지만 이 시각엔 하늘이 아직 밝아 맨눈으로는 보이지 않습니다. 무선이나 망원경 추적에는 쓸모가 있습니다.', de: 'Der Satellit ist beleuchtet, aber dein Himmel ist noch hell und überstrahlt ihn. Für Funk oder Teleskop trotzdem nützlich.', fr: 'Le satellite est éclairé, mais votre ciel est encore clair et le noie. Utile malgré tout pour la radio ou un télescope.', es: 'El satélite está iluminado, pero tu cielo aún está claro y lo oculta. Sigue siendo útil para radio o telescopio.', pt: 'O satélite está iluminado, mas o seu céu ainda está claro e o esconde. Ainda serve para rádio ou telescópio.', it: 'Il satellite è illuminato, ma il tuo cielo è ancora chiaro e lo nasconde. Utile comunque per radio o telescopio.')
      : tr(zh: '整段都在地球的影子里，再黑的天也看不见。在地平线上方不等于看得见。', en: 'It stays in Earth’s shadow for the whole pass, so no sky is dark enough to show it. Above the horizon is not the same as visible.', zht: '整段都在地球的影子裡，再黑的天也看不見。在地平線上方不等於看得見。', ja: '通過中ずっと地球の影にあり、どんなに暗い空でも見えません。地平線より上でも見えるとは限りません。', ko: '통과 내내 지구 그림자 속이라 아무리 어두워도 보이지 않습니다. 지평선 위에 있다고 보이는 것은 아닙니다.', de: 'Er bleibt den ganzen Überflug im Erdschatten, kein Himmel ist dunkel genug. Über dem Horizont heißt nicht sichtbar.', fr: 'Il reste dans l’ombre de la Terre pendant tout le passage : aucun ciel n’est assez sombre. Au-dessus de l’horizon ne veut pas dire visible.', es: 'Permanece en la sombra terrestre todo el paso, así que ningún cielo es lo bastante oscuro. Estar sobre el horizonte no es ser visible.', pt: 'Fica na sombra da Terra durante toda a passagem, então nenhum céu é escuro o bastante. Estar acima do horizonte não é estar visível.', it: 'Resta nell’ombra terrestre per tutto il passaggio: nessun cielo è abbastanza buio. Sopra l’orizzonte non significa visibile.');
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
      title: tr(zh: '逐点数据', en: 'Track samples', zht: '逐點資料', ja: '軌跡のサンプル', ko: '궤적 샘플', de: 'Bahnpunkte', fr: 'Points du tracé', es: 'Puntos del recorrido', pt: 'Pontos do trajeto', it: 'Punti del tracciato'),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .6),
        child: ListView(shrinkWrap: true, children: [
          _row(c, tr(zh: '时刻', en: 'Time', zht: '時刻', ja: '時刻', ko: '시각', de: 'Zeit', fr: 'Heure', es: 'Hora', pt: 'Hora', it: 'Ora'), tr(zh: '方位', en: 'Az.', zht: '方位', ja: '方位', ko: '방위', de: 'Azi.', fr: 'Az.', es: 'Az.', pt: 'Az.', it: 'Az.'), tr(zh: '仰角', en: 'El.', zht: '仰角', ja: '高度', ko: '고도', de: 'Höhe', fr: 'Haut.', es: 'Alt.', pt: 'Alt.', it: 'Alt.'), header: true),
          for (final s in pass.track)
            if (s.elevationDeg >= 0)
              _row(c, formatClock(s.time.toLocal(), seconds: true), '${s.azimuthDeg.round()}°', '${s.elevationDeg.round()}°${s.sunlit ? '' : ' ·'}'),
          const SizedBox(height: 8),
          Text(tr(zh: '「·」表示这一刻卫星在地球阴影里。', en: '“·” marks moments in Earth’s shadow.', zht: '「·」表示這一刻衛星在地球陰影裡。', ja: '「·」は地球の影にある時刻です。', ko: '‘·’는 지구 그림자 속에 있는 순간입니다.', de: '„·“ markiert Momente im Erdschatten.', fr: '« · » marque les instants dans l’ombre de la Terre.', es: '«·» marca los momentos en la sombra terrestre.', pt: '“·” marca os momentos na sombra da Terra.', it: '«·» indica i momenti nell’ombra terrestre.'), style: sys(12, FontWeight.w400, color: c.muted)),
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
    final title = '${p.displayName} · ${dayMonthLong(p.start)}';
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: title,
        trailing: IconButton(
          tooltip: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
          onPressed: () => SharePlus.instance.share(ShareParams(
            text: tr(
              zh: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)} 起，${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}，最高 ${p.peakElevation.round()}°。— Orbit',
              en: '${p.displayName} ${formatDayHeader(p.start)} at ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, ${p.peakElevation.round()}° peak. — Orbit', zht: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)} 起，${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}，最高 ${p.peakElevation.round()}°。— Orbit', ja: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)}、${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}、最高 ${p.peakElevation.round()}°。— Orbit', ko: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, 최고 ${p.peakElevation.round()}°. — Orbit', de: '${p.displayName} ${formatDayHeader(p.start)} um ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, max. ${p.peakElevation.round()}°. — Orbit', fr: '${p.displayName} ${formatDayHeader(p.start)} à ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, max. ${p.peakElevation.round()}°. — Orbit', es: '${p.displayName} ${formatDayHeader(p.start)} a las ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, máx. ${p.peakElevation.round()}°. — Orbit', pt: '${p.displayName} ${formatDayHeader(p.start)} às ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, máx. ${p.peakElevation.round()}°. — Orbit', it: '${p.displayName} ${formatDayHeader(p.start)} alle ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, max ${p.peakElevation.round()}°. — Orbit',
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
                    child: Text(tr(zh: '看向${_direction(p.startAzimuth)}。', en: 'Look ${_direction(p.startAzimuth)}.', zht: '看向${_direction(p.startAzimuth)}。', ja: '${_direction(p.startAzimuth)}を見て。', ko: '${_direction(p.startAzimuth)}을 보세요.', de: 'Schau nach ${_direction(p.startAzimuth)}.', fr: 'Regardez vers ${_direction(p.startAzimuth)}.', es: 'Mira hacia el ${_direction(p.startAzimuth)}.', pt: 'Olhe para o ${_direction(p.startAzimuth)}.', it: 'Guarda verso ${_direction(p.startAzimuth)}.'),
                        style: display(28, FontWeight.w700, color: c.ink)),
                  ),
                  Tag(visibilityWord(p)),
                ]),
                Center(child: SkyDome(pass: p, size: 250, nowIndex: _nowIndex())),
                const SizedBox(height: 10),
                _row(c, tr(zh: '时刻（$zone）', en: 'Time ($zone)', zht: '時刻（$zone)', ja: '時刻($zone)', ko: '시각($zone)', de: 'Zeit ($zone)', fr: 'Heure ($zone)', es: 'Hora ($zone)', pt: 'Hora ($zone)', it: 'Ora ($zone)'), tr(zh: '方位', en: 'Az.', zht: '方位', ja: '方位', ko: '방위', de: 'Azi.', fr: 'Az.', es: 'Az.', pt: 'Az.', it: 'Az.'), tr(zh: '仰角', en: 'El.', zht: '仰角', ja: '高度', ko: '고도', de: 'Höhe', fr: 'Haut.', es: 'Alt.', pt: 'Alt.', it: 'Alt.'), header: true, first: tr(zh: '时刻', en: 'Moment', zht: '時刻', ja: 'タイミング', ko: '구간', de: 'Moment', fr: 'Moment', es: 'Momento', pt: 'Momento', it: 'Momento')),
                _row(c, formatClock(p.start, seconds: true), '${p.startAzimuth.round()}°', '${(p.track.isEmpty ? 0 : p.track.first.elevationDeg).round()}°', first: tr(zh: '升起', en: 'Rise', zht: '升起', ja: '出現', ko: '출현', de: 'Aufgang', fr: 'Lever', es: 'Salida', pt: 'Nascer', it: 'Sorge')),
                _row(c, formatClock(p.peak, seconds: true), '${p.peakAzimuth.round()}°', '${(peakSample?.elevationDeg ?? p.peakElevation).round()}°', first: tr(zh: '最高', en: 'Peak', zht: '最高', ja: '最高', ko: '최고', de: 'Höchster', fr: 'Max.', es: 'Máximo', pt: 'Máximo', it: 'Massimo')),
                _row(c, formatClock(p.end, seconds: true), '${p.endAzimuth.round()}°', '${(p.track.isEmpty ? 0 : p.track.last.elevationDeg).round().clamp(0, 90)}°', first: tr(zh: '落下', en: 'Set', zht: '落下', ja: '消失', ko: '소멸', de: 'Untergang', fr: 'Coucher', es: 'Puesta', pt: 'Ocaso', it: 'Tramonta')),
                const SizedBox(height: 16),
                DsNote(icon: p.visible ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined, text: verdict(p)),
                if (p.brightestMagnitude != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr(zh: '预计最亮约 ${formatMagnitude(p.brightestMagnitude)} 等，按公开的标准星等估算；雾霾和姿态会让它有出入。', en: 'Estimated peak ${formatMagnitude(p.brightestMagnitude)} mag, from published standard magnitudes; haze and attitude shift it either way.', zht: '預計最亮約 ${formatMagnitude(p.brightestMagnitude)} 等，依公開的標準星等估算；霧霾與姿態會讓它有出入。', ja: '最大光度は約 ${formatMagnitude(p.brightestMagnitude)} 等(公開されている標準等級からの推定)。もやや姿勢で前後します。', ko: '최대 밝기 약 ${formatMagnitude(p.brightestMagnitude)}등급(공개된 표준 등급으로 추정). 연무와 자세에 따라 달라집니다.', de: 'Geschätzte Helligkeit bis ${formatMagnitude(p.brightestMagnitude)} mag, aus veröffentlichten Standardhelligkeiten; Dunst und Lage verschieben sie.', fr: 'Éclat maximal estimé ${formatMagnitude(p.brightestMagnitude)} mag, d’après les magnitudes standard publiées ; brume et orientation le font varier.', es: 'Brillo máximo estimado ${formatMagnitude(p.brightestMagnitude)} mag, según magnitudes estándar publicadas; la bruma y la orientación lo alteran.', pt: 'Brilho máximo estimado ${formatMagnitude(p.brightestMagnitude)} mag, a partir de magnitudes padrão publicadas; névoa e atitude alteram o valor.', it: 'Luminosità massima stimata ${formatMagnitude(p.brightestMagnitude)} mag, da magnitudini standard pubblicate; foschia e assetto la fanno variare.'),
                    style: sys(12, FontWeight.w400, color: c.muted),
                  ),
                ],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: Text(
                      tr(zh: '轨道历元 ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness)}', en: 'Orbital epoch ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness).toLowerCase()}', zht: '軌道曆元 ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness)}', ja: '軌道元期 ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness)}', ko: '궤도 기점 ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness)}', de: 'Bahnepoche ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness)}', fr: 'Époque orbitale ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness).toLowerCase()}', es: 'Época orbital ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness).toLowerCase()}', pt: 'Época orbital ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness).toLowerCase()}', it: 'Epoca orbitale ${epochAge(store.catalogAgeDays)} · ${freshnessLabel(store.freshness).toLowerCase()}'),
                      style: sys(12, FontWeight.w400, color: c.muted),
                    ),
                  ),
                  DsLink(label: tr(zh: '查看逐点数据', en: 'View samples', zht: '查看逐點資料', ja: 'サンプルを見る', ko: '샘플 보기', de: 'Punkte ansehen', fr: 'Voir les points', es: 'Ver puntos', pt: 'Ver pontos', it: 'Vedi punti'), onPressed: () => _samples(context)),
                ]),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: DsButton(
              label: tr(zh: '带我对准它', en: 'Point me to the pass', zht: '帶我對準它', ja: 'その方向へ案内', ko: '방향 안내 받기', de: 'Zum Überflug ausrichten', fr: 'M’orienter vers le passage', es: 'Llévame hacia el paso', pt: 'Me leve até a passagem', it: 'Guidami verso il passaggio'),
              icon: Icons.my_location,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AlignScreen(pass: p, store: store, sensors: sensors))),
            ),
          ),
        ]),
      ),
    );
  }
}
