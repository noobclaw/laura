import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../astro.dart';
import '../location_store.dart';
import '../sensors.dart';
import 'almanac.dart';
import 'compass_screen.dart';
import 'dial.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'plan_screen.dart';
import 'paywall_screen.dart';
import 'settings_screen.dart';
import 'share_screen.dart';
import 'spots_screen.dart';

/// Today / Plan / Spots with a quiet underlined tab bar.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store, required this.sensors, required this.dayChange});
  final LocationStore store;
  final SensorHub sensors;
  final Listenable dayChange;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The marker and the countdown move with the clock.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    _refreshHere();
  }

  bool _refreshing = false;

  /// "Current location" means where the phone is now, not where it was when
  /// the button was last tapped: re-fix quietly at launch and on every return
  /// to the foreground (only if location is already allowed).
  Future<void> _refreshHere() async {
    final store = widget.store;
    if (!store.loaded) {
      void once() {
        if (!store.loaded) return;
        store.removeListener(once);
        _refreshHere();
      }
      store.addListener(once);
      return;
    }
    if (_refreshing || store.activeName != LocationStore.currentLocationKey) return;
    _refreshing = true;
    try {
      final fix = await SensorHub.quietFix();
      if (fix == null || !mounted) return;
      if (store.activeName != LocationStore.currentLocationKey) return; // user picked a spot meanwhile
      final moved = (fix.lat - (store.activeLat ?? 999)).abs() > 0.01 ||
          (fix.lon - (store.activeLon ?? 999)).abs() > 0.01;
      if (moved) store.useCurrentLocation(fix.lat, fix.lon);
    } finally {
      _refreshing = false;
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.sensors.stopCompass();
    super.dispose();
  }

  /// The magnetometer runs only while the compass page is open (see
  /// CompassScreen); stop it if the app leaves the foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) widget.sensors.stopCompass();
    if (state == AppLifecycleState.resumed) _refreshHere();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([widget.store, widget.dayChange]),
      builder: (context, _) {
        if (!widget.store.loaded) return Scaffold(backgroundColor: c.bg);
        final pages = [
          TodayScreen(store: widget.store, sensors: widget.sensors, onSpots: () => setState(() => _tab = 2)),
          PlanScreen(store: widget.store, onSpots: () => setState(() => _tab = 2)),
          SpotsScreen(store: widget.store, onDone: () => setState(() => _tab = 0)),
        ];
        return Scaffold(
          backgroundColor: c.bg,
          body: SafeArea(bottom: false, child: IndexedStack(index: _tab, children: pages)),
          bottomNavigationBar: _TabBar(index: _tab, onTap: (i) => setState(() => _tab = i)),
        );
      },
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final items = [
      (Icons.wb_sunny_outlined, tr(zh: '今日', en: 'Today', zht: '今日', ja: '今日', ko: '오늘', de: 'Heute', fr: 'Aujourd’hui', es: 'Hoy', pt: 'Hoje', it: 'Oggi')),
      (Icons.calendar_today_outlined, tr(zh: '规划', en: 'Plan', zht: '規劃', ja: 'プラン', ko: '계획', de: 'Planen', fr: 'Planifier', es: 'Planificar', pt: 'Planejar', it: 'Pianifica')),
      (Icons.location_on_outlined, tr(zh: '机位', en: 'Spots', zht: '機位', ja: 'スポット', ko: '촬영지', de: 'Spots', fr: 'Spots', es: 'Lugares', pt: 'Locais', it: 'Punti')),
    ];
    return Container(
      decoration: BoxDecoration(color: c.bg, border: Border(top: BorderSide(color: c.line))),
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.of(context).viewPadding.bottom),
      child: Row(children: [
        for (var i = 0; i < items.length; i++)
          Expanded(
            child: Semantics(
              selected: i == index,
              button: true,
              child: InkWell(
                onTap: () => onTap(i),
                child: Container(
                  height: 52,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: i == index ? c.ink : Colors.transparent, width: 2)),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(items[i].$1, size: 19, color: i == index ? c.ink : c.muted),
                    const SizedBox(width: 6),
                    Text(items[i].$2, style: sys(14, i == index ? FontWeight.w600 : FontWeight.w400, color: i == index ? c.ink : c.muted)),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Place header shared by Today: app caption, place switch, Share, More.
class PlaceHeader extends StatelessWidget {
  const PlaceHeader({super.key, required this.store, required this.onSpots, this.onShare});
  final LocationStore store;
  final VoidCallback onSpots;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
      child: Row(children: [
        Expanded(
          child: Semantics(
            button: true,
            label: tr(zh: '切换机位', en: 'Switch spot', zht: '切換機位', ja: 'スポットを切り替え', ko: '촬영지 전환', de: 'Spot wechseln', fr: 'Changer de spot', es: 'Cambiar de lugar', pt: 'Trocar de local', it: 'Cambia punto'),
            child: InkWell(
              onTap: onSpots,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('GoldenScout', style: sys(11, FontWeight.w400, color: c.muted)),
                Row(children: [
                  Flexible(
                    child: Text(placeName(store),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: display(18, FontWeight.w600, color: c.ink)),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down, size: 20, color: c.ink),
                ]),
              ]),
            ),
          ),
        ),
        if (onShare != null)
          IconButton(tooltip: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'), onPressed: onShare, icon: Icon(Icons.ios_share, color: c.ink, size: 22)),
        IconButton(
          tooltip: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store))),
          icon: Icon(Icons.settings_outlined, color: c.muted),
        ),
      ]),
    );
  }
}

/// A label · value row of the day's schedule.
class ScheduleRow extends StatelessWidget {
  const ScheduleRow(this.label, this.value, {super.key, this.dense = false});
  final String label;
  final String value;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      constraints: BoxConstraints(minHeight: dense ? 32 : 40),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Row(children: [
        Expanded(child: Text(label, style: sys(14, FontWeight.w400, color: c.ink))),
        Text(value, style: display(15, FontWeight.w600, color: c.ink, tabular: true)),
      ]),
    );
  }
}

String inLabel(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  if (h == 0) return tr(zh: '$m 分钟后', en: 'In $m min', zht: '$m 分鐘後', ja: 'あと $m 分', ko: '$m분 후', de: 'In $m min', fr: 'Dans $m min', es: 'En $m min', pt: 'Em $m min', it: 'Tra $m min');
  return tr(zh: '$h 小时 $m 分钟后', en: 'In $h h $m min', zht: '$h 小時 $m 分鐘後', ja: 'あと $h 時間 $m 分', ko: '$h시간 $m분 후', de: 'In $h h $m min', fr: 'Dans $h h $m min', es: 'En $h h $m min', pt: 'Em $h h $m min', it: 'Tra $h h $m min');
}

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.store, required this.sensors, required this.onSpots});
  final LocationStore store;
  final SensorHub sensors;
  final VoidCallback onSpots;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final a = Almanac.of(store);
    if (a == null) return NoPlace(onSpots: onSpots, store: store);
    final day = a.day;
    final next = a.nextGolden;
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        PlaceHeader(store: store, onSpots: onSpots, onShare: () => push(ShareScreen(store: store))),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Text('${weekdayDay(day.date)} · ${zoneLabel(day)}', style: sys(12, FontWeight.w400, color: c.muted)),
        ),
        const SizedBox(height: 8),
        Center(
          child: Semantics(
            button: true,
            hint: tr(zh: '打开太阳和月亮方向', en: 'Opens sun and moon direction', zht: '開啟太陽和月亮方向', ja: '太陽と月の方角を開く', ko: '해와 달의 방향 열기', de: 'Öffnet Sonnen- und Mondrichtung', fr: 'Ouvre la direction du soleil et de la lune', es: 'Abre la dirección del sol y la luna', pt: 'Abre a direção do sol e da lua', it: 'Apre la direzione di sole e luna'),
            child: GestureDetector(
              onTap: () => push(CompassScreen(store: store, sensors: sensors)),
              child: LightDial(day: day, atMinute: a.minute, sunAz: a.sun.azimuth, sunAlt: a.sun.altitude, size: 230),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: _NextEvent(a: a, next: next),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            Container(height: 1, color: c.line),
            if (day.polarNight || day.polarDay)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: DsNote(
                  text: day.polarNight
                      ? tr(zh: '极夜：今天太阳不会升到地平线以上，所以没有日出、日落时间。', en: 'Polar night: the sun stays below the horizon today, so there is no sunrise or sunset time.', zht: '極夜：今天太陽不會升到地平線以上，所以沒有日出、日落時間。', ja: '極夜：今日は太陽が地平線より上に出ないため、日の出・日の入りの時刻はありません。', ko: '극야: 오늘은 해가 지평선 위로 뜨지 않아 일출·일몰 시각이 없습니다.', de: 'Polarnacht: Die Sonne bleibt heute unter dem Horizont, daher gibt es keinen Sonnenauf- oder -untergang.', fr: 'Nuit polaire : le soleil reste sous l’horizon aujourd’hui, il n’y a donc ni lever ni coucher.', es: 'Noche polar: hoy el sol no sale del horizonte, así que no hay salida ni puesta.', pt: 'Noite polar: hoje o sol fica abaixo do horizonte, então não há nascer nem pôr do sol.', it: 'Notte polare: oggi il sole resta sotto l’orizzonte, quindi non c’è alba né tramonto.')
                      : tr(zh: '极昼：今天太阳不会落下，所以没有日出、日落时间。', en: 'Midnight sun: the sun does not set today, so there is no sunrise or sunset time.', zht: '永晝：今天太陽不會落下，所以沒有日出、日落時間。', ja: '白夜：今日は太陽が沈まないため、日の出・日の入りの時刻はありません。', ko: '백야: 오늘은 해가 지지 않아 일출·일몰 시각이 없습니다.', de: 'Mitternachtssonne: Die Sonne geht heute nicht unter, daher gibt es keinen Sonnenauf- oder -untergang.', fr: 'Soleil de minuit : le soleil ne se couche pas aujourd’hui, il n’y a donc ni lever ni coucher.', es: 'Sol de medianoche: hoy el sol no se pone, así que no hay salida ni puesta.', pt: 'Sol da meia-noite: hoje o sol não se põe, então não há nascer nem pôr do sol.', it: 'Sole di mezzanotte: oggi il sole non tramonta, quindi non c’è alba né tramonto.'),
                ),
              ),
            ScheduleRow(tr(zh: '清晨蓝调', en: 'Blue hour AM', zht: '清晨藍調', ja: '朝のブルーアワー', ko: '아침 블루아워', de: 'Blaue Stunde morgens', fr: 'Heure bleue du matin', es: 'Hora azul (mañana)', pt: 'Hora azul (manhã)', it: 'Ora blu del mattino'), range(day, day.dawnCivil, day.goldenStartAm)),
            ScheduleRow(
                '${tr(zh: '日出', en: 'Sunrise', zht: '日出', ja: '日の出', ko: '일출', de: 'Sonnenaufgang', fr: 'Lever du soleil', es: 'Salida del sol', pt: 'Nascer do sol', it: 'Alba')}${day.sunrise.azimuth == null ? '' : ' · ${day.sunrise.azimuth!.round()}°'}', clock(day, day.sunrise.time)),
            ScheduleRow(tr(zh: '清晨黄金时段', en: 'Golden hour AM', zht: '清晨黃金時刻', ja: '朝のゴールデンアワー', ko: '아침 골든아워', de: 'Goldene Stunde morgens', fr: 'Heure dorée du matin', es: 'Hora dorada (mañana)', pt: 'Hora dourada (manhã)', it: 'Ora d’oro del mattino'), range(day, day.goldenStartAm, day.goldenEndAm)),
            ScheduleRow(
                '${tr(zh: '正午', en: 'Solar noon', zht: '正午', ja: '南中', ko: '정오', de: 'Sonnenhöchststand', fr: 'Midi solaire', es: 'Mediodía solar', pt: 'Meio-dia solar', it: 'Mezzogiorno solare')}${day.noonAltitude == null ? '' : tr(zh: ' · 最高 ${dec(day.noonAltitude!, 1)}°', en: ' · ${dec(day.noonAltitude!, 1)}° max', zht: ' · 最高 ${dec(day.noonAltitude!, 1)}°', ja: ' · 最高 ${dec(day.noonAltitude!, 1)}°', ko: ' · 최고 ${dec(day.noonAltitude!, 1)}°', de: ' · max. ${dec(day.noonAltitude!, 1)}°', fr: ' · ${dec(day.noonAltitude!, 1)}° max', es: ' · ${dec(day.noonAltitude!, 1)}° máx.', pt: ' · ${dec(day.noonAltitude!, 1)}° máx.', it: ' · ${dec(day.noonAltitude!, 1)}° max')}',
                clock(day, day.solarNoon)),
            ScheduleRow(tr(zh: '傍晚黄金时段', en: 'Golden hour PM', zht: '傍晚黃金時刻', ja: '夕方のゴールデンアワー', ko: '저녁 골든아워', de: 'Goldene Stunde abends', fr: 'Heure dorée du soir', es: 'Hora dorada (tarde)', pt: 'Hora dourada (tarde)', it: 'Ora d’oro della sera'), range(day, day.goldenStartPm, day.goldenEndPm)),
            ScheduleRow(
                '${tr(zh: '日落', en: 'Sunset', zht: '日落', ja: '日の入り', ko: '일몰', de: 'Sonnenuntergang', fr: 'Coucher du soleil', es: 'Puesta de sol', pt: 'Pôr do sol', it: 'Tramonto')}${day.sunset.azimuth == null ? '' : ' · ${day.sunset.azimuth!.round()}°'}', clock(day, day.sunset.time)),
            ScheduleRow(tr(zh: '傍晚蓝调', en: 'Blue hour PM', zht: '傍晚藍調', ja: '夕方のブルーアワー', ko: '저녁 블루아워', de: 'Blaue Stunde abends', fr: 'Heure bleue du soir', es: 'Hora azul (tarde)', pt: 'Hora azul (tarde)', it: 'Ora blu della sera'), range(day, day.goldenEndPm, day.duskCivil)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
          child: MoonLine(a: a, store: store),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Text(tr(zh: '离线星历 · 不需要网络', en: 'Offline ephemeris · No network needed', zht: '離線星曆 · 不需要網路', ja: 'オフライン天文暦 · ネット不要', ko: '오프라인 천문력 · 네트워크 불필요', de: 'Offline-Ephemeriden · kein Netz nötig', fr: 'Éphémérides hors ligne · sans réseau', es: 'Efemérides sin conexión · sin red', pt: 'Efemérides offline · sem internet', it: 'Effemeridi offline · nessuna rete'), style: sys(11, FontWeight.w400, color: c.muted)),
        ),
      ],
    );
  }
}

class _NextEvent extends StatelessWidget {
  const _NextEvent({required this.a, required this.next});
  final Almanac a;
  final ({String label, LightMoment start, LightMoment end})? next;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final n = next;
    if (n == null) {
      final d = a.day;
      final none = d.goldenStartAm.time == null && d.goldenEndAm.time == null && d.goldenStartPm.time == null && d.goldenEndPm.time == null;
      if (d.polarNight || d.polarDay || none) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            d.polarNight
                ? tr(zh: '极夜:太阳今天不会升起', en: 'Polar night: the sun does not rise today', zht: '極夜：太陽今天不會升起', ja: '極夜：今日は日が昇りません', ko: '극야: 오늘은 해가 뜨지 않습니다', de: 'Polarnacht: Die Sonne geht heute nicht auf', fr: 'Nuit polaire : le soleil ne se lève pas aujourd’hui', es: 'Noche polar: hoy no sale el sol', pt: 'Noite polar: o sol não nasce hoje', it: 'Notte polare: oggi il sole non sorge')
                : d.polarDay
                    ? tr(zh: '极昼:太阳今天不会落下', en: 'Midnight sun: the sun does not set today', zht: '永晝：太陽今天不會落下', ja: '白夜：今日は日が沈みません', ko: '백야: 오늘은 해가 지지 않습니다', de: 'Mitternachtssonne: Die Sonne geht heute nicht unter', fr: 'Soleil de minuit : le soleil ne se couche pas aujourd’hui', es: 'Sol de medianoche: hoy no se pone el sol', pt: 'Sol da meia-noite: o sol não se põe hoje', it: 'Sole di mezzanotte: oggi il sole non tramonta')
                    : tr(zh: '今天这里没有黄金时段', en: 'No golden hour here today', zht: '今天這裡沒有黃金時刻', ja: '今日はここにゴールデンアワーはありません', ko: '오늘 이곳에는 골든아워가 없습니다', de: 'Heute keine Goldene Stunde hier', fr: 'Pas d’heure dorée ici aujourd’hui', es: 'Hoy no hay hora dorada aquí', pt: 'Hoje não há hora dourada aqui', it: 'Oggi qui non c’è ora d’oro'),
            style: sys(13, FontWeight.w400, color: c.muted),
          ),
          const SizedBox(height: 2),
          Text(tr(zh: '去「规划」看看其他日子', en: 'Check other days in Plan', zht: '去「規劃」看看其他日子', ja: '「プラン」でほかの日を確認', ko: '‘계획’에서 다른 날 보기', de: 'Andere Tage unter „Planen“', fr: 'Voir d’autres jours dans Planifier', es: 'Mira otros días en Planificar', pt: 'Veja outros dias em Planejar', it: 'Guarda altri giorni in Pianifica'), style: display(24, FontWeight.w600, color: c.ink)),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr(zh: '今天的黄金时段已经过去', en: 'Today’s golden hours have passed', zht: '今天的黃金時刻已經過去', ja: '今日のゴールデンアワーは終わりました', ko: '오늘의 골든아워는 지났습니다', de: 'Die Goldenen Stunden sind für heute vorbei', fr: 'Les heures dorées sont passées pour aujourd’hui', es: 'Las horas doradas de hoy ya pasaron', pt: 'As horas douradas de hoje já passaram', it: 'Le ore d’oro di oggi sono passate'), style: sys(13, FontWeight.w400, color: c.muted)),
        const SizedBox(height: 2),
        Text(tr(zh: '去「规划」看明天', en: 'See tomorrow in Plan', zht: '去「規劃」看明天', ja: '「プラン」で明日を確認', ko: '‘계획’에서 내일 보기', de: 'Morgen unter „Planen“', fr: 'Voir demain dans Planifier', es: 'Mira mañana en Planificar', pt: 'Veja amanhã em Planejar', it: 'Guarda domani in Pianifica'), style: display(24, FontWeight.w600, color: c.ink)),
      ]);
    }
    final start = a.day.instantOf(n.start.time!);
    final end = a.day.instantOf(n.end.time!);
    final ongoing = a.isToday && start.isBefore(a.now) && end.isAfter(a.now);
    final head = !a.isToday
        ? n.label
        : ongoing
            ? tr(zh: '正在进行 · ${n.label}', en: 'Now · ${n.label}', zht: '正在進行 · ${n.label}', ja: '進行中 · ${n.label}', ko: '진행 중 · ${n.label}', de: 'Jetzt · ${n.label}', fr: 'En cours · ${n.label}', es: 'Ahora · ${n.label}', pt: 'Agora · ${n.label}', it: 'Ora · ${n.label}')
            : tr(zh: '下一个 · ${n.label}', en: 'Next · ${n.label}', zht: '下一個 · ${n.label}', ja: '次 · ${n.label}', ko: '다음 · ${n.label}', de: 'Als Nächstes · ${n.label}', fr: 'Prochaine · ${n.label}', es: 'Próxima · ${n.label}', pt: 'Próxima · ${n.label}', it: 'Prossima · ${n.label}');
    final big = !a.isToday
        ? clock(a.day, n.start.time)
        : ongoing
            ? tr(zh: '还剩 ${end.difference(a.now).inMinutes} 分钟', en: '${end.difference(a.now).inMinutes} min left', zht: '還剩 ${end.difference(a.now).inMinutes} 分鐘', ja: 'あと ${end.difference(a.now).inMinutes} 分', ko: '${end.difference(a.now).inMinutes}분 남음', de: 'Noch ${end.difference(a.now).inMinutes} min', fr: 'Encore ${end.difference(a.now).inMinutes} min', es: 'Quedan ${end.difference(a.now).inMinutes} min', pt: 'Faltam ${end.difference(a.now).inMinutes} min', it: 'Mancano ${end.difference(a.now).inMinutes} min')
            : inLabel(start.difference(a.now));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(head, style: sys(13, FontWeight.w400, color: c.muted)),
      const SizedBox(height: 2),
      Text.rich(TextSpan(children: [
        TextSpan(text: big, style: display(30, FontWeight.w600, color: c.ink, tabular: true)),
        TextSpan(
          text: ' · ${clock(a.day, ongoing ? n.end.time : n.start.time)}',
          style: display(16, FontWeight.w400, color: c.ink, tabular: true),
        ),
      ])),
    ]);
  }
}

/// "New Moon · <1% lit" and Moon details (rise/set are Pro).
class MoonLine extends StatelessWidget {
  const MoonLine({super.key, required this.a, required this.store});
  final Almanac a;
  final LocationStore store;

  Future<void> _details(BuildContext context) async {
    if (!store.pro) {
      await showPaywall(context, store, reason: tr(zh: '月升、月落和月亮方向是 Pro 功能。', en: 'Moonrise, moonset and the Moon’s direction are part of Pro.', zht: '月升、月落和月亮方向是 Pro 功能。', ja: '月の出・月の入り・月の方角は Pro の機能です。', ko: '월출, 월몰, 달의 방향은 Pro 기능입니다.', de: 'Mondaufgang, Monduntergang und Mondrichtung gehören zu Pro.', fr: 'Lever, coucher et direction de la lune font partie de Pro.', es: 'La salida, la puesta y la dirección de la luna forman parte de Pro.', pt: 'Nascer, ocaso e direção da lua fazem parte do Pro.', it: 'Sorgere, tramonto e direzione della luna fanno parte di Pro.'));
      if (!store.pro || !context.mounted) return;
    }
    final c = DsColors.of(context);
    final t = a.moonTimes;
    String fmt(DateTime? x) => x == null ? '—' : clock(a.day, x);
    await dsSheet<void>(
      context,
      title: tr(zh: '月亮', en: 'Moon', zht: '月亮', ja: '月', ko: '달', de: 'Mond', fr: 'Lune', es: 'Luna', pt: 'Lua', it: 'Luna'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ScheduleRow(tr(zh: '月相', en: 'Phase', zht: '月相', ja: '月齢', ko: '위상', de: 'Phase', fr: 'Phase', es: 'Fase', pt: 'Fase', it: 'Fase'), '${phaseLabel(a.phase.name)} · ${litLabel(a.phase)}'),
        ScheduleRow(tr(zh: '月升', en: 'Moonrise', zht: '月升', ja: '月の出', ko: '월출', de: 'Mondaufgang', fr: 'Lever de lune', es: 'Salida de la luna', pt: 'Nascer da lua', it: 'Sorgere della luna'), fmt(t.rise)),
        ScheduleRow(tr(zh: '月落', en: 'Moonset', zht: '月落', ja: '月の入り', ko: '월몰', de: 'Monduntergang', fr: 'Coucher de lune', es: 'Puesta de la luna', pt: 'Ocaso da lua', it: 'Tramonto della luna'), fmt(t.set)),
        ScheduleRow(tr(zh: '现在的方向', en: 'Direction now', zht: '現在的方向', ja: '現在の方角', ko: '현재 방향', de: 'Richtung jetzt', fr: 'Direction actuelle', es: 'Dirección ahora', pt: 'Direção agora', it: 'Direzione ora'), '${a.moon.azimuth.round()}° · ${dec(a.moon.altitude, 1)}°'),
        if (t.rise == null || t.set == null) ...[
          const SizedBox(height: 12),
          Text(
            tr(zh: '这一天月亮没有升起或落下的时刻（它整天都在地平线上方或下方），所以显示「—」。', en: 'On this day the Moon does not cross the horizon in one direction, so that time shows “—”.', zht: '這一天月亮沒有朝這個方向越過地平線，所以顯示「—」。', ja: 'この日は月が地平線をその向きに横切らないため「—」と表示されます。', ko: '이날은 달이 그 방향으로 지평선을 지나지 않아 “—”로 표시됩니다.', de: 'An diesem Tag kreuzt der Mond den Horizont nicht in diese Richtung, daher steht dort „—“.', fr: 'Ce jour-là, la lune ne franchit pas l’horizon dans ce sens, d’où le « — ».', es: 'Ese día la luna no cruza el horizonte en ese sentido, por eso se muestra «—».', pt: 'Nesse dia a lua não cruza o horizonte nesse sentido, por isso aparece “—”.', it: 'Quel giorno la luna non attraversa l’orizzonte in quel senso, quindi compare “—”.'),
            style: sys(13, FontWeight.w400, color: c.muted),
          ),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Row(children: [
      Icon(Icons.dark_mode_outlined, size: 19, color: c.ink),
      const SizedBox(width: 8),
      Expanded(child: Text('${phaseLabel(a.phase.name)} · ${litLabel(a.phase)}', style: sys(14, FontWeight.w400, color: c.ink))),
      DsLink(
        label: tr(zh: '月亮详情', en: 'Moon details', zht: '月亮詳情', ja: '月の詳細', ko: '달 상세', de: 'Monddetails', fr: 'Détails de la lune', es: 'Detalles de la luna', pt: 'Detalhes da lua', it: 'Dettagli luna'),
        color: c.ink,
        trailingIcon: Icons.chevron_right,
        onPressed: () => _details(context),
      ),
    ]);
  }
}

class NoPlace extends StatelessWidget {
  const NoPlace({super.key, required this.onSpots, this.store});
  final VoidCallback onSpots;

  /// When given, a More button reaches Settings (restore, language, Pro)
  /// before any place exists.
  final LocationStore? store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (store != null)
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store!))),
              icon: Icon(Icons.settings_outlined, color: c.muted),
            ),
          )
        else
          const SizedBox(height: 40),
        Text(tr(zh: '先选一个地方', en: 'Pick a place first', zht: '先選一個地方', ja: 'まず場所を選んでください', ko: '먼저 장소를 고르세요', de: 'Wähle zuerst einen Ort', fr: 'Choisissez d’abord un lieu', es: 'Elige primero un lugar', pt: 'Escolha um local primeiro', it: 'Scegli prima un luogo'), style: display(28, FontWeight.w600, color: c.ink)),
        const SizedBox(height: 10),
        Text(
          tr(zh: '用当前位置，或输入机位的经纬度。光线全部在这台手机上计算。', en: 'Use your current location or enter a spot’s coordinates. The light is calculated on this phone.', zht: '用目前位置，或輸入機位的經緯度。光線全部在這台手機上計算。', ja: '現在地を使うか、スポットの座標を入力します。光の計算はすべてこの端末で行います。', ko: '현재 위치를 쓰거나 촬영지 좌표를 입력하세요. 빛은 모두 이 휴대폰에서 계산됩니다.', de: 'Nutze deinen Standort oder gib die Koordinaten eines Spots ein. Das Licht wird auf diesem Telefon berechnet.', fr: 'Utilisez votre position ou saisissez les coordonnées d’un spot. La lumière est calculée sur ce téléphone.', es: 'Usa tu ubicación o escribe las coordenadas de un lugar. La luz se calcula en este teléfono.', pt: 'Use sua localização ou digite as coordenadas de um local. A luz é calculada neste celular.', it: 'Usa la tua posizione o inserisci le coordinate di un punto. La luce viene calcolata su questo telefono.'),
          style: DsText.body(c).copyWith(color: c.muted),
        ),
        const SizedBox(height: 20),
        DsButton(label: tr(zh: '选择地点', en: 'Choose a place', zht: '選擇地點', ja: '場所を選ぶ', ko: '장소 선택', de: 'Ort wählen', fr: 'Choisir un lieu', es: 'Elegir lugar', pt: 'Escolher local', it: 'Scegli luogo'), icon: Icons.location_on_outlined, onPressed: onSpots),
      ]),
    );
  }
}
