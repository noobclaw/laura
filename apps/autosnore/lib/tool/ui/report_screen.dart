import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../export.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';
import 'paywall_screen.dart';
import 'ridge.dart';

/// Morning report for one night. Score is a relative snore score (lower is
/// quieter), never a sleep-quality percentage; gaps and early ends are said.
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key, required this.session, required this.store});
  final SleepSession session;
  final AutoSnoreStore store;

  Future<void> _csv(BuildContext context) async {
    if (!store.pro) {
      await showPaywall(context, store, reason: tr(zh: 'CSV 导出是 Pro 功能。', en: 'CSV export is part of Pro.', zht: 'CSV 匯出是 Pro 功能。', ja: 'CSV 書き出しは Pro の機能です。', ko: 'CSV 내보내기는 Pro 기능입니다.', de: 'Der CSV-Export gehört zu Pro.', fr: 'L’export CSV fait partie de Pro.', es: 'La exportación CSV es parte de Pro.', pt: 'A exportação CSV faz parte do Pro.', it: 'L’esportazione CSV fa parte di Pro.'));
      if (!store.pro) return;
    }
    final ok = await shareSessionCsv(session);
    if (!ok && context.mounted) {
      dsToast(context, tr(zh: '导出失败,请重试。', en: 'Export failed. Please try again.', zht: '匯出失敗，請再試一次。', ja: '書き出せませんでした。もう一度お試しください。', ko: '내보내지 못했습니다. 다시 시도하세요.', de: 'Export fehlgeschlagen. Bitte erneut versuchen.', fr: 'Échec de l’export. Veuillez réessayer.', es: 'No se pudo exportar. Inténtalo de nuevo.', pt: 'Falha na exportação. Tente novamente.', it: 'Esportazione non riuscita. Riprova.'), long: true);
    }
  }

  void _delete(BuildContext context) async {
    final c = DsColors.of(context);
    final yes = await dsSheet<bool>(
      context,
      title: tr(zh: '删除这一晚?', en: 'Delete this night?', zht: '刪除這一晚？', ja: 'この夜を削除しますか？', ko: '이 밤을 삭제할까요?', de: 'Diese Nacht löschen?', fr: 'Supprimer cette nuit\u00A0?', es: '¿Eliminar esta noche?', pt: 'Excluir esta noite?', it: 'Eliminare questa notte?'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr(zh: '报告和事件列表都会删除。可以立即撤销。', en: 'The report and its event list are removed. You can undo right after.', zht: '報告和事件列表都會刪除。刪除後可以立即復原。', ja: 'レポートとイベント一覧が削除されます。直後なら元に戻せます。', ko: '리포트와 이벤트 목록이 삭제됩니다. 바로 실행 취소할 수 있습니다.', de: 'Bericht und Ereignisliste werden entfernt. Du kannst es direkt danach rückgängig machen.', fr: 'Le rapport et la liste des épisodes seront supprimés. Vous pourrez annuler juste après.', es: 'Se eliminarán el informe y su lista de episodios. Podrás deshacerlo justo después.', pt: 'O relatório e a lista de episódios serão removidos. Você pode desfazer logo em seguida.', it: 'Il report e l’elenco degli episodi verranno rimossi. Potrai annullare subito dopo.'),
            style: sys(15, FontWeight.w400, height: 21, color: c.muted)),
        const SizedBox(height: 20),
        DsButton(label: tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina'), danger: true, secondary: true, onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 10),
        DsButton(label: tr(zh: '保留', en: 'Keep', zht: '保留', ja: '残す', ko: '유지', de: 'Behalten', fr: 'Conserver', es: 'Conservar', pt: 'Manter', it: 'Mantieni'), onPressed: () => Navigator.pop(ctx, false)),
      ]),
    );
    if (yes != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    store.deleteSession(session.id);
    Navigator.of(context).pop();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      duration: const Duration(seconds: 8),
      content: Text(tr(zh: '已删除这一晚', en: 'Night deleted', zht: '已刪除這一晚', ja: 'この夜を削除しました', ko: '이 밤을 삭제했습니다', de: 'Nacht gelöscht', fr: 'Nuit supprimée', es: 'Noche eliminada', pt: 'Noite excluída', it: 'Notte eliminata'), style: sys(14, FontWeight.w500, color: c.bg)),
      action: SnackBarAction(label: tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '元に戻す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'), textColor: c.soft, onPressed: () => store.addSession(session)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final s = session;
    final loud = s.loudest;
    Widget row(String k, String v) => Container(
          constraints: const BoxConstraints(minHeight: 50),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            Expanded(child: Text(k, style: display(15, FontWeight.w500, color: c.ink))),
            const SizedBox(width: 12),
            // Natural width at the right; long translations wrap instead of
            // overflowing.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.5),
              child: Text(v, textAlign: TextAlign.end, style: sys(15, FontWeight.w400, color: c.ink, tabular: true)),
            ),
          ]),
        );
    final byLoudness = [...s.events]..sort((a, b) => b.peakDb.compareTo(a.peakDb));
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: '晨间报告', en: 'Morning report', zht: '晨間報告', ja: '朝のレポート', ko: '아침 리포트', de: 'Morgenbericht', fr: 'Rapport du matin', es: 'Informe matutino', pt: 'Relatório da manhã', it: 'Report del mattino'),
        trailing: IconButton(
          tooltip: tr(zh: '分享报告', en: 'Share report', zht: '分享報告', ja: 'レポートを共有', ko: '리포트 공유', de: 'Bericht teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
          onPressed: () => showShareSheet(context, s),
          icon: Icon(Icons.ios_share, color: c.ink, size: 22),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
              children: [
                Text(windowLine(s), style: sys(13, FontWeight.w400, color: c.muted, tabular: true)),
                if (s.endedEarly) ...[
                  const SizedBox(height: 12),
                  DsNote(
                    icon: Icons.timelapse,
                    text: Platform.isIOS
                        ? tr(zh: '这一晚没有正常结束(App 被关闭或手机重启),报告只覆盖到最后一次保存。', en: 'This night did not end normally (the app was closed or the phone restarted). The report covers up to the last checkpoint.', zht: '這一晚沒有正常結束（App 被關閉或手機重新開機），報告只涵蓋到最後一次儲存。', ja: 'この夜は正常に終了しませんでした（アプリが終了したか、端末が再起動しました）。レポートは最後に保存した時点までです。', ko: '이 밤은 정상적으로 끝나지 않았습니다(앱이 종료되었거나 휴대폰이 재시작됨). 리포트는 마지막 저장 시점까지입니다.', de: 'Diese Nacht wurde nicht normal beendet (App geschlossen oder Telefon neu gestartet). Der Bericht reicht bis zum letzten Zwischenstand.', fr: 'Cette nuit ne s’est pas terminée normalement (app fermée ou téléphone redémarré). Le rapport s’arrête au dernier point de sauvegarde.', es: 'Esta noche no terminó con normalidad (se cerró la app o se reinició el teléfono). El informe llega hasta el último punto guardado.', pt: 'Esta noite não terminou normalmente (o app foi fechado ou o celular reiniciou). O relatório vai até o último ponto salvo.', it: 'Questa notte non è terminata normalmente (app chiusa o telefono riavviato). Il report arriva fino all’ultimo salvataggio.')
                        : tr(zh: '记录提前结束了(App 离开了前台),报告只覆盖到那一刻。', en: 'Recording ended early (the app left the foreground). The report covers up to that moment.', zht: '記錄提前結束了（App 離開了前景），報告只涵蓋到那一刻。', ja: '記録が途中で終了しました（アプリがフォアグラウンドから離れました）。レポートはその時点までです。', ko: '기록이 일찍 끝났습니다(앱이 화면에서 벗어남). 리포트는 그 시점까지입니다.', de: 'Die Aufzeichnung endete vorzeitig (die App war nicht mehr im Vordergrund). Der Bericht reicht bis zu diesem Moment.', fr: 'L’enregistrement s’est arrêté tôt (l’app a quitté le premier plan). Le rapport s’arrête à ce moment.', es: 'El registro terminó antes (la app salió del primer plano). El informe llega hasta ese momento.', pt: 'O registro terminou antes (o app saiu do primeiro plano). O relatório vai até esse momento.', it: 'La registrazione è terminata prima (l’app è uscita dal primo piano). Il report arriva fino a quel momento.'),
                  ),
                ],
                // Any booked gap is a real one (the watchdog only books
                // stalls of 5 s or more): say so, even for a short call.
                if (s.interruptedMs > 0) ...[
                  const SizedBox(height: 12),
                  DsNote(
                    icon: Icons.mic_off_outlined,
                    text: tr(
                      zh: '有 ${hm(s.interruptedMs)} 麦克风没有收到声音(来电或系统打断)。次数、占比和评分只按实际收音的时间计算;中断发生在哪一段没有记录,图上无法标出。',
                      en: 'The microphone heard nothing for ${hm(s.interruptedMs)} (a call or the system interrupted it). Counts, share and score use listened time only; when the gap happened is not recorded, so the chart cannot mark it.',
                      zht: '有 ${hm(s.interruptedMs)} 麥克風沒有收到聲音（來電或系統中斷）。次數、占比和評分只按實際收音時間計算；中斷發生在哪一段沒有記錄，所以圖上無法標出。',
                      ja: '${hm(s.interruptedMs)} の間、マイクに音が入りませんでした（電話またはシステムによる中断）。回数・割合・スコアは実際に収音した時間だけで計算しています。中断がいつ起きたかは記録されないため、グラフには表示できません。',
                      ko: '${hm(s.interruptedMs)} 동안 마이크에 소리가 들어오지 않았습니다(전화나 시스템이 중단함). 횟수, 비율, 점수는 실제로 들은 시간만으로 계산합니다. 중단 시점은 기록되지 않아 그래프에 표시할 수 없습니다.',
                      de: '${hm(s.interruptedMs)} lang hat das Mikrofon nichts gehört (Anruf oder System hat es unterbrochen). Anzahl, Anteil und Wert beziehen sich nur auf die gehörte Zeit; wann die Lücke war, wird nicht erfasst, daher kann die Grafik sie nicht zeigen.',
                      fr: 'Le micro n’a rien entendu pendant ${hm(s.interruptedMs)} (appel ou interruption du système). Nombre, part et score ne tiennent compte que du temps d’écoute\u00A0; le moment de la coupure n’est pas enregistré, le graphique ne peut donc pas l’indiquer.',
                      es: 'El micrófono no oyó nada durante ${hm(s.interruptedMs)} (una llamada o el sistema lo interrumpió). El número, la proporción y la puntuación usan solo el tiempo de escucha; no se registra cuándo ocurrió la pausa, así que el gráfico no puede marcarla.',
                      pt: 'O microfone não ouviu nada por ${hm(s.interruptedMs)} (uma ligação ou o sistema o interrompeu). Contagem, proporção e pontuação usam só o tempo de escuta; o momento da pausa não é registrado, então o gráfico não consegue marcá-lo.',
                      it: 'Il microfono non ha sentito nulla per ${hm(s.interruptedMs)} (una chiamata o il sistema l’ha interrotto). Numero, quota e punteggio usano solo il tempo di ascolto; il momento della pausa non viene registrato, quindi il grafico non può indicarlo.',
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  ScoreRing(score: s.score, size: 120),
                  const SizedBox(width: 26),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(bandWord(s.band), style: display(30, FontWeight.w600, color: c.ink)),
                      const SizedBox(height: 8),
                      Text(tr(zh: '鼾声评分 / 100', en: 'Snore score / 100', zht: '鼾聲評分 / 100', ja: 'いびきスコア / 100', ko: '코골이 점수 / 100', de: 'Schnarchwert / 100', fr: 'Score de ronflement / 100', es: 'Puntuación de ronquido / 100', pt: 'Pontuação de ronco / 100', it: 'Punteggio russamento / 100'), style: sys(13, FontWeight.w400, color: c.muted)),
                      const SizedBox(height: 3),
                      Text(tr(zh: '越低越安静。', en: 'Lower means quieter.', zht: '越低越安靜。', ja: '低いほど静かです。', ko: '낮을수록 조용합니다.', de: 'Niedriger heißt ruhiger.', fr: 'Plus bas = plus calme.', es: 'Más bajo, más tranquilo.', pt: 'Quanto menor, mais tranquila.', it: 'Più basso, più tranquillo.'), style: sys(13, FontWeight.w400, color: c.muted)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                row(tr(zh: '实际收音时长', en: 'Time listened', zht: '實際收音時長', ja: '収音時間', ko: '측정 시간', de: 'Erfasste Zeit', fr: 'Durée d’écoute', es: 'Tiempo de escucha', pt: 'Tempo de escuta', it: 'Tempo di ascolto'), hm(s.listenedMs)),
                row(tr(zh: '鼾声次数 / 指数', en: 'Snore events / index', zht: '鼾聲次數 / 指數', ja: 'いびき回数 / 指数', ko: '코골이 횟수 / 지수', de: 'Ereignisse / Index', fr: 'Épisodes / indice', es: 'Episodios / índice', pt: 'Episódios / índice', it: 'Episodi / indice'),
                    tr(zh: '${s.snoreCount} / 每小时 ${dec(s.snoreIndexPerHour)}', en: '${s.snoreCount} / ${dec(s.snoreIndexPerHour)} per h', zht: '${s.snoreCount} / 每小時 ${dec(s.snoreIndexPerHour)}', ja: '${s.snoreCount} / 1時間あたり ${dec(s.snoreIndexPerHour)}', ko: '${s.snoreCount} / 시간당 ${dec(s.snoreIndexPerHour)}', de: '${s.snoreCount} / ${dec(s.snoreIndexPerHour)} pro Std.', fr: '${s.snoreCount} / ${dec(s.snoreIndexPerHour)} par h', es: '${s.snoreCount} / ${dec(s.snoreIndexPerHour)} por h', pt: '${s.snoreCount} / ${dec(s.snoreIndexPerHour)} por h', it: '${s.snoreCount} / ${dec(s.snoreIndexPerHour)} all’ora')),
                row(tr(zh: '打鼾时长', en: 'Time snoring', zht: '打鼾時長', ja: 'いびきの時間', ko: '코골이 시간', de: 'Schnarchdauer', fr: 'Temps de ronflement', es: 'Tiempo roncando', pt: 'Tempo roncando', it: 'Tempo di russamento'), '${hm(s.totalSnoreMs)} · ${pct(s.snorePercent, 1)}'),
                row(tr(zh: '最响时刻', en: 'Loudest moment', zht: '最響時刻', ja: '最大音量の時刻', ko: '가장 큰 순간', de: 'Lautester Moment', fr: 'Moment le plus fort', es: 'Momento más fuerte', pt: 'Momento mais alto', it: 'Momento più forte'), loud == null ? '—' : '${clock(loud.startMs)} · ${dbfs(loud.peakDb)}'),
                const SizedBox(height: 26),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Expanded(child: Text(tr(zh: '整夜', en: 'Through the night', zht: '整夜', ja: 'ひと晩の流れ', ko: '밤사이', de: 'Über die Nacht', fr: 'Au fil de la nuit', es: 'A lo largo de la noche', pt: 'Ao longo da noite', it: 'Durante la notte'), style: display(20, FontWeight.w600, color: c.ink))),
                  Text(tr(zh: '实际收音 ${hm(s.listenedMs)}', en: '${hm(s.listenedMs)} listened', zht: '實際收音 ${hm(s.listenedMs)}', ja: '収音 ${hm(s.listenedMs)}', ko: '측정 ${hm(s.listenedMs)}', de: '${hm(s.listenedMs)} erfasst', fr: '${hm(s.listenedMs)} d’écoute', es: '${hm(s.listenedMs)} de escucha', pt: '${hm(s.listenedMs)} de escuta', it: '${hm(s.listenedMs)} di ascolto'), style: sys(11, FontWeight.w400, color: c.muted)),
                ]),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: NightRidge(session: s, height: 98, labelSize: 10),
                ),
                if (s.snoreCount >= 2) ...[
                  const SizedBox(height: 16),
                  _Rhythm(session: s),
                ],
                const SizedBox(height: 26),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Expanded(child: Text(tr(zh: '检测到的事件', en: 'Detected events', zht: '偵測到的事件', ja: '検出したイベント', ko: '감지된 이벤트', de: 'Erkannte Ereignisse', fr: 'Épisodes détectés', es: 'Episodios detectados', pt: 'Episódios detectados', it: 'Episodi rilevati'), style: display(20, FontWeight.w600, color: c.ink))),
                  if (s.events.isNotEmpty)
                    DsLink(
                      label: eventsWord(s.snoreCount),
                      trailingIcon: Icons.chevron_right,
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventsScreen(session: s))),
                    ),
                ]),
                const SizedBox(height: 6),
                if (s.events.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(tr(zh: '没有记录到明显的鼾声。安静的一夜。', en: 'No clear snoring was detected. A quiet night.', zht: '沒有記錄到明顯的鼾聲。安靜的一夜。', ja: 'はっきりしたいびきは検出されませんでした。静かな夜です。', ko: '뚜렷한 코골이가 감지되지 않았습니다. 조용한 밤이었습니다.', de: 'Kein deutliches Schnarchen erkannt. Eine ruhige Nacht.', fr: 'Aucun ronflement net détecté. Une nuit calme.', es: 'No se detectaron ronquidos claros. Una noche tranquila.', pt: 'Nenhum ronco claro foi detectado. Uma noite tranquila.', it: 'Nessun russamento evidente rilevato. Una notte tranquilla.'),
                        style: sys(15, FontWeight.w400, color: c.muted)),
                  )
                else
                  for (final e in byLoudness.take(3)) EventLine(event: e),
                const SizedBox(height: 18),
                Center(
                  child: DsLink(
                    label: tr(zh: '删除这一晚', en: 'Delete this night', zht: '刪除這一晚', ja: 'この夜を削除', ko: '이 밤 삭제', de: 'Diese Nacht löschen', fr: 'Supprimer cette nuit', es: 'Eliminar esta noche', pt: 'Excluir esta noite', it: 'Elimina questa notte'),
                    icon: Icons.delete_outline,
                    color: c.danger,
                    onPressed: () => _delete(context),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
            child: Row(children: [
              Expanded(child: DsButton(label: tr(zh: '分享报告', en: 'Share report', zht: '分享報告', ja: 'レポートを共有', ko: '리포트 공유', de: 'Bericht teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'), icon: Icons.ios_share, onPressed: () => showShareSheet(context, s))),
              const SizedBox(width: 12),
              Expanded(child: DsButton(label: tr(zh: '导出 CSV', en: 'Export CSV', zht: '匯出 CSV', ja: 'CSV 書き出し', ko: 'CSV 내보내기', de: 'CSV-Export', fr: 'Exporter CSV', es: 'Exportar CSV', pt: 'Exportar CSV', it: 'Esporta CSV'), icon: Icons.download_outlined, secondary: true, onPressed: () => _csv(context))),
            ]),
          ),
        ]),
      ),
    );
  }
}

class EventLine extends StatelessWidget {
  const EventLine({super.key, required this.event});
  final SnoreEvent event;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final st = sys(14, FontWeight.w400, color: c.ink, tabular: true);
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Row(children: [
        Expanded(child: Text(clock(event.startMs), style: st)),
        Expanded(child: Text(eventLength(event.durationMs), style: st, textAlign: TextAlign.center)),
        Expanded(child: Text(dbfs(event.peakDb), style: st, textAlign: TextAlign.right)),
      ]),
    );
  }
}

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key, required this.session});
  final SleepSession session;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '检测到的事件', en: 'Detected events', zht: '偵測到的事件', ja: '検出したイベント', ko: '감지된 이벤트', de: 'Erkannte Ereignisse', fr: 'Épisodes détectés', es: 'Episodios detectados', pt: 'Episódios detectados', it: 'Episodi rilevati')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Text(tr(zh: '按时间排序 · 峰值为设备相对 dBFS', en: 'In time order · peaks are device-relative dBFS', zht: '依時間排序 · 峰值為裝置相對 dBFS', ja: '時刻順 · ピークは端末相対の dBFS', ko: '시간순 · 최댓값은 기기 기준 dBFS', de: 'Zeitlich sortiert · Spitzen sind gerätebezogene dBFS', fr: 'Par ordre chronologique · pics en dBFS relatifs à l’appareil', es: 'En orden cronológico · picos en dBFS relativos al dispositivo', pt: 'Em ordem cronológica · picos em dBFS relativos ao aparelho', it: 'In ordine di tempo · picchi in dBFS relativi al dispositivo'), style: sys(13, FontWeight.w400, color: c.muted)),
            const SizedBox(height: 8),
            for (final e in session.events) EventLine(event: e),
          ],
        ),
      ),
    );
  }
}

class _Rhythm extends StatelessWidget {
  const _Rhythm({required this.session});
  final SleepSession session;

  @override
  Widget build(BuildContext context) {
    final r = session.rhythmicCount, n = session.snoreCount;
    final rhythmic = r / n >= 0.5;
    return DsNote(
      icon: rhythmic ? Icons.graphic_eq : Icons.scatter_plot_outlined,
      text: rhythmic
          ? tr(zh: '声音成规律节奏,更像持续打鼾($n 次中 $r 次成节律)。', en: 'Sounds came in a steady rhythm, more like sustained snoring ($r of $n in rhythm).', zht: '聲音呈規律節奏，比較像持續打鼾（$n 次中 $r 次成節律）。', ja: '音が一定のリズムで続いており、継続的ないびきに近いパターンです（$n回中$r回が規則的）。', ko: '소리가 일정한 리듬으로 나타나 지속적인 코골이에 가깝습니다($n회 중 $r회 규칙적).', de: 'Die Geräusche kamen in gleichmäßigem Rhythmus, eher wie anhaltendes Schnarchen ($r von $n im Rhythmus).', fr: 'Les sons suivaient un rythme régulier, plutôt comme un ronflement continu ($r sur $n en rythme).', es: 'Los sonidos siguieron un ritmo constante, más bien como ronquido sostenido ($r de $n con ritmo).', pt: 'Os sons vieram num ritmo constante, mais como ronco contínuo ($r de $n em ritmo).', it: 'I suoni avevano un ritmo regolare, più simile a un russare continuo ($r su $n ritmici).')
          : tr(zh: '声音比较零散,更像偶发的环境声($n 次中 $r 次成节律)。', en: 'Sounds were scattered, more like occasional room noise ($r of $n in rhythm).', zht: '聲音比較零散，比較像偶發的環境聲（$n 次中 $r 次成節律）。', ja: '音はばらばらで、ときどき入る周囲の物音に近いパターンです（$n回中$r回が規則的）。', ko: '소리가 흩어져 있어 가끔 들리는 주변 소음에 가깝습니다($n회 중 $r회 규칙적).', de: 'Die Geräusche waren verstreut, eher wie gelegentliche Raumgeräusche ($r von $n im Rhythmus).', fr: 'Les sons étaient dispersés, plutôt comme des bruits ambiants occasionnels ($r sur $n en rythme).', es: 'Los sonidos fueron dispersos, más bien como ruido ambiental ocasional ($r de $n con ritmo).', pt: 'Os sons foram dispersos, mais como ruído ocasional do ambiente ($r de $n em ritmo).', it: 'I suoni erano sparsi, più simili a rumori occasionali della stanza ($r su $n ritmici).'),
    );
  }
}

/// Score ring: a soft track with the score's share drawn in accent.
class ScoreRing extends StatelessWidget {
  const ScoreRing({super.key, required this.score, this.size = 120});
  final int score;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Semantics(
      label: tr(zh: '鼾声评分 $score / 100', en: 'Snore score $score out of 100', zht: '鼾聲評分 $score / 100', ja: 'いびきスコア $score / 100', ko: '코골이 점수 100점 중 $score점', de: 'Schnarchwert $score von 100', fr: 'Score de ronflement $score sur 100', es: 'Puntuación de ronquido $score de 100', pt: 'Pontuação de ronco $score de 100', it: 'Punteggio russamento $score su 100'),
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(score / 100, c.accent, c.soft),
          child: Center(child: ExcludeSemantics(child: Text('$score', style: display(size * .3, FontWeight.w500, color: c.ink, tabular: true)))),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.ink, this.track);
  final double v;
  final Color ink, track;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * .085;
    final r = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()..color = track..style = PaintingStyle.stroke..strokeWidth = w);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v.clamp(0.0, 1.0), false,
        Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = w..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.v != v || old.ink != ink;
}

// ---------------------------------------------------------------- share image

/// Share sheet: a 1080×1350 image. Date and exact times are hidden unless the
/// user turns them on; the user chooses which metrics go on the card.
Future<void> showShareSheet(BuildContext context, SleepSession s) {
  return dsSheet<void>(context, title: tr(zh: '分享报告', en: 'Share report', zht: '分享報告', ja: 'レポートを共有', ko: '리포트 공유', de: 'Bericht teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'), builder: (ctx) => _ShareBody(session: s));
}

class _ShareBody extends StatefulWidget {
  const _ShareBody({required this.session});
  final SleepSession session;

  @override
  State<_ShareBody> createState() => _ShareBodyState();
}

class _ShareBodyState extends State<_ShareBody> {
  final _key = GlobalKey();
  bool date = false, score = true, events = true, busy = false;

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1080 / 360);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/autosnore-night.png');
      await f.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
      await shareFiles(ShareParams(files: [XFile(f.path, mimeType: 'image/png')]));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) dsToast(context, tr(zh: '分享失败,请重试。', en: 'Could not share. Please try again.', zht: '分享失敗，請再試一次。', ja: '共有できませんでした。もう一度お試しください。', ko: '공유하지 못했습니다. 다시 시도하세요.', de: 'Teilen fehlgeschlagen. Bitte erneut versuchen.', fr: 'Échec du partage. Veuillez réessayer.', es: 'No se pudo compartir. Inténtalo de nuevo.', pt: 'Não foi possível compartilhar. Tente novamente.', it: 'Condivisione non riuscita. Riprova.'), long: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget toggle(String t, bool v, ValueChanged<bool> on) => SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(t, style: sys(15, FontWeight.w400, color: c.ink)),
          value: v,
          onChanged: (x) => setState(() => on(x)),
        );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: SizedBox(
          width: 180,
          height: 225,
          child: FittedBox(
            child: RepaintBoundary(
              key: _key,
              child: ShareCard(session: widget.session, showDate: date, showScore: score, showEvents: events),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      toggle(tr(zh: '显示日期和时间', en: 'Show date and times', zht: '顯示日期和時間', ja: '日付と時刻を表示', ko: '날짜와 시간 표시', de: 'Datum und Uhrzeit zeigen', fr: 'Afficher date et heures', es: 'Mostrar fecha y horas', pt: 'Mostrar data e horários', it: 'Mostra data e orari'), date, (x) => date = x),
      toggle(tr(zh: '显示评分', en: 'Show score', zht: '顯示評分', ja: 'スコアを表示', ko: '점수 표시', de: 'Wert zeigen', fr: 'Afficher le score', es: 'Mostrar puntuación', pt: 'Mostrar pontuação', it: 'Mostra punteggio'), score, (x) => score = x),
      toggle(tr(zh: '显示事件次数', en: 'Show event count', zht: '顯示事件次數', ja: 'イベント数を表示', ko: '이벤트 수 표시', de: 'Anzahl zeigen', fr: 'Afficher le nombre d’épisodes', es: 'Mostrar número de episodios', pt: 'Mostrar número de episódios', it: 'Mostra numero di episodi'), events, (x) => events = x),
      const SizedBox(height: 12),
      DsButton(label: tr(zh: '分享图片', en: 'Share image', zht: '分享圖片', ja: '画像を共有', ko: '이미지 공유', de: 'Bild teilen', fr: 'Partager l’image', es: 'Compartir imagen', pt: 'Compartilhar imagem', it: 'Condividi immagine'), icon: Icons.ios_share, onPressed: busy ? null : _share),
    ]);
  }
}

/// The 360×450 card, captured at 3× → 1080×1350. Always the light palette.
class ShareCard extends StatelessWidget {
  const ShareCard({super.key, required this.session, this.showDate = false, this.showScore = true, this.showEvents = true});
  final SleepSession session;
  final bool showDate, showScore, showEvents;

  @override
  Widget build(BuildContext context) {
    const c = DsColors.light;
    final s = session;
    return Theme(
      data: Theme.of(context).copyWith(extensions: const [DsColors.light]),
      child: Container(
        width: 360,
        height: 450,
        color: c.bg,
        padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('AutoSnore', style: display(16, FontWeight.w400, color: c.muted)),
          const SizedBox(height: 14),
          Text(showDate ? windowLine(s) : tr(zh: '一夜的样子', en: 'One night’s pattern', zht: '一夜的樣子', ja: 'ひと晩のパターン', ko: '하룻밤의 패턴', de: 'Muster einer Nacht', fr: 'Le profil d’une nuit', es: 'El patrón de una noche', pt: 'O padrão de uma noite', it: 'L’andamento di una notte'),
              style: display(22, FontWeight.w600, color: c.ink)),
          const Spacer(),
          NightRidge(session: s, height: 110, showAxis: showDate, showLoudest: showDate, labelSize: 9),
          const Spacer(),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (showScore) ...[
              Text('${s.score}', style: display(48, FontWeight.w600, height: 50, color: c.ink, tabular: true)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${bandWord(s.band)}\n${tr(zh: '鼾声评分 / 100', en: 'snore score / 100', zht: '鼾聲評分 / 100', ja: 'いびきスコア / 100', ko: '코골이 점수 / 100', de: 'Schnarchwert / 100', fr: 'score de ronflement / 100', es: 'puntuación de ronquido / 100', pt: 'pontuação de ronco / 100', it: 'punteggio russamento / 100')}', style: sys(12, FontWeight.w400, height: 16, color: c.muted)),
              ),
            ],
            const Spacer(),
            if (showEvents)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(tr(zh: '${s.snoreCount} 次事件', en: eventsWord(s.snoreCount), zht: '${s.snoreCount} 次事件', ja: eventsWord(s.snoreCount), ko: eventsWord(s.snoreCount), de: eventsWord(s.snoreCount), fr: eventsWord(s.snoreCount), es: eventsWord(s.snoreCount), pt: eventsWord(s.snoreCount), it: eventsWord(s.snoreCount)), style: sys(14, FontWeight.w600, color: c.accent)),
              ),
          ]),
          const SizedBox(height: 14),
          Text(tr(zh: '在本机分析 · 不保存音频', en: 'Analysed on the phone · no audio kept', zht: '在本機分析 · 不儲存音訊', ja: '端末内で解析 · 音声は保存しません', ko: '휴대폰에서 분석 · 오디오 저장 안 함', de: 'Auf dem Telefon analysiert · kein Audio gespeichert', fr: 'Analysé sur le téléphone · aucun audio conservé', es: 'Analizado en el teléfono · sin audio guardado', pt: 'Analisado no celular · nenhum áudio salvo', it: 'Analizzato sul telefono · nessun audio salvato'), style: sys(10, FontWeight.w400, color: c.muted)),
        ]),
      ),
    );
  }
}
