
import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../astro.dart';
import '../location_store.dart';
import 'almanac.dart';
import 'dial.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'home_shell.dart';
import 'paywall_screen.dart';
import 'share_screen.dart';

/// Plan the light for another date: a week strip, the full calendar, the
/// date's dial and the next seven days. Dates other than today are Pro; the
/// chosen place and date survive the paywall.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key, required this.store, required this.onSpots});
  final LocationStore store;
  final VoidCallback onSpots;

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  late DateTime _date = _today;

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  LocationStore get store => widget.store;

  Future<void> _choose(DateTime d) async {
    if (d != _today && !store.pro) {
      await showPaywall(context, store,
          reason: tr(zh: '规划今天以外的日期是 Pro 功能。地点和日期都会保留。', en: 'Planning dates other than today is part of Pro. Your place and date stay selected.', zht: '規劃今天以外的日期是 Pro 功能。地點和日期都會保留。', ja: '今日以外の日付の計画は Pro の機能です。場所と日付はそのままです。', ko: '오늘 외의 날짜 계획은 Pro 기능입니다. 장소와 날짜는 그대로 유지됩니다.', de: 'Andere Tage als heute zu planen gehört zu Pro. Ort und Datum bleiben ausgewählt.', fr: 'Planifier d’autres dates qu’aujourd’hui fait partie de Pro. Le lieu et la date restent sélectionnés.', es: 'Planificar otras fechas forma parte de Pro. El lugar y la fecha se mantienen.', pt: 'Planejar outras datas faz parte do Pro. O local e a data continuam selecionados.', it: 'Pianificare date diverse da oggi fa parte di Pro. Luogo e data restano selezionati.'));
      if (!store.pro || !mounted) return;
    }
    setState(() => _date = d);
    // Counted at most once a day: flicking through dates in one sitting is
    // not three separate times the app helped.
    noteCoreActionOncePerDay();
  }

  Future<void> _calendar() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked != null) await _choose(DateTime(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final a = Almanac.of(store, date: _date);
    if (a == null) return NoPlace(onSpots: widget.onSpots, store: store);
    final strip = [for (var i = 0; i < 7; i++) _today.add(Duration(days: i))];
    final week = [for (var i = 0; i < 7; i++) _date.add(Duration(days: i))];
    return Column(children: [
      _bar(context, c),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Row(children: [
              Expanded(child: Text(monthYear(_date), style: display(20, FontWeight.w600, color: c.ink))),
              DsLink(label: tr(zh: '日历', en: 'Calendar', zht: '日曆', ja: 'カレンダー', ko: '달력', de: 'Kalender', fr: 'Calendrier', es: 'Calendario', pt: 'Calendário', it: 'Calendario'), icon: Icons.calendar_today_outlined, color: c.ink, onPressed: _calendar),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              for (var i = 0; i < strip.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Semantics(
                    selected: strip[i] == _date,
                    button: true,
                    label: weekdayDay(strip[i]),
                    child: GestureDetector(
                      onTap: () => _choose(strip[i]),
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: strip[i] == _date ? c.soft : c.paper,
                          borderRadius: BorderRadius.circular(DsRadius.control),
                          border: Border.all(color: strip[i] == _date ? c.ink : c.line, width: strip[i] == _date ? 1.5 : 1),
                        ),
                        child: Text('${strip[i].day}', style: sys(14, FontWeight.w500, color: c.ink, tabular: true)),
                      ),
                    ),
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 10),
            Text('${placeName(store)} · ${zoneLabel(a.day)}', style: sys(11, FontWeight.w400, color: c.muted)),
            const SizedBox(height: 8),
            Center(child: LightDial(day: a.day, atMinute: a.minute, sunAz: a.sun.azimuth, sunAlt: a.sun.altitude, size: 220)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text(tr(zh: '接下来七天', en: 'Next seven days', zht: '接下來七天', ja: 'この先 7 日間', ko: '앞으로 7일', de: 'Die nächsten 7 Tage', fr: 'Les 7 prochains jours', es: 'Próximos 7 días', pt: 'Próximos 7 dias', it: 'Prossimi 7 giorni'), style: display(18, FontWeight.w600, color: c.ink))),
              if (!store.pro)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
                  child: Text('Pro', style: sys(11, FontWeight.w600, color: c.ink)),
                ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(flex: 3, child: Text(tr(zh: '日期', en: 'Date', zht: '日期', ja: '日付', ko: '날짜', de: 'Datum', fr: 'Date', es: 'Fecha', pt: 'Data', it: 'Data'), style: sys(12, FontWeight.w400, color: c.muted))),
              Expanded(flex: 5, child: Text(tr(zh: '傍晚黄金时段', en: 'Golden hour PM', zht: '傍晚黃金時刻', ja: '夕方のゴールデンアワー', ko: '저녁 골든아워', de: 'Goldene Stunde abends', fr: 'Heure dorée du soir', es: 'Hora dorada (tarde)', pt: 'Hora dourada (tarde)', it: 'Ora d’oro della sera'), textAlign: TextAlign.center, style: sys(12, FontWeight.w400, color: c.muted))),
              Expanded(flex: 3, child: Text(tr(zh: '日落', en: 'Sunset', zht: '日落', ja: '日の入り', ko: '일몰', de: 'Sonnenuntergang', fr: 'Coucher du soleil', es: 'Puesta de sol', pt: 'Pôr do sol', it: 'Tramonto'), textAlign: TextAlign.right, style: sys(12, FontWeight.w400, color: c.muted))),
            ]),
            for (final (i, d) in week.indexed)
              if (store.pro || i == 0) _weekRow(c, d) else if (i == 1) _locked(c),
            const SizedBox(height: 10),
            Text(
              tr(zh: '未来日期使用同一套离线星历计算。极昼、极夜时会显示「无日出／日落」。', en: 'Future dates use the same offline ephemeris. Polar days display “No sunrise / sunset” as appropriate.', zht: '未來日期使用同一套離線星曆計算。極晝、極夜時會顯示「無日出／日落」。', ja: '先の日付も同じオフライン天文暦で計算します。白夜・極夜の日は「日の出／日の入りなし」と表示します。', ko: '미래 날짜도 같은 오프라인 천문력으로 계산합니다. 백야·극야에는 ‘일출/일몰 없음’으로 표시됩니다.', de: 'Künftige Tage nutzen dieselben Offline-Ephemeriden. Polartage zeigen „Kein Auf-/Untergang“.', fr: 'Les dates futures utilisent les mêmes éphémérides hors ligne. Les jours polaires affichent « Pas de lever / coucher ».', es: 'Las fechas futuras usan las mismas efemérides sin conexión. Los días polares muestran «Sin salida / puesta».', pt: 'As datas futuras usam as mesmas efemérides offline. Dias polares mostram “Sem nascer / pôr do sol”.', it: 'Le date future usano le stesse effemeridi offline. I giorni polari mostrano “Nessuna alba / tramonto”.'),
              style: sys(11, FontWeight.w400, color: c.muted),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _bar(BuildContext context, DsColors c) => SizedBox(
        height: 56,
        child: Row(children: [
          const SizedBox(width: 54),
          Expanded(child: Text(tr(zh: '规划光线', en: 'Plan the light', zht: '規劃光線', ja: '光を計画', ko: '빛 계획하기', de: 'Licht planen', fr: 'Planifier la lumière', es: 'Planifica la luz', pt: 'Planeje a luz', it: 'Pianifica la luce'), textAlign: TextAlign.center, style: sys(17, FontWeight.w600, color: c.ink))),
          IconButton(
            tooltip: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareScreen(store: store, date: _date))),
            icon: Icon(Icons.ios_share, color: c.ink, size: 22),
          ),
          const SizedBox(width: 6),
        ]),
      );

  Widget _weekRow(DsColors c, DateTime d) {
    final isHere = store.activeName == LocationStore.currentLocationKey;
    final day = computeDayLight(d, store.activeLat!, store.activeLon!, deviceZone: isHere);
    // Polar night can still have a golden window (the sun peaks between
    // −4° and +6°); range() shows "—" when there is none.
    final golden = range(day, day.goldenStartPm, day.goldenEndPm);
    final sunset = day.polarDay || day.polarNight ? tr(zh: '无日落', en: 'No sunset', zht: '無日落', ja: '日の入りなし', ko: '일몰 없음', de: 'Kein Untergang', fr: 'Pas de coucher', es: 'Sin puesta', pt: 'Sem pôr do sol', it: 'Nessun tramonto') : clock(day, day.sunset.time);
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
      child: Row(children: [
        Expanded(flex: 3, child: Text(shortDay(d), style: sys(13, FontWeight.w400, color: c.ink))),
        Expanded(flex: 5, child: Text(golden, textAlign: TextAlign.center, style: display(14, FontWeight.w600, color: c.ink, tabular: true))),
        Expanded(flex: 3, child: Text(sunset, textAlign: TextAlign.right, style: display(14, FontWeight.w600, color: c.ink, tabular: true))),
      ]),
    );
  }

  Widget _locked(DsColors c) => Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
        child: Row(children: [
          Icon(Icons.lock_outline, size: 16, color: c.muted),
          const SizedBox(width: 8),
          Expanded(child: Text(tr(zh: '其余六天随 Pro 解锁', en: 'The other six days come with Pro', zht: '其餘六天隨 Pro 解鎖', ja: '残り 6 日は Pro で表示', ko: '나머지 6일은 Pro에서', de: 'Die übrigen sechs Tage mit Pro', fr: 'Les six autres jours avec Pro', es: 'Los otros seis días con Pro', pt: 'Os outros seis dias com o Pro', it: 'Gli altri sei giorni con Pro'), style: sys(13, FontWeight.w400, color: c.muted))),
          DsLink(label: tr(zh: '了解 Pro', en: 'See Pro', zht: '了解 Pro', ja: 'Pro を見る', ko: 'Pro 보기', de: 'Pro ansehen', fr: 'Voir Pro', es: 'Ver Pro', pt: 'Ver o Pro', it: 'Vedi Pro'), color: c.ink, onPressed: () => showPaywall(context, store)),
        ]),
      );
}
