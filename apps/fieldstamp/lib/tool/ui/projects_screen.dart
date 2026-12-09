import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'gallery_screen.dart';
import 'paywall_screen.dart';

/// Ask for a project name in a sheet; null when dismissed.
Future<String?> askProjectName(BuildContext context, {required String title, String initial = ''}) {
  final ctrl = TextEditingController(text: initial);
  String? error;
  return dsSheet<String>(
    context,
    title: title,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      void submit() {
        final v = ctrl.text.trim();
        if (v.isEmpty) {
          setState(() => error = tr(zh: '给项目起个名字，比如「河桥 · B 号桥台」。', en: 'Add a name, like “River bridge · Abutment B”.'));
          return;
        }
        Navigator.pop(ctx, v);
      }

      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DsField(
          label: tr(zh: '项目名称', en: 'Project'),
          controller: ctrl,
          autofocus: true,
          error: error,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => submit(),
        ),
        const SizedBox(height: 16),
        DsButton(label: tr(zh: '保存', en: 'Save'), onPressed: submit),
      ]);
    }),
  );
}

/// "New project": Pro (the free plan keeps one project).
Future<void> newProject(BuildContext context, FieldStampStore store) async {
  if (!store.pro) {
    await showPaywall(context, store,
        reason: tr(zh: '免费版有一个项目。多个项目、按现场分开归档是 Pro 功能。', en: 'The free plan has one project. Keeping every site separate is part of Pro.'));
    if (!store.pro || !context.mounted) return;
  }
  final name = await askProjectName(context, title: tr(zh: '新项目', en: 'New project'));
  if (name != null && context.mounted) {
    store.addProject(name);
    dsToast(context, tr(zh: '已切换到「$name」', en: 'Now filing under “$name”'));
  }
}

/// Switch the current project from the camera.
Future<void> pickProject(BuildContext context, FieldStampStore store) async {
  final c = DsColors.of(context);
  final action = await dsSheet<String>(
    context,
    title: tr(zh: '项目', en: 'Projects'),
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
      // Many projects scroll; the two actions below always stay visible.
      ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.45),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final p in store.projects)
              DsRow(
                title: store.displayName(p),
                subtitle: photoCount(store.photosForProject(p.id).length),
                trailing: p.id == store.currentProjectId ? Icon(Icons.check, color: c.accent) : null,
                onTap: () => Navigator.pop(ctx, p.id),
              ),
          ]),
        ),
      ),
      DsRow(
        title: tr(zh: '新项目', en: 'New project'),
        subtitle: store.pro ? null : tr(zh: 'Pro', en: 'Pro'),
        trailing: Icon(store.pro ? Icons.add : Icons.lock_outline, color: c.ink),
        onTap: () => Navigator.pop(ctx, '_new'),
      ),
      DsRow(
        title: tr(zh: '管理项目', en: 'Manage projects'),
        trailing: Icon(Icons.chevron_right, color: c.ink),
        onTap: () => Navigator.pop(ctx, '_manage'),
      ),
    ]),
  );
  if (action == null || !context.mounted) return;
  if (action == '_new') return newProject(context, store);
  if (action == '_manage') {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProjectsScreen(store: store)));
    return;
  }
  store.selectProject(action);
}

String _lastCaptured(FieldStampStore store, Project p, {bool lead = true}) {
  final list = store.photosForProject(p.id);
  if (list.isEmpty) return tr(zh: '还没有照片', en: 'No photos yet');
  final t = list.first.capturedAt;
  final now = DateTime.now();
  final today = t.year == now.year && t.month == now.month && t.day == now.day;
  return today
      ? tr(zh: '最近拍摄：今天', en: lead ? 'Last captured today' : 'last captured today')
      : tr(zh: '最近拍摄：${t.month}月${t.day}日', en: 'Last captured ${dayTitle(t).replaceAll(RegExp(r' \d{4}$'), '')}');
}

/// Projects: switch before taking photos, rename, delete (never the last).
class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key, required this.store});
  final FieldStampStore store;

  Future<void> _delete(BuildContext context, Project p) async {
    if (store.projects.length <= 1) {
      dsToast(context, tr(zh: '至少要保留一个项目。', en: 'At least one project must remain.'), long: true);
      return;
    }
    final n = store.photosForProject(p.id).length;
    final ok = await confirmDelete(
      context,
      title: tr(zh: '删除「${store.displayName(p)}」？', en: 'Delete “${store.displayName(p)}”?'),
      body: tr(zh: '这个项目和它的 $n 张照片会从这台手机上永久删除，无法恢复。', en: 'The project and its ${photoCount(n)} are removed from this device for good. This cannot be undone.'),
    );
    if (ok) await store.deleteProject(p);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '项目', en: 'Projects')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                children: [
                  Text(tr(zh: '按现场归档。', en: 'Filed by site.'), style: display(34, FontWeight.w700, color: c.ink)),
                  const SizedBox(height: 6),
                  Text(tr(zh: '拍照前先切换到对应项目。', en: 'Switch a project before taking photos.'), style: sys(15, FontWeight.w400, color: c.muted)),
                  const SizedBox(height: 22),
                  for (final p in store.projects) _card(context, c, p),
                  const SizedBox(height: 8),
                  DsNote(text: tr(zh: '删除项目会同时删除它的照片。至少要保留一个项目。', en: 'Deleting a project also deletes its photos. At least one project must remain.')),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: DsButton(label: tr(zh: '新建项目', en: 'Create project'), icon: Icons.add, onPressed: () => newProject(context, store)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, DsColors c, Project p) {
    final current = p.id == store.currentProjectId;
    final n = store.photosForProject(p.id).length;
    return Semantics(
      selected: current,
      button: true,
      child: GestureDetector(
        onTap: () => store.selectProject(p.id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.only(bottom: 14),
          padding: EdgeInsets.fromLTRB(current ? 19 : 20, current ? 17 : 18, current ? 11 : 12, 6),
          decoration: BoxDecoration(
            color: c.paper,
            borderRadius: BorderRadius.circular(DsRadius.card),
            border: Border.all(color: current ? c.accent : c.line, width: current ? 2 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(store.displayName(p), style: display(21, FontWeight.w700, color: c.ink))),
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 2),
                child: current ? Icon(Icons.check, color: c.accent) : Text(photoCount(n), style: sys(13, FontWeight.w400, color: c.muted)),
              ),
            ]),
            const SizedBox(height: 8),
            Text(current ? '${photoCount(n)} · ${_lastCaptured(store, p, lead: false)}' : _lastCaptured(store, p),
                style: sys(13, FontWeight.w400, color: c.muted)),
            const SizedBox(height: 4),
            Row(children: [
              Transform.translate(
                offset: const Offset(-6, 0),
                child: DsLink(
                  label: tr(zh: '重命名', en: 'Rename'),
                  onPressed: () async {
                    final name = await askProjectName(context, title: tr(zh: '重命名项目', en: 'Rename project'), initial: store.displayName(p));
                    if (name != null) store.renameProject(p, name);
                  },
                ),
              ),
              const Spacer(),
              DsLink(label: tr(zh: '删除项目', en: 'Delete project'), icon: Icons.delete_outline, color: c.danger, onPressed: () => _delete(context, p)),
            ]),
          ]),
        ),
      ),
    );
  }
}
