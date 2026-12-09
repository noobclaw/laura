import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../models.dart';
import '../recording_screen.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';
import 'history_screen.dart';
import 'paywall_screen.dart';
import 'report_screen.dart';
import 'ridge.dart';
import 'settings_screen.dart';
import 'trends_screen.dart';

void openReport(BuildContext context, AutoSnoreStore store, SleepSession s) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReportScreen(session: s, store: store)));

void openTrends(BuildContext context, AutoSnoreStore store) {
  if (!store.pro) {
    showPaywall(context, store,
        reason: tr(zh: '跨夜趋势是 Pro 功能。', en: 'Night-to-night trends are part of Pro.', zht: '跨夜趨勢是 Pro 功能。', ja: '夜ごとの推移は Pro の機能です。', ko: '밤별 추이는 Pro 기능입니다.', de: 'Der Verlauf über Nächte gehört zu Pro.', fr: 'Les tendances nuit après nuit font partie de Pro.', es: 'Las tendencias entre noches son parte de Pro.', pt: 'As tendências entre noites fazem parte do Pro.', it: 'L’andamento notte per notte fa parte di Pro.'));
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrendsScreen(store: store)));
}

/// Home: last night's ridge, the three most recent nights and one primary
/// action — Start night recording.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});
  final AutoSnoreStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AutoSnoreStore get store => widget.store;

  /// A double tap used to open two recording screens, each grabbing the mic.
  bool _starting = false;

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      if (!store.briefingSeen) {
        final go = await dsSheet<bool>(
          context,
          title: tr(zh: '睡前三件事', en: 'Three things before you sleep', zht: '睡前三件事', ja: '寝る前の3つのこと', ko: '잠들기 전 세 가지', de: 'Drei Dinge vor dem Schlafen', fr: 'Trois choses avant de dormir', es: 'Tres cosas antes de dormir', pt: 'Três coisas antes de dormir', it: 'Tre cose prima di dormire'),
          builder: (ctx) => const _Briefing(),
        );
        if (go != true || !mounted) return;
        store.markBriefingSeen();
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordingScreen(store: store)));
    } finally {
      _starting = false;
    }
  }

  void _more() {
    final c = DsColors.of(context);
    dsSheet<void>(
      context,
      title: tr(zh: '更多', en: 'More', zht: '更多', ja: 'その他', ko: '더 보기', de: 'Mehr', fr: 'Plus', es: 'Más', pt: 'Mais', it: 'Altro'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        DsRow(
          title: tr(zh: '全部夜晚', en: 'Your nights', zht: '所有夜晚', ja: 'すべての夜', ko: '모든 밤', de: 'Deine Nächte', fr: 'Vos nuits', es: 'Tus noches', pt: 'Suas noites', it: 'Le tue notti'),
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () {
            Navigator.pop(ctx);
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => HistoryScreen(store: store)));
          },
        ),
        DsRow(
          title: tr(zh: '跨夜趋势', en: 'Night-to-night trends', zht: '跨夜趨勢', ja: '夜ごとの推移', ko: '밤별 추이', de: 'Verlauf über Nächte', fr: 'Tendances nuit après nuit', es: 'Tendencias entre noches', pt: 'Tendências entre noites', it: 'Andamento notte per notte'),
          subtitle: store.pro ? null : 'Pro',
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () {
            Navigator.pop(ctx);
            openTrends(context, store);
          },
        ),
        DsRow(
          title: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () {
            Navigator.pop(ctx);
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store)));
          },
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            if (!store.loaded) return const SizedBox.shrink();
            if (store.recoveredOnLaunch) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                store.acknowledgeRecovery();
                dsToast(
                  context,
                  tr(
                    zh: '上次记录没有正常结束,已按最后一次保存的进度找回,标为「提前结束」。',
                    en: 'Last night did not end normally. It was restored from its last checkpoint and marked “ended early”.',
                    zht: '上次記錄沒有正常結束，已按最後一次儲存的進度找回，並標為「提前結束」。',
                    ja: '前回の記録は正常に終了しませんでした。最後に保存した時点から復元し、「途中で終了」と表示しています。',
                    ko: '지난 기록이 정상적으로 끝나지 않았습니다. 마지막 저장 시점에서 복구했으며 ‘일찍 종료됨’으로 표시했습니다.',
                    de: 'Die letzte Nacht wurde nicht normal beendet. Sie wurde vom letzten Zwischenstand wiederhergestellt und als „vorzeitig beendet“ markiert.',
                    fr: 'La dernière nuit ne s’est pas terminée normalement. Elle a été restaurée depuis le dernier point de sauvegarde et marquée «\u00A0terminée tôt\u00A0».',
                    es: 'La última noche no terminó con normalidad. Se restauró desde el último punto guardado y se marcó como «terminada antes».',
                    pt: 'A última noite não terminou normalmente. Ela foi restaurada do último ponto salvo e marcada como “encerrada antes”.',
                    it: 'L’ultima notte non è terminata normalmente. È stata ripristinata dall’ultimo salvataggio e segnata come «terminata prima».',
                  ),
                  long: true,
                );
              });
            }
            final last = store.sessions.isEmpty ? null : store.sessions.first;
            final recent = store.visibleSessions.take(3).toList();
            return Column(children: [
              SizedBox(
                height: 56,
                child: Row(children: [
                  const SizedBox(width: 24),
                  Expanded(child: Text('AutoSnore', style: display(20, FontWeight.w400, color: c.ink))),
                  IconButton(
                    tooltip: tr(zh: '更多', en: 'More', zht: '更多', ja: 'その他', ko: '더 보기', de: 'Mehr', fr: 'Plus', es: 'Más', pt: 'Mais', it: 'Altro'),
                    onPressed: _more,
                    icon: Icon(Icons.more_horiz, color: c.muted),
                  ),
                  const SizedBox(width: 10),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 12),
                  children: [
                    Text(todayLine(DateTime.now()), style: sys(13, FontWeight.w400, color: c.muted)),
                    const SizedBox(height: 10),
                    Text(
                      last == null
                          ? tr(zh: '今晚开始第一夜。', en: 'Your first night starts here.', zht: '今晚開始第一夜。', ja: '最初の夜はここから。', ko: '첫 기록은 여기서 시작됩니다.', de: 'Deine erste Nacht beginnt hier.', fr: 'Votre première nuit commence ici.', es: 'Tu primera noche empieza aquí.', pt: 'Sua primeira noite começa aqui.', it: 'La tua prima notte inizia qui.')
                          : tr(zh: '昨晚的样子。', en: 'Last night’s pattern.', zht: '昨晚的樣子。', ja: '昨夜のパターン。', ko: '지난밤의 패턴.', de: 'So war die letzte Nacht.', fr: 'Votre dernière nuit.', es: 'Así fue tu última noche.', pt: 'Como foi sua última noite.', it: 'Com’è andata l’ultima notte.'),
                      style: display(30, FontWeight.w600, height: 36, color: c.ink),
                    ),
                    const SizedBox(height: 24),
                    if (last != null) _LastNightCard(session: last, onOpen: () => openReport(context, store, last)) else _FirstNight(),
                    if (recent.isNotEmpty) ...[
                      const SizedBox(height: 30),
                      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                        Expanded(child: Text(tr(zh: '最近几晚', en: 'Recent nights', zht: '最近幾晚', ja: '最近の夜', ko: '최근 기록', de: 'Letzte Nächte', fr: 'Nuits récentes', es: 'Noches recientes', pt: 'Noites recentes', it: 'Notti recenti'), style: display(20, FontWeight.w600, color: c.ink))),
                        DsLink(
                          label: tr(zh: '历史', en: 'History', zht: '歷史', ja: '履歴', ko: '기록', de: 'Verlauf', fr: 'Historique', es: 'Historial', pt: 'Histórico', it: 'Cronologia'),
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HistoryScreen(store: store))),
                        ),
                      ]),
                      const SizedBox(height: 4),
                      for (final s in recent) NightRow(session: s, onTap: () => openReport(context, store, s)),
                      const SizedBox(height: 16),
                      if (!store.pro)
                      Text(
                        tr(
                          zh: '免费版显示最近 ${AutoSnoreStore.freeSessionLimit} 晚。不保存任何音频。',
                          en: 'Free shows ${AutoSnoreStore.freeSessionLimit} nights. No audio is kept.',
                          zht: '免費版顯示最近 ${AutoSnoreStore.freeSessionLimit} 晚。不儲存任何音訊。',
                          ja: '無料版では直近${AutoSnoreStore.freeSessionLimit}夜を表示します。音声は保存しません。',
                          ko: '무료 버전은 최근 ${AutoSnoreStore.freeSessionLimit}일을 보여 줍니다. 오디오는 저장하지 않습니다.',
                          de: 'Gratisversion: letzte ${AutoSnoreStore.freeSessionLimit} Nächte. Es wird kein Audio gespeichert.',
                          fr: 'Version gratuite\u00A0: ${AutoSnoreStore.freeSessionLimit} dernières nuits. Aucun audio n’est conservé.',
                          es: 'Versión gratuita: últimas ${AutoSnoreStore.freeSessionLimit} noches. No se guarda audio.',
                          pt: 'Versão grátis: últimas ${AutoSnoreStore.freeSessionLimit} noites. Nenhum áudio é salvo.',
                          it: 'Versione gratuita: ultime ${AutoSnoreStore.freeSessionLimit} notti. Nessun audio viene salvato.',
                        ),
                        style: sys(12, FontWeight.w400, color: c.muted),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
                child: DsButton(
                  label: tr(zh: '开始记录今晚', en: 'Start night recording', zht: '開始記錄今晚', ja: '今夜の記録を開始', ko: '오늘 밤 기록 시작', de: 'Nachtaufzeichnung starten', fr: 'Démarrer l’enregistrement', es: 'Iniciar registro nocturno', pt: 'Iniciar registro noturno', it: 'Avvia registrazione notturna'),
                  icon: Icons.mic_none_rounded,
                  onPressed: _start,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: DsLink(
                  label: store.pro ? tr(zh: '查看趋势', en: 'See trends', zht: '查看趨勢', ja: '推移を見る', ko: '추이 보기', de: 'Verlauf ansehen', fr: 'Voir les tendances', es: 'Ver tendencias', pt: 'Ver tendências', it: 'Vedi andamento') : tr(zh: '查看趋势 · Pro', en: 'See trends · Pro', zht: '查看趨勢 · Pro', ja: '推移を見る · Pro', ko: '추이 보기 · Pro', de: 'Verlauf ansehen · Pro', fr: 'Voir les tendances · Pro', es: 'Ver tendencias · Pro', pt: 'Ver tendências · Pro', it: 'Vedi andamento · Pro'),
                  onPressed: () => openTrends(context, store),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _LastNightCard extends StatelessWidget {
  const _LastNightCard({required this.session, required this.onOpen});
  final SleepSession session;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(tr(zh: '昨晚', en: 'Last night', zht: '昨晚', ja: '昨夜', ko: '지난밤', de: 'Letzte Nacht', fr: 'Dernière nuit', es: 'Última noche', pt: 'Última noite', it: 'Ultima notte'), style: display(19, FontWeight.w500, color: c.ink))),
          BandTag(session: session),
        ]),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 42),
          child: NightRidge(session: session, height: 80, labelSize: 9),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: Text(
              tr(
                zh: '${session.snoreCount} 次 · ${hm(session.listenedMs)}',
                en: '${eventsWord(session.snoreCount)} · ${hm(session.listenedMs)}',
                zht: '${eventsWord(session.snoreCount)} · ${hm(session.listenedMs)}',
                ja: '${eventsWord(session.snoreCount)} · ${hm(session.listenedMs)}',
                ko: '${eventsWord(session.snoreCount)} · ${hm(session.listenedMs)}',
                de: '${eventsWord(session.snoreCount)} · ${hm(session.listenedMs)}',
                fr: '${eventsWord(session.snoreCount)} · ${hm(session.listenedMs)}',
                es: '${eventsWord(session.snoreCount)} · ${hm(session.listenedMs)}',
                pt: '${eventsWord(session.snoreCount)} · ${hm(session.listenedMs)}',
                it: '${eventsWord(session.snoreCount)} · ${hm(session.listenedMs)}',
              ),
              style: sys(14, FontWeight.w400, color: c.muted, tabular: true),
            ),
          ),
          DsLink(label: tr(zh: '打开报告', en: 'Open report', zht: '打開報告', ja: 'レポートを開く', ko: '리포트 열기', de: 'Bericht öffnen', fr: 'Ouvrir le rapport', es: 'Abrir informe', pt: 'Abrir relatório', it: 'Apri report'), trailingIcon: Icons.chevron_right, onPressed: onOpen),
        ]),
      ]),
    );
  }
}

/// "Mild · 18/100" pill.
class BandTag extends StatelessWidget {
  const BandTag({super.key, required this.session});
  final SleepSession session;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(999)),
      child: Text('${bandWord(session.band)} · ${session.score}/100',
          style: sys(12, FontWeight.w600, color: c.accent, tabular: true)),
    );
  }
}

class NightRow extends StatelessWidget {
  const NightRow({super.key, required this.session, required this.onTap});
  final SleepSession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [
          Expanded(
            flex: 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(nightRange(session), style: display(16, FontWeight.w400, color: c.ink))),
                if (session.endedEarly) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.timelapse, size: 15, color: c.muted, semanticLabel: tr(zh: '提前结束', en: 'Ended early', zht: '提前結束', ja: '途中で終了', ko: '일찍 종료됨', de: 'Vorzeitig beendet', fr: 'Terminée tôt', es: 'Terminada antes', pt: 'Encerrada antes', it: 'Terminata prima')),
                ],
              ]),
              const SizedBox(height: 6),
              Text(nightSummary(session), style: sys(13, FontWeight.w400, color: c.muted, tabular: true)),
            ]),
          ),
          Expanded(
            flex: 3,
            child: Text(hm(session.listenedMs), style: sys(14, FontWeight.w400, color: c.muted, tabular: true)),
          ),
          Icon(Icons.chevron_right, color: c.ink, size: 22),
        ]),
      ),
    );
  }
}

class _FirstNight extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget step(IconData i, String t) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: 20, color: c.accent),
            const SizedBox(width: 12),
            Expanded(child: Text(t, style: sys(15, FontWeight.w400, height: 21, color: c.ink))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        step(Icons.bedtime_outlined, tr(zh: '睡前把手机放在床头、接上电源。', en: 'Put the phone by your bed and keep it charging.', zht: '睡前把手機放在床邊並接上電源。', ja: '寝る前にスマホを枕元に置き、充電しておきます。', ko: '잠들기 전에 휴대폰을 침대 옆에 두고 충전기에 연결하세요.', de: 'Leg das Telefon ans Bett und lass es laden.', fr: 'Posez le téléphone près du lit, en charge.', es: 'Deja el teléfono junto a la cama, cargando.', pt: 'Deixe o celular perto da cama, carregando.', it: 'Metti il telefono accanto al letto, in carica.')),
        step(Icons.mic_none_rounded, tr(zh: '点「开始记录今晚」。响度在本机分析,不保存音频。', en: 'Tap Start night recording. Loudness is analysed on the phone; no audio is kept.', zht: '點「開始記錄今晚」。響度在本機分析，不儲存音訊。', ja: '「今夜の記録を開始」をタップ。音量は端末内で解析し、音声は保存しません。', ko: '‘오늘 밤 기록 시작’을 누르세요. 소리 크기는 휴대폰에서 분석하며 오디오는 저장하지 않습니다.', de: 'Tippe auf „Nachtaufzeichnung starten“. Die Lautstärke wird auf dem Telefon analysiert; kein Audio wird gespeichert.', fr: 'Touchez «\u00A0Démarrer l’enregistrement\u00A0». Le volume est analysé sur le téléphone\u00A0; aucun audio n’est conservé.', es: 'Toca «Iniciar registro nocturno». El volumen se analiza en el teléfono; no se guarda audio.', pt: 'Toque em “Iniciar registro noturno”. O volume é analisado no celular; nenhum áudio é salvo.', it: 'Tocca «Avvia registrazione notturna». Il volume viene analizzato sul telefono; nessun audio viene salvato.')),
        step(Icons.wb_twilight, tr(zh: '早上这里会出现昨晚的鼾声图。', en: 'In the morning, last night’s pattern appears here.', zht: '早上這裡會出現昨晚的鼾聲圖。', ja: '朝になると、ここに昨夜のパターンが表示されます。', ko: '아침이 되면 여기에 지난밤의 패턴이 나타납니다.', de: 'Am Morgen erscheint hier das Muster der Nacht.', fr: 'Le matin, le profil de la nuit s’affiche ici.', es: 'Por la mañana, aquí aparece el patrón de la noche.', pt: 'De manhã, o padrão da noite aparece aqui.', it: 'Al mattino, qui compare l’andamento della notte.')),
      ]),
    );
  }
}

class _Briefing extends StatelessWidget {
  const _Briefing();

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final ios = Platform.isIOS;
    Widget item(IconData icon, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
              child: Icon(icon, color: c.accent, size: 21),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: display(16, FontWeight.w500, color: c.ink)),
                const SizedBox(height: 3),
                Text(body, style: sys(13, FontWeight.w400, height: 19, color: c.muted)),
              ]),
            ),
          ]),
        );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      item(Icons.power_outlined, tr(zh: '插上电', en: 'Plug it in', zht: '接上電源', ja: '充電する', ko: '충전기 연결', de: 'Ans Ladekabel', fr: 'Branchez-le', es: 'Enchúfalo', pt: 'Ligue na tomada', it: 'Mettilo in carica'),
          tr(zh: '整夜收音会耗电,别让手机半夜关机。', en: 'Listening all night uses battery; don’t let the phone die at 3 am.', zht: '整夜收音會耗電，別讓手機在半夜關機。', ja: 'ひと晩中の収音は電池を使います。夜中に電源が切れないようにしましょう。', ko: '밤새 소리를 들으면 배터리가 소모됩니다. 새벽에 꺼지지 않게 하세요.', de: 'Die ganze Nacht zuhören kostet Akku; lass das Telefon nicht um 3 Uhr ausgehen.', fr: 'Écouter toute la nuit consomme de la batterie\u00A0; évitez la panne à 3 h du matin.', es: 'Escuchar toda la noche gasta batería; que no se apague a las 3 de la mañana.', pt: 'Ouvir a noite toda gasta bateria; não deixe o celular desligar às 3 da manhã.', it: 'Ascoltare tutta la notte consuma batteria; non farlo spegnere alle 3 di notte.')),
      item(
        ios ? Icons.lock_outline : Icons.brightness_low_outlined,
        ios ? tr(zh: '可以锁屏', en: 'You can lock the screen', zht: '可以鎖定螢幕', ja: '画面をロックしてOK', ko: '화면을 잠가도 됩니다', de: 'Du kannst sperren', fr: 'Vous pouvez verrouiller', es: 'Puedes bloquear la pantalla', pt: 'Pode bloquear a tela', it: 'Puoi bloccare lo schermo') : tr(zh: '屏幕会保持常亮', en: 'The screen stays on', zht: '螢幕會保持常亮', ja: '画面は点灯したまま', ko: '화면이 켜진 채로 유지됩니다', de: 'Der Bildschirm bleibt an', fr: 'L’écran reste allumé', es: 'La pantalla sigue encendida', pt: 'A tela fica ligada', it: 'Lo schermo resta acceso'),
        ios
            ? tr(zh: '记录在后台继续。屏幕朝下放在床头即可。', en: 'Recording continues in the background. Put the phone face down on the nightstand.', zht: '記錄會在背景繼續。把手機螢幕朝下放在床頭即可。', ja: '記録はバックグラウンドで続きます。画面を下にして枕元に置いてください。', ko: '기록은 백그라운드에서 계속됩니다. 화면이 아래로 가게 침대 옆에 두세요.', de: 'Die Aufzeichnung läuft im Hintergrund weiter. Leg das Telefon mit dem Display nach unten auf den Nachttisch.', fr: 'L’enregistrement continue en arrière-plan. Posez le téléphone écran vers le bas sur la table de nuit.', es: 'El registro continúa en segundo plano. Deja el teléfono boca abajo en la mesita de noche.', pt: 'O registro continua em segundo plano. Deixe o celular com a tela para baixo no criado-mudo.', it: 'La registrazione continua in background. Appoggia il telefono a faccia in giù sul comodino.')
            : tr(zh: '安卓不能后台录音,App 会让屏幕常亮。别按电源键锁屏(会结束记录),把亮度调到最低,屏幕朝下放。', en: 'Android can’t record in the background, so the screen stays awake. Don’t press the power button (that ends the night); turn brightness down and lay it face down.', zht: 'Android 無法在背景錄音，所以螢幕會保持常亮。別按電源鍵（會結束記錄），把亮度調到最低並將螢幕朝下放。', ja: 'Android ではバックグラウンドで録音できないため、画面は点灯したままになります。電源ボタンは押さず（記録が終了します）、明るさを下げて画面を下にして置いてください。', ko: 'Android에서는 백그라운드 녹음이 안 되므로 화면이 켜진 상태로 유지됩니다. 전원 버튼은 누르지 말고(기록이 끝납니다) 밝기를 낮춘 뒤 화면이 아래로 가게 두세요.', de: 'Android kann nicht im Hintergrund aufnehmen, daher bleibt der Bildschirm an. Drück nicht die Ein/Aus-Taste (das beendet die Nacht); dreh die Helligkeit herunter und leg es mit dem Display nach unten hin.', fr: 'Android ne peut pas enregistrer en arrière-plan, l’écran reste donc allumé. N’appuyez pas sur le bouton d’alimentation (cela met fin à la nuit)\u00A0; baissez la luminosité et posez-le écran vers le bas.', es: 'Android no puede grabar en segundo plano, así que la pantalla sigue encendida. No pulses el botón de encendido (termina la noche); baja el brillo y déjalo boca abajo.', pt: 'O Android não grava em segundo plano, então a tela fica ligada. Não aperte o botão liga/desliga (isso encerra a noite); diminua o brilho e deixe a tela para baixo.', it: 'Android non può registrare in background, quindi lo schermo resta acceso. Non premere il tasto di accensione (termina la notte); abbassa la luminosità e appoggialo a faccia in giù.'),
      ),
      item(
        Icons.do_not_disturb_on_outlined,
        tr(zh: '打开勿扰', en: 'Turn on Do Not Disturb', zht: '開啟勿擾模式', ja: 'おやすみモードをオン', ko: '방해 금지 모드 켜기', de: 'Nicht stören aktivieren', fr: 'Activez Ne pas déranger', es: 'Activa No molestar', pt: 'Ative o Não perturbe', it: 'Attiva Non disturbare'),
        ios
            ? tr(zh: '来电会打断录音,通话结束后自动继续,中断时段会标出来。', en: 'A call interrupts listening; it resumes afterwards and the gap is shown in the report.', zht: '來電會中斷收音，通話結束後會自動繼續，中斷的時段會在報告中標出。', ja: '電話がかかると収音が中断されます。通話後は自動で再開し、中断した時間はレポートに表示されます。', ko: '전화가 오면 듣기가 중단됩니다. 통화 후 자동으로 다시 시작되며, 중단된 시간은 리포트에 표시됩니다.', de: 'Ein Anruf unterbricht das Zuhören; danach geht es weiter, und die Lücke steht im Bericht.', fr: 'Un appel interrompt l’écoute\u00A0; elle reprend ensuite et la coupure figure dans le rapport.', es: 'Una llamada interrumpe la escucha; luego se reanuda y la pausa aparece en el informe.', pt: 'Uma ligação interrompe a escuta; depois ela é retomada e a pausa aparece no relatório.', it: 'Una chiamata interrompe l’ascolto; poi riprende e la pausa compare nel report.')
            : tr(zh: '切到别的 App 或接电话会结束今晚的记录(已录部分保留)。', en: 'Switching apps or taking a call ends the night (what was recorded is kept).', zht: '切換到其他 App 或接聽電話會結束今晚的記錄（已記錄的部分會保留）。', ja: '他のアプリに切り替えたり電話に出たりすると、今夜の記録は終了します（それまでの記録は残ります）。', ko: '다른 앱으로 전환하거나 전화를 받으면 오늘 밤 기록이 끝납니다(기록된 부분은 유지됩니다).', de: 'App-Wechsel oder ein Anruf beenden die Nacht (das bisher Aufgezeichnete bleibt erhalten).', fr: 'Changer d’app ou prendre un appel met fin à la nuit (ce qui a été enregistré est conservé).', es: 'Cambiar de app o atender una llamada termina la noche (lo registrado se conserva).', pt: 'Trocar de app ou atender uma ligação encerra a noite (o que foi registrado é mantido).', it: 'Cambiare app o rispondere a una chiamata termina la notte (quanto registrato viene conservato).'),
      ),
      const SizedBox(height: 6),
      DsButton(label: tr(zh: '知道了,开始记录', en: 'Got it, start recording', zht: '知道了，開始記錄', ja: 'OK、記録を開始', ko: '확인, 기록 시작', de: 'Verstanden, los geht’s', fr: 'Compris, c’est parti', es: 'Entendido, empezar', pt: 'Entendi, começar', it: 'Ok, inizia'), onPressed: () => Navigator.pop(context, true)),
    ]);
  }
}
