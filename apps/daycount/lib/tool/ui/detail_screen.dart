import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../models.dart';
import '../store.dart';
import 'calendar_block.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'edit_screen.dart';
import 'format.dart';
import 'share_screen.dart';

class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.store, required this.eventId});
  final EventStore store;
  final String eventId;

  void _share(BuildContext context, CountdownEvent e) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareScreen(event: e)));

  void _togglePin(BuildContext context, CountdownEvent e) {
    store.togglePin(e);
    dsToast(
      context,
      e.pinned ? tr(zh: '已置顶到首页和小组件', en: 'Pinned to home & widget', zht: '已置頂到首頁和小工具', ja: 'ホームとウィジェットに固定', ko: '홈과 위젯에 고정됨', de: 'Auf Start & Widget angeheftet', fr: 'Épinglé à l’accueil et au widget', es: 'Fijado en inicio y widget', pt: 'Fixado no início e no widget', it: 'Fissato in home e nel widget') : tr(zh: '已取消置顶', en: 'Unpinned', zht: '已取消置頂', ja: '固定を解除しました', ko: '고정 해제됨', de: 'Nicht mehr angeheftet', fr: 'Désépinglé', es: 'Ya no está fijado', pt: 'Desafixado', it: 'Non più fissato'),
      action: tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'),
      onAction: () => store.togglePin(e),
    );
  }

  Future<void> _delete(BuildContext context, CountdownEvent e) async {
    final c = DsColors.of(context);
    final title = displayTitle(e);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(zh: '删除「$title」？', en: 'Delete “$title”?', zht: '刪除「$title」？', ja: '「$title」を削除しますか？', ko: '‘$title’을(를) 삭제할까요?', de: '„$title“ löschen?', fr: 'Supprimer « $title » ?', es: '¿Eliminar «$title»?', pt: 'Excluir “$title”?', it: 'Eliminare «$title»?')),
        content: Text(tr(
          zh: '这个日子会从首页和小组件上移除。',
          en: 'This day will be removed from your home and your widget.',
          zht: '這個日子會從首頁和小工具上移除。',
          ja: 'この日はホームとウィジェットから削除されます。',
          ko: '이 날이 홈과 위젯에서 사라집니다.',
          de: 'Dieser Tag verschwindet von der Startseite und aus dem Widget.',
          fr: 'Ce jour sera retiré de l’accueil et du widget.',
          es: 'Este día desaparecerá de inicio y del widget.',
          pt: 'Este dia será removido do início e do widget.',
          it: 'Questo giorno sarà rimosso dalla home e dal widget.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr(zh: '保留', en: 'Keep it', zht: '保留', ja: '残す', ko: '유지', de: 'Behalten', fr: 'Garder', es: 'Conservar', pt: 'Manter', it: 'Tieni'), style: sys(16, FontWeight.w600, color: c.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina'), style: sys(16, FontWeight.w600, color: c.danger)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final index = store.events.indexOf(e);
    final dark = Theme.of(context).brightness == Brightness.dark;
    Navigator.of(context).pop();
    // Delete once the page has slid away; deleting first rebuilt it as an
    // empty page for the length of the pop animation.
    await Future<void>.delayed(const Duration(milliseconds: 320));
    store.delete(e);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        // An Undo toast must still time out: Flutter keeps a snackbar with an
        // action on screen until tapped, so a stale "Undo" followed the user
        // across screens and covered the paywall's links.
        persist: false,
        backgroundColor: dark ? const Color(0xFF514A43) : const Color(0xFF322E2B),
        content: Text(tr(zh: '已删除「$title」', en: 'Deleted “$title”', zht: '已刪除「$title」', ja: '「$title」を削除しました', ko: '‘$title’ 삭제됨', de: '„$title“ gelöscht', fr: '« $title » supprimé', es: '«$title» eliminado', pt: '“$title” excluído', it: '«$title» eliminato'),
            style: sys(14, FontWeight.w500, color: Colors.white)),
        action: SnackBarAction(
          label: tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'),
          textColor: c.soft,
          onPressed: () {
            if (!store.restore(e, index)) {
              messenger.showSnackBar(SnackBar(
                behavior: SnackBarBehavior.floating,
                content: Text(tr(
                  zh: '免费版最多 ${EventStore.freeLimit} 个日子,已经满了,没能撤销。',
                  en: 'The free plan holds ${EventStore.freeLimit} days and is full, so this could not be undone.',
                  zht: '免費版最多 ${EventStore.freeLimit} 個日子，已經滿了，無法復原。',
                  ja: '無料版は ${EventStore.freeLimit} 件までで、すでにいっぱいのため取り消せませんでした。',
                  ko: '무료 버전은 ${EventStore.freeLimit}개까지라 이미 가득 차서 되돌릴 수 없습니다.',
                  de: 'Die Gratisversion fasst ${EventStore.freeLimit} Tage und ist voll – das ließ sich nicht rückgängig machen.',
                  fr: 'La version gratuite contient ${EventStore.freeLimit} jours et elle est pleine : impossible d’annuler.',
                  es: 'El plan gratuito guarda ${EventStore.freeLimit} días y está lleno, así que no se pudo deshacer.',
                  pt: 'O plano gratuito guarda ${EventStore.freeLimit} dias e está cheio, então não foi possível desfazer.',
                  it: 'Il piano gratuito contiene ${EventStore.freeLimit} giorni ed è pieno: impossibile annullare.',
                )),
              ));
            }
          },
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final e = store.events.where((x) => x.id == eventId).firstOrNull;
        if (e == null) return Scaffold(backgroundColor: c.bg);
        final today = dateOnly(DateTime.now());
        final s = statusOf(e, today);
        final title = displayTitle(e);
        Widget infoRow(String label, Widget trailing) => Container(
              constraints: const BoxConstraints(minHeight: 56),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
              child: Row(children: [
                Expanded(child: Text(label, style: sys(16, FontWeight.w600, color: c.ink))),
                trailing,
              ]),
            );
        return Scaffold(
          backgroundColor: c.bg,
          appBar: DsTopBar(
            title: title,
            trailing: IconButton(
              tooltip: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
              onPressed: () => _share(context, e),
              icon: Icon(Icons.ios_share, color: c.ink),
            ),
          ),
          body: SafeArea(
            top: false,
            child: Column(children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                  children: [
                    Text(moodLine(s), style: sys(14, FontWeight.w400, color: c.muted)),
                    const SizedBox(height: 16),
                    Semantics(
                      label: '${countPhrase(e, s)}, ${fullDate(s.target)}',
                      excludeSemantics: true,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: paperSheet(c),
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 26),
                        child: Column(children: [
                          Text(fullDate(s.target),
                              textAlign: TextAlign.center, style: sys(14, FontWeight.w400, color: c.accent)),
                          const SizedBox(height: 12),
                          FittedBox(fit: BoxFit.scaleDown, child: BigCount(status: s, size: 136)),
                          const SizedBox(height: 10),
                          Text(
                            s.isToday ? title : countTitle(s, title),
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: display(23, FontWeight.w400, height: 30, color: c.ink),
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                    infoRow(
                      e.pinned ? tr(zh: '已置顶到首页和小组件', en: 'Pinned to home & widget', zht: '已置頂到首頁和小工具', ja: 'ホームとウィジェットに固定', ko: '홈과 위젯에 고정됨', de: 'Auf Start & Widget angeheftet', fr: 'Épinglé à l’accueil et au widget', es: 'Fijado en inicio y widget', pt: 'Fixado no início e no widget', it: 'Fissato in home e nel widget') : tr(zh: '未置顶', en: 'Not pinned', zht: '未置頂', ja: '固定していません', ko: '고정 안 됨', de: 'Nicht angeheftet', fr: 'Non épinglé', es: 'Sin fijar', pt: 'Não fixado', it: 'Non fissato'),
                      Icon(Icons.push_pin_outlined, color: e.pinned ? c.ink : c.muted, size: 22),
                    ),
                    infoRow(
                      tr(zh: '每年重复', en: 'Repeats yearly', zht: '每年重複', ja: '毎年繰り返す', ko: '매년 반복', de: 'Jährlich wiederholen', fr: 'Chaque année', es: 'Se repite cada año', pt: 'Repete todo ano', it: 'Ogni anno'),
                      Text(e.yearlyRepeat ? tr(zh: '开', en: 'On', zht: '開', ja: 'オン', ko: '켬', de: 'An', fr: 'Oui', es: 'Sí', pt: 'Sim', it: 'Sì') : tr(zh: '关', en: 'Off', zht: '關', ja: 'オフ', ko: '끔', de: 'Aus', fr: 'Non', es: 'No', pt: 'Não', it: 'No'),
                          style: sys(16, FontWeight.w400, color: c.ink)),
                    ),
                    if (e.note.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr(zh: '备注', en: 'Note', zht: '備註', ja: 'メモ', ko: '메모', de: 'Notiz', fr: 'Note', es: 'Nota', pt: 'Nota', it: 'Nota'), style: sys(16, FontWeight.w600, color: c.ink)),
                          const SizedBox(height: 4),
                          Text(e.note, style: sys(14, FontWeight.w400, height: 20, color: c.muted)),
                        ]),
                      ),
                    const SizedBox(height: 20),
                    Row(children: [
                      Expanded(
                        child: DsButton(
                          secondary: true,
                          label: tr(zh: '编辑', en: 'Edit day', zht: '編輯', ja: '編集', ko: '편집', de: 'Bearbeiten', fr: 'Modifier', es: 'Editar', pt: 'Editar', it: 'Modifica'),
                          icon: Icons.edit_outlined,
                          onPressed: () => Navigator.of(context)
                              .push(MaterialPageRoute(builder: (_) => EditScreen(store: store, initial: e))),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DsButton(
                          secondary: true,
                          label: e.pinned ? tr(zh: '取消置顶', en: 'Unpin day', zht: '取消置頂', ja: '固定を解除', ko: '고정 해제', de: 'Lösen', fr: 'Désépingler', es: 'No fijar', pt: 'Desafixar', it: 'Sblocca') : tr(zh: '置顶', en: 'Pin day', zht: '置頂', ja: '固定する', ko: '고정', de: 'Anheften', fr: 'Épingler', es: 'Fijar', pt: 'Fixar', it: 'Fissa'),
                          icon: Icons.push_pin_outlined,
                          onPressed: () => _togglePin(context, e),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: DsLink(
                        label: tr(zh: '删除这个日子', en: 'Delete this day', zht: '刪除這個日子', ja: 'この日を削除', ko: '이 날 삭제', de: 'Diesen Tag löschen', fr: 'Supprimer ce jour', es: 'Eliminar este día', pt: 'Excluir este dia', it: 'Elimina questo giorno'),
                        icon: Icons.delete_outline,
                        color: c.danger,
                        onPressed: () => _delete(context, e),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                child: DsButton(
                  label: tr(zh: '分享这一天', en: 'Share this day', zht: '分享這一天', ja: 'この日を共有', ko: '이 날 공유하기', de: 'Diesen Tag teilen', fr: 'Partager ce jour', es: 'Compartir este día', pt: 'Compartilhar este dia', it: 'Condividi questo giorno'),
                  icon: Icons.ios_share,
                  onPressed: () => _share(context, e),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}
