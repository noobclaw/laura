import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../../core/locale_format.dart';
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

/// "Wed, 2 Sep · BST (UTC+1)".
String todayLine(DateTime d) {
  final off = d.timeZoneOffset;
  final sign = off.isNegative ? '−' : '+';
  final h = off.inHours.abs(), m = off.inMinutes.abs() % 60;
  final utc = 'UTC$sign$h${m == 0 ? '' : ':${two(m)}'}';
  return isZhLocale ? '${weekdayDayMonth(d)} · ${d.timeZoneName}（$utc）' : '${weekdayDayMonth(d)} · ${d.timeZoneName} ($utc)';
}

/// "18m 40s", "5h 12m", "2d 4h".
String countdown(Duration d) {
  if (d.isNegative) return tr(zh: '正在过境', en: 'Now', zht: '正在過境', ja: '通過中', ko: '통과 중', de: 'Jetzt', fr: 'En cours', es: 'Ahora', pt: 'Agora', it: 'Ora');
  if (d.inDays >= 1) return tr(zh: '${d.inDays} 天 ${d.inHours % 24} 小时', en: '${d.inDays}d ${d.inHours % 24}h', zht: '${d.inDays} 天 ${d.inHours % 24} 小時', ja: '${d.inDays}日 ${d.inHours % 24}時間', ko: '${d.inDays}일 ${d.inHours % 24}시간', de: '${d.inDays} T ${d.inHours % 24} Std.', fr: '${d.inDays} j ${d.inHours % 24} h', es: '${d.inDays} d ${d.inHours % 24} h', pt: '${d.inDays} d ${d.inHours % 24} h', it: '${d.inDays} g ${d.inHours % 24} h');
  if (d.inHours >= 1) return tr(zh: '${d.inHours} 小时 ${d.inMinutes % 60} 分', en: '${d.inHours}h ${d.inMinutes % 60}m', zht: '${d.inHours} 小時 ${d.inMinutes % 60} 分', ja: '${d.inHours}時間${d.inMinutes % 60}分', ko: '${d.inHours}시간 ${d.inMinutes % 60}분', de: '${d.inHours} Std. ${d.inMinutes % 60} Min.', fr: '${d.inHours} h ${d.inMinutes % 60} min', es: '${d.inHours} h ${d.inMinutes % 60} min', pt: '${d.inHours} h ${d.inMinutes % 60} min', it: '${d.inHours} h ${d.inMinutes % 60} min');
  return tr(zh: '${d.inMinutes} 分 ${d.inSeconds % 60} 秒', en: '${d.inMinutes}m ${two(d.inSeconds % 60)}s', zht: '${d.inMinutes} 分 ${d.inSeconds % 60} 秒', ja: '${d.inMinutes}分${two(d.inSeconds % 60)}秒', ko: '${d.inMinutes}분 ${two(d.inSeconds % 60)}초', de: '${d.inMinutes} Min. ${two(d.inSeconds % 60)} s', fr: '${d.inMinutes} min ${two(d.inSeconds % 60)} s', es: '${d.inMinutes} min ${two(d.inSeconds % 60)} s', pt: '${d.inMinutes} min ${two(d.inSeconds % 60)} s', it: '${d.inMinutes} min ${two(d.inSeconds % 60)} s');
}

/// "7h ago" / "3 days old" for the orbital elements.
String epochAge(double days) {
  if (days < 1) return tr(zh: '${(days * 24).round()} 小时前', en: '${(days * 24).round()}h ago', zht: '${(days * 24).round()} 小時前', ja: '${(days * 24).round()}時間前', ko: '${(days * 24).round()}시간 전', de: 'vor ${(days * 24).round()} Std.', fr: 'il y a ${(days * 24).round()} h', es: 'hace ${(days * 24).round()} h', pt: 'há ${(days * 24).round()} h', it: '${(days * 24).round()} h fa');
  return tr(zh: '${days.round()} 天前', en: '${days.round()} ${days.round() == 1 ? 'day' : 'days'} old', zht: '${days.round()} 天前', ja: '${days.round()}日前', ko: '${days.round()}일 전', de: '${days.round()} ${days.round() == 1 ? 'Tag' : 'Tage'} alt', fr: 'il y a ${days.round()} j', es: 'hace ${days.round()} ${days.round() == 1 ? 'día' : 'días'}', pt: 'há ${days.round()} ${days.round() == 1 ? 'dia' : 'dias'}', it: '${days.round()} ${days.round() == 1 ? 'giorno' : 'giorni'} fa');
}

/// How long the satellite is sunlit while above the horizon.
Duration sunlitFor(SatPass p) {
  final v = p.visibleSamples;
  if (v.length < 2) return Duration.zero;
  return v.last.time.difference(v.first.time);
}

String visibilityWord(SatPass p) => switch (p.visibility) {
      PassVisibility.visible => tr(zh: '可见', en: 'Visible', zht: '看得見', ja: '見える', ko: '보임', de: 'Sichtbar', fr: 'Visible', es: 'Visible', pt: 'Visível', it: 'Visibile'),
      PassVisibility.eclipsed => tr(zh: '在地影中', en: 'Not visible', zht: '看不見', ja: '見えない', ko: '안 보임', de: 'Nicht sichtbar', fr: 'Invisible', es: 'No visible', pt: 'Não visível', it: 'Non visibile'),
      PassVisibility.daylight => tr(zh: '天太亮', en: 'Not visible', zht: '看不見', ja: '見えない', ko: '안 보임', de: 'Nicht sichtbar', fr: 'Invisible', es: 'No visible', pt: 'Não visível', it: 'Non visibile'),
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
        ? tr(zh: '这几天头顶没有可见的过境。— Orbit', en: 'No visible passes overhead in the next few days. — Orbit', zht: '接下來幾天頭頂沒有看得見的過境。— Orbit', ja: 'この数日、頭上に見える通過はありません。— Orbit', ko: '앞으로 며칠간 머리 위로 보이는 통과가 없습니다. — Orbit', de: 'In den nächsten Tagen keine sichtbaren Überflüge. — Orbit', fr: 'Aucun passage visible ces prochains jours. — Orbit', es: 'No hay pasos visibles en los próximos días. — Orbit', pt: 'Nenhuma passagem visível nos próximos dias. — Orbit', it: 'Nessun passaggio visibile nei prossimi giorni. — Orbit')
        : tr(
            zh: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)} 起，${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}，最高 ${p.peakElevation.round()}°'
                '${site?.name == null ? '' : '（${site!.name}）'}。— Orbit',
            en: '${p.displayName} ${formatDayHeader(p.start)} at ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, ${p.peakElevation.round()}° peak'
                '${site?.name == null ? '' : ' (${site!.name})'}. — Orbit', zht: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)} 起，${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}，最高 ${p.peakElevation.round()}°' '${site?.name == null ? '' : '(${site!.name})'}。— Orbit', ja: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)}、${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}、最高 ${p.peakElevation.round()}°' '${site?.name == null ? '' : '(${site!.name})'}。— Orbit', ko: '${p.displayName} ${formatDayHeader(p.start)} ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, 최고 ${p.peakElevation.round()}°' '${site?.name == null ? '' : ' (${site!.name})'}. — Orbit', de: '${p.displayName} ${formatDayHeader(p.start)} um ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, max. ${p.peakElevation.round()}°' '${site?.name == null ? '' : ' (${site!.name})'}. — Orbit', fr: '${p.displayName} ${formatDayHeader(p.start)} à ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, max. ${p.peakElevation.round()}°' '${site?.name == null ? '' : ' (${site!.name})'}. — Orbit', es: '${p.displayName} ${formatDayHeader(p.start)} a las ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, máx. ${p.peakElevation.round()}°' '${site?.name == null ? '' : ' (${site!.name})'}. — Orbit', pt: '${p.displayName} ${formatDayHeader(p.start)} às ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, máx. ${p.peakElevation.round()}°' '${site?.name == null ? '' : ' (${site!.name})'}. — Orbit', it: '${p.displayName} ${formatDayHeader(p.start)} alle ${formatClock(p.start)}, ${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)}, max ${p.peakElevation.round()}°' '${site?.name == null ? '' : ' (${site!.name})'}. — Orbit',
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
              notificationPredicate: (notification) {
                debugPrint('REFRESH TRACE ${notification.runtimeType}: depth=${notification.depth} ${notification.metrics}');
                return defaultScrollNotificationPredicate(notification);
              },
              child: ListView(
                physics: const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                padding: const EdgeInsets.only(bottom: 28),
                children: [
                  _header(c, next),
                  if (store.searching) LinearProgressIndicator(minHeight: 2, color: c.accent, backgroundColor: c.line),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Text(todayLine(DateTime.now()), style: sys(12, FontWeight.w400, color: c.muted)),
                  ),
                  if (!store.hasSite)
                    _empty(c, tr(zh: '先设定观测点', en: 'Set where you watch from', zht: '先設定觀測點', ja: '観測地を設定しましょう', ko: '관측지를 정하세요', de: 'Lege deinen Standort fest', fr: 'Indiquez votre lieu', es: 'Elige desde dónde observas', pt: 'Defina de onde você observa', it: 'Imposta da dove osservi'),
                        tr(zh: '过境时刻取决于你站在哪里。设定观测点后，Orbit 在这台手机上算出接下来的过境。', en: 'Pass times depend on where you stand. Set your site and Orbit works out the passes on this phone.', zht: '過境時刻取決於你站在哪裡。設定觀測點後，Orbit 會在這支手機上算出接下來的過境。', ja: '通過時刻は立つ場所で変わります。観測地を設定すると、Orbit がこの端末で次の通過を計算します。', ko: '통과 시각은 서 있는 곳에 따라 달라집니다. 관측지를 정하면 Orbit이 이 휴대폰에서 다음 통과를 계산합니다.', de: 'Überflugzeiten hängen davon ab, wo du stehst. Lege deinen Standort fest, und Orbit berechnet die Überflüge auf diesem Telefon.', fr: 'Les heures de passage dépendent de l’endroit où vous êtes. Indiquez votre lieu et Orbit calcule les passages sur ce téléphone.', es: 'Las horas de paso dependen de dónde estés. Elige tu lugar y Orbit calcula los pasos en este teléfono.', pt: 'Os horários dependem de onde você está. Defina seu local e o Orbit calcula as passagens neste celular.', it: 'Gli orari dipendono da dove ti trovi. Imposta il tuo luogo e Orbit calcola i passaggi su questo telefono.'),
                        tr(zh: '设定观测点', en: 'Set observing site', zht: '設定觀測點', ja: '観測地を設定', ko: '관측지 설정', de: 'Standort festlegen', fr: 'Choisir le lieu', es: 'Elegir lugar', pt: 'Definir local', it: 'Imposta luogo'), () => _push(SiteScreen(store: store)))
                  else if (store.searching && store.passes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(children: [
                        CircularProgressIndicator(color: c.accent, strokeWidth: 2),
                        const SizedBox(height: 14),
                        Text(tr(zh: '正在推算轨道…', en: 'Propagating orbits…', zht: '正在推算軌道…', ja: '軌道を計算中…', ko: '궤도 계산 중…', de: 'Bahnen werden berechnet …', fr: 'Calcul des orbites…', es: 'Calculando órbitas…', pt: 'Calculando órbitas…', it: 'Calcolo delle orbite…'), style: sys(14, FontWeight.w400, color: c.muted)),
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
                              ? tr(zh: '轨道数据已经 ${store.catalogAgeDays.round()} 天,低轨卫星(如空间站)的过境时刻和路径可能明显偏离。请到「目标」里粘贴新的 TLE 更新。', en: 'Orbital data is ${store.catalogAgeDays.round()} days old. For low orbits such as the ISS, times and tracks can be far off. Paste fresh TLEs under Targets.', zht: '軌道資料已經 ${store.catalogAgeDays.round()} 天，低軌衛星（如太空站）的過境時刻與路徑可能明顯偏離。請到「目標」貼上新的 TLE 更新。', ja: '軌道データは ${store.catalogAgeDays.round()} 日前のものです。ISS のような低軌道では時刻も経路も大きくずれることがあります。「対象」で新しい TLE を貼り付けてください。', ko: '궤도 데이터가 ${store.catalogAgeDays.round()}일 지났습니다. ISS 같은 저궤도는 시각과 경로가 크게 어긋날 수 있습니다. ‘대상’에서 새 TLE를 붙여 넣으세요.', de: 'Die Bahndaten sind ${store.catalogAgeDays.round()} Tage alt. Bei niedrigen Bahnen wie der ISS können Zeiten und Spuren weit daneben liegen. Füge unter Ziele neue TLEs ein.', fr: 'Les données orbitales datent de ${store.catalogAgeDays.round()} jours. Pour les orbites basses comme l’ISS, heures et trajectoires peuvent être très décalées. Collez de nouveaux TLE dans Cibles.', es: 'Los datos orbitales tienen ${store.catalogAgeDays.round()} días. En órbitas bajas como la ISS, horas y trayectorias pueden desviarse mucho. Pega TLE recientes en Objetivos.', pt: 'Os dados orbitais têm ${store.catalogAgeDays.round()} dias. Em órbitas baixas como a da ISS, horários e trajetos podem errar bastante. Cole TLEs novos em Alvos.', it: 'I dati orbitali hanno ${store.catalogAgeDays.round()} giorni. Per orbite basse come la ISS orari e tracce possono essere molto sbagliati. Incolla TLE recenti in Obiettivi.')
                              : tr(zh: '轨道数据已超过 30 天，过境时刻可能偏差几分钟。到「目标」里粘贴新的 TLE 即可更新。', en: 'Orbital data is over 30 days old, so times may drift by minutes. Paste fresh TLEs under Targets.', zht: '軌道資料已超過 30 天，過境時刻可能偏差幾分鐘。到「目標」貼上新的 TLE 即可更新。', ja: '軌道データが 30 日を超えており、時刻が数分ずれることがあります。「対象」で新しい TLE を貼り付けてください。', ko: '궤도 데이터가 30일을 넘어 시각이 몇 분 어긋날 수 있습니다. ‘대상’에서 새 TLE를 붙여 넣으세요.', de: 'Die Bahndaten sind über 30 Tage alt, Zeiten können um Minuten abweichen. Füge unter Ziele neue TLEs ein.', fr: 'Les données orbitales ont plus de 30 jours : les heures peuvent dériver de quelques minutes. Collez de nouveaux TLE dans Cibles.', es: 'Los datos orbitales tienen más de 30 días: las horas pueden desviarse unos minutos. Pega TLE recientes en Objetivos.', pt: 'Os dados orbitais têm mais de 30 dias: os horários podem errar alguns minutos. Cole TLEs novos em Alvos.', it: 'I dati orbitali hanno più di 30 giorni: gli orari possono sbagliare di qualche minuto. Incolla TLE recenti in Obiettivi.'),
                        ),
                      ),
                    if (next != null) _hero(c, next) else _quiet(c),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 22, 12, 4),
                      child: Row(children: [
                        Expanded(child: Text(tr(zh: '接下来', en: 'Coming up', zht: '接下來', ja: 'この先の通過', ko: '다가오는 통과', de: 'Demnächst', fr: 'À venir', es: 'Próximos', pt: 'Próximas', it: 'In arrivo'), style: display(19, FontWeight.w700, color: c.ink))),
                        DsLink(label: tr(zh: '目标', en: 'Targets', zht: '目標', ja: '対象', ko: '대상', de: 'Ziele', fr: 'Cibles', es: 'Objetivos', pt: 'Alvos', it: 'Obiettivi'), trailingIcon: Icons.chevron_right, onPressed: () => _push(TargetsScreen(store: store))),
                      ]),
                    ),
                    for (final p in rest) _row(c, p),
                    if (store.passesTruncated && store.passes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                        child: Text(
                          tr(zh: '列表已满 ${store.passes.length} 条，只到 ${formatDayHeader(store.passes.last.start)}。缩短预报天数可以看得更全。', en: 'The list is capped at ${store.passes.length} entries, up to ${formatDayHeader(store.passes.last.start)}. Shorten the forecast window to see a complete range.', zht: '清單已滿 ${store.passes.length} 筆，只到 ${formatDayHeader(store.passes.last.start)}。縮短預報天數可以看得更完整。', ja: '一覧は ${store.passes.length} 件までで、${formatDayHeader(store.passes.last.start)} までです。予報期間を短くすると全体を見られます。', ko: '목록은 ${store.passes.length}개까지이며 ${formatDayHeader(store.passes.last.start)}까지입니다. 예보 기간을 줄이면 전체를 볼 수 있습니다.', de: 'Die Liste ist auf ${store.passes.length} Einträge begrenzt und reicht bis ${formatDayHeader(store.passes.last.start)}. Ein kürzerer Zeitraum zeigt alles.', fr: 'La liste s’arrête à ${store.passes.length} entrées, jusqu’au ${formatDayHeader(store.passes.last.start)}. Réduisez la période pour tout voir.', es: 'La lista se limita a ${store.passes.length} entradas, hasta ${formatDayHeader(store.passes.last.start)}. Acorta el periodo para verla completa.', pt: 'A lista vai até ${store.passes.length} itens, até ${formatDayHeader(store.passes.last.start)}. Encurte o período para ver tudo.', it: 'L’elenco si ferma a ${store.passes.length} voci, fino a ${formatDayHeader(store.passes.last.start)}. Accorcia il periodo per vederlo completo.'),
                          style: sys(12, FontWeight.w400, color: c.muted),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Text(tr(zh: '实线：被阳光照亮 · 虚线：在地球阴影里', en: 'Solid: sunlit · Dashed: in Earth’s shadow', zht: '實線：被陽光照亮 · 虛線：在地球陰影裡', ja: '実線:日が当たる · 破線:地球の影', ko: '실선: 햇빛 받음 · 점선: 지구 그림자', de: 'Durchgezogen: beleuchtet · Gestrichelt: im Erdschatten', fr: 'Plein : éclairé · Pointillé : dans l’ombre de la Terre', es: 'Continua: iluminado · Discontinua: en la sombra', pt: 'Contínua: iluminado · Tracejada: na sombra', it: 'Piena: illuminato · Tratteggiata: in ombra'), style: sys(11, FontWeight.w400, color: c.muted)),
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
              label: tr(zh: '切换观测点', en: 'Switch observing site', zht: '切換觀測點', ja: '観測地を切り替え', ko: '관측지 바꾸기', de: 'Standort wechseln', fr: 'Changer de lieu', es: 'Cambiar lugar', pt: 'Trocar local', it: 'Cambia luogo'),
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
            tooltip: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
            // Nothing true to share until passes for a site are computed.
            onPressed: store.hasSite && !store.searching ? () => _share(next) : null,
            icon: Icon(Icons.ios_share, color: c.ink, size: 22),
          ),
          IconButton(
            tooltip: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
            onPressed: () => _push(SettingsScreen(store: store)),
            icon: Icon(Icons.settings_outlined, color: c.muted),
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
            child: Text(running ? tr(zh: '正在过境', en: 'Passing now', zht: '正在過境', ja: '通過中', ko: '통과 중', de: 'Jetzt am Himmel', fr: 'Passage en cours', es: 'Pasando ahora', pt: 'Passando agora', it: 'In transito ora') : p.visible ? tr(zh: '下一次可见过境', en: 'Next visible pass', zht: '下一次可見過境', ja: '次に見える通過', ko: '다음 보이는 통과', de: 'Nächster sichtbarer Überflug', fr: 'Prochain passage visible', es: 'Próximo paso visible', pt: 'Próxima passagem visível', it: 'Prossimo passaggio visibile') : tr(zh: '下一次过境', en: 'Next pass', zht: '下一次過境', ja: '次の通過', ko: '다음 통과', de: 'Nächster Überflug', fr: 'Prochain passage', es: 'Próximo paso', pt: 'Próxima passagem', it: 'Prossimo passaggio'),
                style: display(28, FontWeight.w700, color: c.ink)),
          ),
          Tag(tr(zh: '轨道 ${epochAge(store.catalogAgeDays)}', en: 'Epoch ${epochAge(store.catalogAgeDays)}', zht: '軌道 ${epochAge(store.catalogAgeDays)}', ja: '軌道 ${epochAge(store.catalogAgeDays)}', ko: '궤도 ${epochAge(store.catalogAgeDays)}', de: 'Epoche ${epochAge(store.catalogAgeDays)}', fr: 'Époque ${epochAge(store.catalogAgeDays)}', es: 'Época ${epochAge(store.catalogAgeDays)}', pt: 'Época ${epochAge(store.catalogAgeDays)}', it: 'Epoca ${epochAge(store.catalogAgeDays)}')),
        ]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(p.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(20, FontWeight.w400, color: c.ink))),
          Text(running ? tr(zh: '还剩 ${countdown(left)}', en: '${countdown(left)} left', zht: '還剩 ${countdown(left)}', ja: '残り ${countdown(left)}', ko: '${countdown(left)} 남음', de: 'noch ${countdown(left)}', fr: 'encore ${countdown(left)}', es: 'quedan ${countdown(left)}', pt: 'faltam ${countdown(left)}', it: 'ancora ${countdown(left)}') : countdown(left),
              style: display(30, FontWeight.w400, color: c.ink, tabular: true)),
        ]),
        Center(
          child: Semantics(
            button: true,
            label: tr(zh: '打开过境详情', en: 'Open pass details', zht: '開啟過境詳情', ja: '通過の詳細を開く', ko: '통과 상세 열기', de: 'Überflug öffnen', fr: 'Ouvrir le passage', es: 'Abrir el paso', pt: 'Abrir a passagem', it: 'Apri il passaggio'),
            child: GestureDetector(onTap: () => _openPass(p), child: SkyDome(pass: p, size: 200)),
          ),
        ),
        Row(children: [
          Expanded(
            child: Text('${compassPointOf(p.startAzimuth)} → ${compassPointOf(p.endAzimuth)} · ${p.peakElevation.round()}°',
                style: display(17, FontWeight.w500, color: c.ink)),
          ),
          if (p.brightestMagnitude != null) Tag(tr(zh: '约 ${formatMagnitude(p.brightestMagnitude)} 等', en: 'est. ${formatMagnitude(p.brightestMagnitude)} mag', zht: '約 ${formatMagnitude(p.brightestMagnitude)} 等', ja: '約 ${formatMagnitude(p.brightestMagnitude)} 等', ko: '약 ${formatMagnitude(p.brightestMagnitude)}등급', de: 'ca. ${formatMagnitude(p.brightestMagnitude)} mag', fr: 'env. ${formatMagnitude(p.brightestMagnitude)} mag', es: 'aprox. ${formatMagnitude(p.brightestMagnitude)} mag', pt: 'aprox. ${formatMagnitude(p.brightestMagnitude)} mag', it: 'circa ${formatMagnitude(p.brightestMagnitude)} mag')),
        ]),
        const SizedBox(height: 4),
        Text(
          lit == Duration.zero
              ? tr(zh: '${formatClock(p.start)} 升起', en: 'Rises ${formatClock(p.start)}', zht: '${formatClock(p.start)} 升起', ja: '${formatClock(p.start)} 出現', ko: '${formatClock(p.start)} 출현', de: 'Aufgang ${formatClock(p.start)}', fr: 'Lever à ${formatClock(p.start)}', es: 'Sale a las ${formatClock(p.start)}', pt: 'Nasce às ${formatClock(p.start)}', it: 'Sorge alle ${formatClock(p.start)}')
              : tr(zh: '${formatClock(p.start)} 升起 · 过境中被照亮 ${formatDuration(lit)}', en: 'Rises ${formatClock(p.start)} · sunlit for ${formatDuration(lit)} of the pass', zht: '${formatClock(p.start)} 升起 · 過境中被照亮 ${formatDuration(lit)}', ja: '${formatClock(p.start)} 出現 · 通過中 ${formatDuration(lit)} 日が当たる', ko: '${formatClock(p.start)} 출현 · 통과 중 ${formatDuration(lit)} 햇빛 받음', de: 'Aufgang ${formatClock(p.start)} · ${formatDuration(lit)} davon beleuchtet', fr: 'Lever à ${formatClock(p.start)} · éclairé ${formatDuration(lit)} du passage', es: 'Sale a las ${formatClock(p.start)} · iluminado ${formatDuration(lit)} del paso', pt: 'Nasce às ${formatClock(p.start)} · iluminado por ${formatDuration(lit)} da passagem', it: 'Sorge alle ${formatClock(p.start)} · illuminato per ${formatDuration(lit)} del passaggio'),
          style: sys(13, FontWeight.w400, color: c.muted),
        ),
        const SizedBox(height: 14),
        DsButton(label: tr(zh: '打开过境与指向', en: 'Open pass & pointing', zht: '開啟過境與指向', ja: '通過と方向合わせを開く', ko: '통과와 방향 안내 열기', de: 'Überflug und Ausrichtung', fr: 'Passage et visée', es: 'Abrir paso y orientación', pt: 'Abrir passagem e direção', it: 'Apri passaggio e puntamento'), icon: Icons.arrow_forward, onPressed: () => _openPass(p)),
      ]),
    );
  }

  Widget _quiet(DsColors c) => _empty(
        c,
        tr(zh: '这几天头顶很安静', en: 'A quiet few nights overhead', zht: '這幾天頭頂很安靜', ja: 'この数日は静かな夜空です', ko: '며칠 동안 조용한 하늘', de: 'Ein paar ruhige Nächte', fr: 'Quelques nuits calmes', es: 'Unas noches tranquilas', pt: 'Algumas noites tranquilas', it: 'Qualche notte tranquilla'),
        tr(zh: '未来 ${store.windowDays} 天内，这里没有够亮、够高的可见过境。可以拉长预报天数，或在设置里包含看不见的过境。', en: 'No bright, high-enough visible passes here in the next ${store.windowDays} days. Widen the forecast window, or include passes you can’t see in Settings.', zht: '未來 ${store.windowDays} 天內，這裡沒有夠亮、夠高的可見過境。可以拉長預報天數，或在設定中包含看不見的過境。', ja: '今後 ${store.windowDays} 日間、ここでは明るく高く見える通過はありません。予報期間を延ばすか、設定で見えない通過も含めてください。', ko: '앞으로 ${store.windowDays}일 동안 여기서는 밝고 높게 보이는 통과가 없습니다. 예보 기간을 늘리거나 설정에서 보이지 않는 통과도 포함하세요.', de: 'Hier gibt es in den nächsten ${store.windowDays} Tagen keine hellen, hoch genug stehenden Überflüge. Verlängere den Zeitraum oder zeige in den Einstellungen auch unsichtbare Überflüge.', fr: 'Aucun passage visible, lumineux et assez haut ici dans les ${store.windowDays} prochains jours. Élargissez la période ou incluez les passages invisibles dans Réglages.', es: 'No hay pasos visibles, brillantes y lo bastante altos aquí en los próximos ${store.windowDays} días. Amplía el periodo o incluye los pasos no visibles en Ajustes.', pt: 'Não há passagens visíveis, brilhantes e altas o bastante aqui nos próximos ${store.windowDays} dias. Amplie o período ou inclua as não visíveis em Ajustes.', it: 'Nessun passaggio visibile, luminoso e abbastanza alto qui nei prossimi ${store.windowDays} giorni. Allunga il periodo o includi i passaggi non visibili nelle Impostazioni.'),
        store.pro ? tr(zh: '更新轨道数据', en: 'Update orbital data', zht: '更新軌道資料', ja: '軌道データを更新', ko: '궤도 데이터 업데이트', de: 'Bahndaten aktualisieren', fr: 'Mettre à jour les orbites', es: 'Actualizar datos orbitales', pt: 'Atualizar dados orbitais', it: 'Aggiorna dati orbitali') : tr(zh: '了解 Pro：最长 10 天', en: 'See Pro: up to 10 days', zht: '了解 Pro：最長 10 天', ja: 'Pro なら最長 10 日', ko: 'Pro: 최대 10일', de: 'Pro: bis zu 10 Tage', fr: 'Pro : jusqu’à 10 jours', es: 'Pro: hasta 10 días', pt: 'Pro: até 10 dias', it: 'Pro: fino a 10 giorni'),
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
                  Text(tr(zh: '最高 ${p.peakElevation.round()}° · ${formatDuration(p.duration)}', en: '${p.peakElevation.round()}° peak · ${formatDuration(p.duration)}', zht: '最高 ${p.peakElevation.round()}° · ${formatDuration(p.duration)}', ja: '最高 ${p.peakElevation.round()}° · ${formatDuration(p.duration)}', ko: '최고 ${p.peakElevation.round()}° · ${formatDuration(p.duration)}', de: 'max. ${p.peakElevation.round()}° · ${formatDuration(p.duration)}', fr: 'max. ${p.peakElevation.round()}° · ${formatDuration(p.duration)}', es: 'máx. ${p.peakElevation.round()}° · ${formatDuration(p.duration)}', pt: 'máx. ${p.peakElevation.round()}° · ${formatDuration(p.duration)}', it: 'max ${p.peakElevation.round()}° · ${formatDuration(p.duration)}'),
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
  if (s == null) return tr(zh: '还没有观测点', en: 'No site yet', zht: '還沒有觀測點', ja: '観測地なし', ko: '관측지 없음', de: 'Noch kein Standort', fr: 'Aucun lieu', es: 'Sin lugar', pt: 'Sem local', it: 'Nessun luogo');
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
