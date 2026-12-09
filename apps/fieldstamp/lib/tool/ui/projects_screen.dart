import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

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
          setState(() => error = tr(zh: '给项目起个名字，比如「河桥 · B 号桥台」。', en: 'Add a name, like “River bridge · Abutment B”.', zht: '替專案取個名字，例如「河橋 · B 號橋台」。', ja: '名前を付けてください（例：「河川橋 · B 橋台」）。', ko: '이름을 입력하세요. 예: “강 다리 · B 교대”.', de: 'Gib einen Namen ein, z. B. „Flussbrücke · Widerlager B“.', fr: 'Ajoutez un nom, par ex. « Pont de la rivière · Culée B ».', es: 'Añade un nombre, por ejemplo «Puente del río · Estribo B».', pt: 'Dê um nome, por exemplo “Ponte do rio · Encontro B”.', it: 'Aggiungi un nome, ad es. “Ponte sul fiume · Spalla B”.'));
          return;
        }
        Navigator.pop(ctx, v);
      }

      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DsField(
          label: tr(zh: '项目名称', en: 'Project', zht: '專案名稱', ja: 'プロジェクト名', ko: '프로젝트 이름', de: 'Projekt', fr: 'Projet', es: 'Proyecto', pt: 'Projeto', it: 'Progetto'),
          controller: ctrl,
          autofocus: true,
          error: error,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => submit(),
        ),
        const SizedBox(height: 16),
        DsButton(label: tr(zh: '保存', en: 'Save', zht: '儲存', ja: '保存', ko: '저장', de: 'Speichern', fr: 'Enregistrer', es: 'Guardar', pt: 'Salvar', it: 'Salva'), onPressed: submit),
      ]);
    }),
  );
}

/// "New project": Pro (the free plan keeps one project).
Future<void> newProject(BuildContext context, FieldStampStore store) async {
  if (!store.pro) {
    await showPaywall(context, store,
        reason: tr(zh: '免费版有一个项目。多个项目、按现场分开归档是 Pro 功能。', en: 'The free plan has one project. Keeping every site separate is part of Pro.', zht: '免費版有一個專案。多個專案、按現場分開歸檔是 Pro 功能。', ja: '無料版のプロジェクトは 1 つです。現場ごとに分けて管理するのは Pro の機能です。', ko: '무료 버전은 프로젝트가 하나입니다. 현장별로 나누어 관리하려면 Pro가 필요합니다.', de: 'Die Gratisversion hat ein Projekt. Jede Baustelle getrennt führen gehört zu Pro.', fr: 'La version gratuite compte un projet. Séparer chaque chantier fait partie de Pro.', es: 'La versión gratuita tiene un proyecto. Separar cada obra forma parte de Pro.', pt: 'A versão grátis tem um projeto. Separar cada obra faz parte do Pro.', it: 'La versione gratuita ha un progetto. Tenere separato ogni cantiere fa parte di Pro.'));
    if (!store.pro || !context.mounted) return;
  }
  final name = await askProjectName(context, title: tr(zh: '新项目', en: 'New project', zht: '新專案', ja: '新規プロジェクト', ko: '새 프로젝트', de: 'Neues Projekt', fr: 'Nouveau projet', es: 'Nuevo proyecto', pt: 'Novo projeto', it: 'Nuovo progetto'));
  if (name != null && context.mounted) {
    store.addProject(name);
    dsToast(context, tr(zh: '已切换到「$name」', en: 'Now filing under “$name”', zht: '已切換到「$name」', ja: '「$name」に保存します', ko: '이제 “$name”에 저장됩니다', de: 'Fotos gehen jetzt in „$name“', fr: 'Classement dans « $name »', es: 'Ahora se guarda en «$name»', pt: 'Agora salvando em “$name”', it: 'Ora archivi in “$name”'));
  }
}

/// Switch the current project from the camera.
Future<void> pickProject(BuildContext context, FieldStampStore store) async {
  final c = DsColors.of(context);
  final action = await dsSheet<String>(
    context,
    title: tr(zh: '项目', en: 'Projects', zht: '專案', ja: 'プロジェクト', ko: '프로젝트', de: 'Projekte', fr: 'Projets', es: 'Proyectos', pt: 'Projetos', it: 'Progetti'),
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
        title: tr(zh: '新项目', en: 'New project', zht: '新專案', ja: '新規プロジェクト', ko: '새 프로젝트', de: 'Neues Projekt', fr: 'Nouveau projet', es: 'Nuevo proyecto', pt: 'Novo projeto', it: 'Nuovo progetto'),
        subtitle: store.pro ? null : tr(zh: 'Pro', en: 'Pro', zht: 'Pro', ja: 'Pro', ko: 'Pro', de: 'Pro', fr: 'Pro', es: 'Pro', pt: 'Pro', it: 'Pro'),
        trailing: Icon(store.pro ? Icons.add : Icons.lock_outline, color: c.ink),
        onTap: () => Navigator.pop(ctx, '_new'),
      ),
      DsRow(
        title: tr(zh: '管理项目', en: 'Manage projects', zht: '管理專案', ja: 'プロジェクトを管理', ko: '프로젝트 관리', de: 'Projekte verwalten', fr: 'Gérer les projets', es: 'Gestionar proyectos', pt: 'Gerenciar projetos', it: 'Gestisci progetti'),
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
  if (list.isEmpty) return tr(zh: '还没有照片', en: 'No photos yet', zht: '還沒有照片', ja: 'まだ写真がありません', ko: '아직 사진이 없습니다', de: 'Noch keine Fotos', fr: 'Aucune photo pour l’instant', es: 'Aún no hay fotos', pt: 'Nenhuma foto ainda', it: 'Ancora nessuna foto');
  final t = list.first.capturedAt;
  final now = DateTime.now();
  final today = t.year == now.year && t.month == now.month && t.day == now.day;
  if (today) {
    return tr(zh: '最近拍摄：今天', en: lead ? 'Last captured today' : 'last captured today', zht: '最近拍攝：今天', ja: '最終撮影：今日', ko: '최근 촬영: 오늘', de: lead ? 'Zuletzt heute aufgenommen' : 'zuletzt heute aufgenommen', fr: lead ? 'Dernière photo aujourd’hui' : 'dernière photo aujourd’hui', es: lead ? 'Última foto hoy' : 'última foto hoy', pt: lead ? 'Última foto hoje' : 'última foto hoje', it: lead ? 'Ultima foto oggi' : 'ultima foto oggi');
  }
  final date = fmtDate(t, DateFormat.MMMd, en: 'd MMMM');
  return tr(zh: '最近拍摄：$date', en: lead ? 'Last captured $date' : 'last captured $date', zht: '最近拍攝：$date', ja: '最終撮影：$date', ko: '최근 촬영: $date', de: lead ? 'Zuletzt aufgenommen am $date' : 'zuletzt aufgenommen am $date', fr: lead ? 'Dernière photo le $date' : 'dernière photo le $date', es: lead ? 'Última foto el $date' : 'última foto el $date', pt: lead ? 'Última foto em $date' : 'última foto em $date', it: lead ? 'Ultima foto il $date' : 'ultima foto il $date');
}

/// Projects: switch before taking photos, rename, delete (never the last).
class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key, required this.store});
  final FieldStampStore store;

  Future<void> _delete(BuildContext context, Project p) async {
    if (store.projects.length <= 1) {
      dsToast(context, tr(zh: '至少要保留一个项目。', en: 'At least one project must remain.', zht: '至少要保留一個專案。', ja: 'プロジェクトは 1 つ以上必要です。', ko: '프로젝트는 하나 이상 있어야 합니다.', de: 'Mindestens ein Projekt muss bleiben.', fr: 'Il doit rester au moins un projet.', es: 'Debe quedar al menos un proyecto.', pt: 'Pelo menos um projeto precisa ficar.', it: 'Deve restare almeno un progetto.'), long: true);
      return;
    }
    final n = store.photosForProject(p.id).length;
    final ok = await confirmDelete(
      context,
      title: tr(zh: '删除「${store.displayName(p)}」？', en: 'Delete “${store.displayName(p)}”?', zht: '刪除「${store.displayName(p)}」？', ja: '「${store.displayName(p)}」を削除しますか？', ko: '“${store.displayName(p)}”을(를) 삭제할까요?', de: '„${store.displayName(p)}“ löschen?', fr: 'Supprimer « ${store.displayName(p)} » ?', es: '¿Eliminar «${store.displayName(p)}»?', pt: 'Excluir “${store.displayName(p)}”?', it: 'Eliminare “${store.displayName(p)}”?'),
      body: tr(zh: '这个项目和它的 $n 张照片会从这台手机上永久删除，无法恢复。', en: 'The project and its ${photoCount(n)} are removed from this device for good. This cannot be undone.', zht: '這個專案和它的 ${photoCount(n)}會從這台手機上永久刪除，無法復原。', ja: 'このプロジェクトと ${photoCount(n)}の写真がこの端末から完全に削除されます。元に戻せません。', ko: '이 프로젝트와 ${photoCount(n)}이 이 기기에서 영구 삭제됩니다. 되돌릴 수 없습니다.', de: 'Das Projekt und ${photoCount(n)} werden endgültig von diesem Gerät entfernt. Das lässt sich nicht rückgängig machen.', fr: 'Le projet et ses ${photoCount(n)} seront définitivement supprimés de cet appareil. Action irréversible.', es: 'El proyecto y sus ${photoCount(n)} se eliminarán para siempre de este dispositivo. No se puede deshacer.', pt: 'O projeto e suas ${photoCount(n)} serão removidos deste aparelho para sempre. Não dá para desfazer.', it: 'Il progetto e le sue ${photoCount(n)} verranno rimossi per sempre da questo dispositivo. Non si può annullare.'),
    );
    if (ok) await store.deleteProject(p);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '项目', en: 'Projects', zht: '專案', ja: 'プロジェクト', ko: '프로젝트', de: 'Projekte', fr: 'Projets', es: 'Proyectos', pt: 'Projetos', it: 'Progetti')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                children: [
                  Text(tr(zh: '按现场归档。', en: 'Filed by site.', zht: '按現場歸檔。', ja: '現場ごとに整理。', ko: '현장별로 정리.', de: 'Nach Baustelle sortiert.', fr: 'Classé par chantier.', es: 'Ordenado por obra.', pt: 'Organizado por obra.', it: 'Archiviato per cantiere.'), style: display(34, FontWeight.w700, color: c.ink)),
                  const SizedBox(height: 6),
                  Text(tr(zh: '拍照前先切换到对应项目。', en: 'Switch a project before taking photos.', zht: '拍照前先切換到對應專案。', ja: '撮影前にプロジェクトを切り替えてください。', ko: '촬영 전에 프로젝트를 전환하세요.', de: 'Wähle das Projekt vor dem Fotografieren.', fr: 'Choisissez le projet avant de photographier.', es: 'Cambia de proyecto antes de hacer fotos.', pt: 'Troque de projeto antes de fotografar.', it: 'Scegli il progetto prima di scattare.'), style: sys(15, FontWeight.w400, color: c.muted)),
                  const SizedBox(height: 22),
                  for (final p in store.projects) _card(context, c, p),
                  const SizedBox(height: 8),
                  DsNote(text: tr(zh: '删除项目会同时删除它的照片。至少要保留一个项目。', en: 'Deleting a project also deletes its photos. At least one project must remain.', zht: '刪除專案會同時刪除它的照片。至少要保留一個專案。', ja: 'プロジェクトを削除すると写真も削除されます。プロジェクトは 1 つ以上必要です。', ko: '프로젝트를 삭제하면 사진도 삭제됩니다. 프로젝트는 하나 이상 있어야 합니다.', de: 'Wer ein Projekt löscht, löscht auch seine Fotos. Mindestens ein Projekt muss bleiben.', fr: 'Supprimer un projet supprime aussi ses photos. Il doit rester au moins un projet.', es: 'Al eliminar un proyecto también se eliminan sus fotos. Debe quedar al menos uno.', pt: 'Excluir um projeto também exclui as fotos dele. Pelo menos um precisa ficar.', it: 'Eliminando un progetto si eliminano anche le sue foto. Deve restarne almeno uno.')),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: DsButton(label: tr(zh: '新建项目', en: 'Create project', zht: '建立專案', ja: 'プロジェクトを作成', ko: '프로젝트 만들기', de: 'Projekt anlegen', fr: 'Créer un projet', es: 'Crear proyecto', pt: 'Criar projeto', it: 'Crea progetto'), icon: Icons.add, onPressed: () => newProject(context, store)),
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
                  label: tr(zh: '重命名', en: 'Rename', zht: '重新命名', ja: '名前を変更', ko: '이름 변경', de: 'Umbenennen', fr: 'Renommer', es: 'Renombrar', pt: 'Renomear', it: 'Rinomina'),
                  onPressed: () async {
                    final name = await askProjectName(context, title: tr(zh: '重命名项目', en: 'Rename project', zht: '重新命名專案', ja: 'プロジェクト名を変更', ko: '프로젝트 이름 변경', de: 'Projekt umbenennen', fr: 'Renommer le projet', es: 'Renombrar proyecto', pt: 'Renomear projeto', it: 'Rinomina progetto'), initial: store.displayName(p));
                    if (name != null) store.renameProject(p, name);
                  },
                ),
              ),
              const Spacer(),
              DsLink(label: tr(zh: '删除项目', en: 'Delete project', zht: '刪除專案', ja: 'プロジェクトを削除', ko: '프로젝트 삭제', de: 'Projekt löschen', fr: 'Supprimer le projet', es: 'Eliminar proyecto', pt: 'Excluir projeto', it: 'Elimina progetto'), icon: Icons.delete_outline, color: c.danger, onPressed: () => _delete(context, p)),
            ]),
          ]),
        ),
      ),
    );
  }
}
