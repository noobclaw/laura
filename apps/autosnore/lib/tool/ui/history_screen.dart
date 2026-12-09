import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';
import 'home_screen.dart';
import 'paywall_screen.dart';

/// Every stored night the user can see, grouped by month. Free users see the
/// latest three; older nights are not pretended to exist behind a lock.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.store});
  final AutoSnoreStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '全部夜晚', en: 'Your nights', zht: '所有夜晚', ja: 'すべての夜', ko: '모든 밤', de: 'Deine Nächte', fr: 'Vos nuits', es: 'Tus noches', pt: 'Suas noites', it: 'Le tue notti')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final nights = store.visibleSessions;
            final children = <Widget>[
              Row(children: [
                Expanded(child: Text(tr(zh: '一晚一晚。', en: 'Night by night.', zht: '一晚一晚。', ja: '一夜ずつ。', ko: '하룻밤씩.', de: 'Nacht für Nacht.', fr: 'Nuit après nuit.', es: 'Noche a noche.', pt: 'Noite a noite.', it: 'Notte dopo notte.'), style: display(30, FontWeight.w600, height: 36, color: c.ink))),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: store.pro ? null : () => showPaywall(context, store),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      store.pro
                          ? tr(zh: 'Pro · 完整历史', en: 'Pro · full history', zht: 'Pro · 完整歷史', ja: 'Pro · 全履歴', ko: 'Pro · 전체 기록', de: 'Pro · ganzer Verlauf', fr: 'Pro · historique complet', es: 'Pro · historial completo', pt: 'Pro · histórico completo', it: 'Pro · cronologia completa')
                          : tr(zh: '免费 · 最近 ${AutoSnoreStore.freeSessionLimit} 晚', en: 'Free · last ${AutoSnoreStore.freeSessionLimit} nights', zht: '免費 · 最近 ${AutoSnoreStore.freeSessionLimit} 晚', ja: '無料 · 直近${AutoSnoreStore.freeSessionLimit}夜', ko: '무료 · 최근 ${AutoSnoreStore.freeSessionLimit}일', de: 'Gratis · letzte ${AutoSnoreStore.freeSessionLimit} Nächte', fr: 'Gratuit · ${AutoSnoreStore.freeSessionLimit} dernières nuits', es: 'Gratis · últimas ${AutoSnoreStore.freeSessionLimit} noches', pt: 'Grátis · últimas ${AutoSnoreStore.freeSessionLimit} noites', it: 'Gratis · ultime ${AutoSnoreStore.freeSessionLimit} notti'),
                      style: sys(12, FontWeight.w600, color: c.accent),
                    ),
                  ),
                ),
              ]),
            ];
            String? month;
            for (final s in nights) {
              final m = monthLine(s.startMs);
              if (m != month) {
                month = m;
                children.add(Padding(
                  padding: const EdgeInsets.only(top: 20, bottom: 2),
                  child: Text(m, style: sys(13, FontWeight.w400, color: c.muted)),
                ));
              }
              children.add(NightRow(session: s, onTap: () => openReport(context, store, s)));
            }
            if (nights.isEmpty) {
              children.add(Padding(
                padding: const EdgeInsets.only(top: 28),
                child: Text(tr(zh: '还没有记录。今晚开始第一夜。', en: 'No nights yet. Start your first one tonight.', zht: '還沒有記錄。今晚開始第一夜。', ja: 'まだ記録がありません。今夜から始めましょう。', ko: '아직 기록이 없습니다. 오늘 밤 첫 기록을 시작하세요.', de: 'Noch keine Nächte. Starte heute Abend deine erste.', fr: 'Aucune nuit pour l’instant. Lancez la première ce soir.', es: 'Aún no hay noches. Empieza la primera esta noche.', pt: 'Ainda não há noites. Comece a primeira hoje.', it: 'Ancora nessuna notte. Inizia la prima stasera.'), style: DsText.body(c).copyWith(color: c.muted)),
              ));
            }
            children
              ..add(const SizedBox(height: 24))
              ..add(DsNote(
                text: store.pro
                    ? tr(zh: '打开某一晚可以看完整时间线和事件列表。报告底部可以删除这一晚。', en: 'Open a night for its complete timeline and event list. Delete is at the end of each report.', zht: '打開某一晚可以看完整時間軸和事件列表。報告底部可以刪除這一晚。', ja: '夜を開くと、タイムライン全体とイベント一覧を見られます。削除は各レポートの最後にあります。', ko: '밤을 열면 전체 타임라인과 이벤트 목록을 볼 수 있습니다. 삭제는 각 리포트 맨 아래에 있습니다.', de: 'Öffne eine Nacht für die vollständige Zeitleiste und Ereignisliste. Löschen findest du am Ende jedes Berichts.', fr: 'Ouvrez une nuit pour voir sa chronologie complète et la liste des épisodes. La suppression est en bas de chaque rapport.', es: 'Abre una noche para ver su cronología completa y la lista de episodios. Eliminar está al final de cada informe.', pt: 'Abra uma noite para ver a linha do tempo completa e a lista de episódios. Excluir fica no fim de cada relatório.', it: 'Apri una notte per vedere la sequenza completa e l’elenco degli episodi. Elimina si trova in fondo a ogni report.')
                    : store.hiddenSessionCount > 0
                        ? tr(
                            zh: '免费版显示最近 ${AutoSnoreStore.freeSessionLimit} 晚。另外 ${store.hiddenSessionCount} 晚仍在本机,Pro 可以全部查看。',
                            en: 'Free shows the latest ${AutoSnoreStore.freeSessionLimit} nights. ${store.hiddenSessionCount} older ${store.hiddenSessionCount == 1 ? 'night is' : 'nights are'} still on this device; Pro shows them all.',
                            zht: '免費版顯示最近 ${AutoSnoreStore.freeSessionLimit} 晚。另外 ${store.hiddenSessionCount} 晚仍在本機，Pro 可以全部查看。',
                            ja: '無料版では直近${AutoSnoreStore.freeSessionLimit}夜を表示します。ほかに${store.hiddenSessionCount}夜分がこの端末に保存されており、Pro ですべて見られます。',
                            ko: '무료 버전은 최근 ${AutoSnoreStore.freeSessionLimit}일을 보여 줍니다. 이전 기록 ${store.hiddenSessionCount}일분이 이 기기에 남아 있으며, Pro에서 모두 볼 수 있습니다.',
                            de: 'Die Gratisversion zeigt die letzten ${AutoSnoreStore.freeSessionLimit} Nächte. ${store.hiddenSessionCount} ältere ${store.hiddenSessionCount == 1 ? 'Nacht ist' : 'Nächte sind'} noch auf diesem Gerät; Pro zeigt alle.',
                            fr: 'La version gratuite affiche les ${AutoSnoreStore.freeSessionLimit} dernières nuits. ${store.hiddenSessionCount} ${store.hiddenSessionCount < 2 ? 'nuit plus ancienne est' : 'nuits plus anciennes sont'} encore sur cet appareil\u00A0; Pro les affiche toutes.',
                            es: 'La versión gratuita muestra las últimas ${AutoSnoreStore.freeSessionLimit} noches. ${store.hiddenSessionCount} ${store.hiddenSessionCount == 1 ? 'noche anterior sigue' : 'noches anteriores siguen'} en este dispositivo; Pro las muestra todas.',
                            pt: 'A versão grátis mostra as últimas ${AutoSnoreStore.freeSessionLimit} noites. ${store.hiddenSessionCount} ${store.hiddenSessionCount == 1 ? 'noite mais antiga continua' : 'noites mais antigas continuam'} neste aparelho; o Pro mostra todas.',
                            it: 'La versione gratuita mostra le ultime ${AutoSnoreStore.freeSessionLimit} notti. ${store.hiddenSessionCount} ${store.hiddenSessionCount == 1 ? 'notte precedente è' : 'notti precedenti sono'} ancora su questo dispositivo; Pro le mostra tutte.',
                          )
                        : tr(
                            zh: '免费版显示最近 ${AutoSnoreStore.freeSessionLimit} 晚。Pro 显示本机保存的全部历史。',
                            en: 'Free shows the latest ${AutoSnoreStore.freeSessionLimit} nights. Pro shows every night kept on this device.',
                            zht: '免費版顯示最近 ${AutoSnoreStore.freeSessionLimit} 晚。Pro 顯示本機保存的全部記錄。',
                            ja: '無料版では直近${AutoSnoreStore.freeSessionLimit}夜を表示します。Pro ではこの端末に保存されたすべての夜を表示します。',
                            ko: '무료 버전은 최근 ${AutoSnoreStore.freeSessionLimit}일을 보여 줍니다. Pro에서는 이 기기에 저장된 모든 기록을 볼 수 있습니다.',
                            de: 'Die Gratisversion zeigt die letzten ${AutoSnoreStore.freeSessionLimit} Nächte. Pro zeigt jede auf diesem Gerät gespeicherte Nacht.',
                            fr: 'La version gratuite affiche les ${AutoSnoreStore.freeSessionLimit} dernières nuits. Pro affiche toutes les nuits conservées sur cet appareil.',
                            es: 'La versión gratuita muestra las últimas ${AutoSnoreStore.freeSessionLimit} noches. Pro muestra todas las noches guardadas en este dispositivo.',
                            pt: 'A versão grátis mostra as últimas ${AutoSnoreStore.freeSessionLimit} noites. O Pro mostra todas as noites salvas neste aparelho.',
                            it: 'La versione gratuita mostra le ultime ${AutoSnoreStore.freeSessionLimit} notti. Pro mostra tutte le notti salvate su questo dispositivo.',
                          ),
              ));
            return ListView(padding: const EdgeInsets.fromLTRB(24, 16, 24, 32), children: children);
          },
        ),
      ),
    );
  }
}
