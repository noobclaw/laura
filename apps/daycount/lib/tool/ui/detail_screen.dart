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
      e.pinned ? tr(zh: '已置顶到首页和小组件', en: 'Pinned to home & widget') : tr(zh: '已取消置顶', en: 'Unpinned'),
      action: tr(zh: '撤销', en: 'Undo'),
      onAction: () => store.togglePin(e),
    );
  }

  Future<void> _delete(BuildContext context, CountdownEvent e) async {
    final c = DsColors.of(context);
    final title = displayTitle(e);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(zh: '删除「$title」？', en: 'Delete “$title”?')),
        content: Text(tr(
          zh: '这个日子会从首页和小组件上移除。',
          en: 'This day will be removed from your home and your widget.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr(zh: '保留', en: 'Keep it'), style: sys(16, FontWeight.w600, color: c.ink)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr(zh: '删除', en: 'Delete'), style: sys(16, FontWeight.w600, color: c.danger)),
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
        content: Text(tr(zh: '已删除「$title」', en: 'Deleted “$title”'),
            style: sys(14, FontWeight.w500, color: Colors.white)),
        action: SnackBarAction(
          label: tr(zh: '撤销', en: 'Undo'),
          textColor: c.soft,
          onPressed: () {
            if (!store.restore(e, index)) {
              messenger.showSnackBar(SnackBar(
                behavior: SnackBarBehavior.floating,
                content: Text(tr(
                  zh: '免费版最多 ${EventStore.freeLimit} 个日子,已经满了,没能撤销。',
                  en: 'The free plan holds ${EventStore.freeLimit} days and is full, so this could not be undone.',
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
              tooltip: tr(zh: '分享', en: 'Share'),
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
                            s.isToday
                                ? title
                                : tr(zh: '${countWord(s)} · $title', en: '${countWord(s)} $title'),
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
                      e.pinned ? tr(zh: '已置顶到首页和小组件', en: 'Pinned to home & widget') : tr(zh: '未置顶', en: 'Not pinned'),
                      Icon(Icons.push_pin_outlined, color: e.pinned ? c.ink : c.muted, size: 22),
                    ),
                    infoRow(
                      tr(zh: '每年重复', en: 'Repeats yearly'),
                      Text(e.yearlyRepeat ? tr(zh: '开', en: 'On') : tr(zh: '关', en: 'Off'),
                          style: sys(16, FontWeight.w400, color: c.ink)),
                    ),
                    if (e.note.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(tr(zh: '备注', en: 'Note'), style: sys(16, FontWeight.w600, color: c.ink)),
                          const SizedBox(height: 4),
                          Text(e.note, style: sys(14, FontWeight.w400, height: 20, color: c.muted)),
                        ]),
                      ),
                    const SizedBox(height: 20),
                    Row(children: [
                      Expanded(
                        child: DsButton(
                          secondary: true,
                          label: tr(zh: '编辑', en: 'Edit day'),
                          icon: Icons.edit_outlined,
                          onPressed: () => Navigator.of(context)
                              .push(MaterialPageRoute(builder: (_) => EditScreen(store: store, initial: e))),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DsButton(
                          secondary: true,
                          label: e.pinned ? tr(zh: '取消置顶', en: 'Unpin day') : tr(zh: '置顶', en: 'Pin day'),
                          icon: Icons.push_pin_outlined,
                          onPressed: () => _togglePin(context, e),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: DsLink(
                        label: tr(zh: '删除这个日子', en: 'Delete this day'),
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
                  label: tr(zh: '分享这一天', en: 'Share this day'),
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
