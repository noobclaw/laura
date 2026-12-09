import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../note.dart';
import '../transcript_text.dart';
import '../ui_common.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'wave.dart';

/// One note, editable in place. Dictation gets words right more often than
/// punctuation, so the text is the page; edits save themselves shortly after
/// typing stops, when the app goes to the background and when the page closes.
class NoteScreen extends StatefulWidget {
  const NoteScreen({super.key, required this.note, required this.store, required this.onDelete});

  final Note note;
  final NoteStore store;

  /// Removes the note with an Undo on the home screen.
  final VoidCallback onDelete;

  @override
  State<NoteScreen> createState() => _NoteScreenState();
}

enum _SaveState { saved, pending, failed }

class _NoteScreenState extends State<NoteScreen> with WidgetsBindingObserver {
  late final TextEditingController _text = TextEditingController(text: widget.note.text);
  Timer? _debounce;
  _SaveState _state = _SaveState.saved;

  bool get _dirty => _text.text.trim() != widget.note.text;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android can evict a backgrounded process without popping this route,
    // so corrections are committed as soon as the app loses the foreground.
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) _save();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _text.dispose();
    super.dispose();
  }

  void _changed() {
    setState(() => _state = _SaveState.pending);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 900), _save);
  }

  Future<void> _save() async {
    _debounce?.cancel();
    if (!_dirty) {
      if (mounted && _state == _SaveState.pending) setState(() => _state = _SaveState.saved);
      return;
    }
    widget.note.text = _text.text.trim();
    await widget.store.update(widget.note);
    final err = widget.store.takeSaveError();
    if (!mounted) return;
    setState(() => _state = err == null ? _SaveState.saved : _SaveState.failed);
    if (err != null) {
      dsToast(
        context,
        tr(zh: '保存失败：$err。请先复制文字，再检查手机空间。', en: 'Save failed: $err. Copy the text, then check free space.', zht: '儲存失敗：$err。請先複製文字，再檢查手機空間。', ja: '保存できませんでした：$err。テキストをコピーしてから空き容量を確認してください。', ko: '저장 실패: $err. 텍스트를 복사한 뒤 저장 공간을 확인하세요.', de: 'Speichern fehlgeschlagen: $err. Kopiere den Text und prüfe den freien Speicher.', fr: 'Échec de l’enregistrement : $err. Copiez le texte, puis vérifiez l’espace libre.', es: 'No se pudo guardar: $err. Copia el texto y luego revisa el espacio libre.', pt: 'Falha ao salvar: $err. Copie o texto e verifique o espaço livre.', it: 'Salvataggio non riuscito: $err. Copia il testo, poi controlla lo spazio libero.'),
        long: true,
      );
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _text.text));
    if (mounted) dsToast(context, tr(zh: '已复制', en: 'Copied', zht: '已複製', ja: 'コピーしました', ko: '복사했어요', de: 'Kopiert', fr: 'Copié', es: 'Copiado', pt: 'Copiado', it: 'Copiato'));
  }

  /// Share: a branded 1080×1350 card (words hidden unless the user turns
  /// them on) or, deliberately, the plain text.
  Future<void> _share() async {
    if (_text.text.trim().isEmpty) return;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    await dsSheet<void>(
      context,
      title: tr(zh: '分享笔记', en: 'Share note', zht: '分享筆記', ja: 'メモを共有', ko: '메모 공유', de: 'Notiz teilen', fr: 'Partager la note', es: 'Compartir nota', pt: 'Compartilhar nota', it: 'Condividi nota'),
      builder: (ctx) => _ShareBody(note: widget.note, text: _text.text.trim(), origin: origin),
    );
  }

  Future<void> _delete() async {
    final c = DsColors.of(context);
    final title = firstSentenceTitle(_text.text, emptyLabel: tr(zh: '（空白笔记）', en: '(empty note)', zht: '（空白筆記）', ja: '（空のメモ）', ko: '(빈 메모)', de: '(leere Notiz)', fr: '(note vide)', es: '(nota vacía)', pt: '(nota vazia)', it: '(nota vuota)'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(zh: '删除「$title」？', en: 'Delete “$title”?', zht: '刪除「$title」？', ja: '「$title」を削除しますか？', ko: '‘$title’을(를) 삭제할까요?', de: '„$title“ löschen?', fr: 'Supprimer « $title » ?', es: '¿Eliminar «$title»?', pt: 'Excluir “$title”?', it: 'Eliminare «$title»?')),
        content: Text(tr(zh: '删除后几秒内可以在首页撤销。', en: 'You can undo this on the home screen for a few seconds.', zht: '刪除後幾秒內可以在首頁復原。', ja: '数秒間はホーム画面で取り消せます。', ko: '몇 초 동안 홈 화면에서 실행 취소할 수 있어요.', de: 'Auf der Startseite kannst du das ein paar Sekunden lang rückgängig machen.', fr: 'Vous pourrez annuler depuis l’accueil pendant quelques secondes.', es: 'Podrás deshacerlo en la pantalla de inicio durante unos segundos.', pt: 'Você pode desfazer na tela inicial por alguns segundos.', it: 'Potrai annullare dalla schermata iniziale per qualche secondo.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr(zh: '保留', en: 'Keep it', zht: '保留', ja: '残す', ko: '유지', de: 'Behalten', fr: 'Garder', es: 'Conservar', pt: 'Manter', it: 'Tieni'), style: sys(16, FontWeight.w600, color: c.ink))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina'), style: sys(16, FontWeight.w600, color: c.danger))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _save();
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final n = widget.note;
    final title = firstSentenceTitle(_text.text, emptyLabel: tr(zh: '（空白笔记）', en: '(empty note)', zht: '（空白筆記）', ja: '（空のメモ）', ko: '(빈 메모)', de: '(leere Notiz)', fr: '(note vide)', es: '(nota vacía)', pt: '(nota vazia)', it: '(nota vuota)'));
    final (IconData icon, String label) = switch (_state) {
      _SaveState.saved => (Icons.check, tr(zh: '已自动保存', en: 'Autosaved', zht: '已自動儲存', ja: '自動保存済み', ko: '자동 저장됨', de: 'Automatisch gesichert', fr: 'Enregistré automatiquement', es: 'Guardado automáticamente', pt: 'Salvo automaticamente', it: 'Salvato automaticamente')),
      _SaveState.pending => (Icons.more_horiz, tr(zh: '保存中', en: 'Saving', zht: '儲存中', ja: '保存中', ko: '저장 중', de: 'Wird gesichert', fr: 'Enregistrement', es: 'Guardando', pt: 'Salvando', it: 'Salvataggio')),
      _SaveState.failed => (Icons.error_outline, tr(zh: '未保存', en: 'Not saved', zht: '未儲存', ja: '未保存', ko: '저장 안 됨', de: 'Nicht gesichert', fr: 'Non enregistré', es: 'Sin guardar', pt: 'Não salvo', it: 'Non salvato')),
    };
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _save();
      },
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: DsTopBar(title: tr(zh: '笔记', en: 'Note', zht: '筆記', ja: 'メモ', ko: '메모', de: 'Notiz', fr: 'Note', es: 'Nota', pt: 'Nota', it: 'Nota')),
        body: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                children: [
                  Row(children: [
                    Expanded(child: Text(formatFullStamp(n.createdAt), style: sys(15, FontWeight.w400, color: c.muted, tabular: true))),
                    Icon(icon, size: 18, color: _state == _SaveState.failed ? c.danger : c.muted),
                    const SizedBox(width: 6),
                    Text(label, style: sys(15, FontWeight.w400, color: _state == _SaveState.failed ? c.danger : c.muted)),
                  ]),
                  const SizedBox(height: 18),
                  Text(title, style: display(36, FontWeight.w500, height: 42, color: c.ink)),
                  const SizedBox(height: 14),
                  Text(noteDetailMeta(n, _text.text), style: sys(13, FontWeight.w400, color: c.muted, tabular: true)),
                  const SizedBox(height: 20),
                  Container(height: 1, color: c.line),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _text,
                    maxLines: null,
                    onChanged: (_) => _changed(),
                    cursorColor: c.accent,
                    style: display(22, FontWeight.w400, height: 34, color: c.ink),
                    decoration: InputDecoration.collapsed(
                      hintText: tr(zh: '转写的文字在这里，可以直接修改', en: 'Your dictated text. Edit it freely.', zht: '轉寫的文字在這裡，可以直接修改', ja: '文字起こしした文章です。自由に編集できます。', ko: '받아쓴 텍스트예요. 자유롭게 고치세요.', de: 'Dein diktierter Text. Bearbeite ihn frei.', fr: 'Votre texte dicté. Modifiez-le librement.', es: 'Tu texto dictado. Edítalo como quieras.', pt: 'Seu texto ditado. Edite à vontade.', it: 'Il tuo testo dettato. Modificalo liberamente.'),
                      hintStyle: display(22, FontWeight.w400, color: c.muted),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(tr(zh: '点文字即可修改，改动会自动保存。', en: 'Tap the text to edit. Changes save automatically.', zht: '點文字即可修改，改動會自動儲存。', ja: 'テキストをタップして編集。変更は自動で保存されます。', ko: '텍스트를 탭해 편집하세요. 변경 사항은 자동 저장됩니다.', de: 'Tippe auf den Text zum Bearbeiten. Änderungen werden automatisch gesichert.', fr: 'Touchez le texte pour le modifier. Les changements s’enregistrent automatiquement.', es: 'Toca el texto para editarlo. Los cambios se guardan solos.', pt: 'Toque no texto para editar. As alterações são salvas automaticamente.', it: 'Tocca il testo per modificarlo. Le modifiche si salvano da sole.'),
                      style: sys(14, FontWeight.w400, color: c.muted)),
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: DsLink(label: tr(zh: '删除笔记', en: 'Delete note', zht: '刪除筆記', ja: 'メモを削除', ko: '메모 삭제', de: 'Notiz löschen', fr: 'Supprimer la note', es: 'Eliminar nota', pt: 'Excluir nota', it: 'Elimina nota'), icon: Icons.delete_outline, color: c.danger, onPressed: _delete),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
              child: Row(children: [
                Expanded(child: DsButton(secondary: true, label: tr(zh: '复制文字', en: 'Copy text', zht: '複製文字', ja: 'テキストをコピー', ko: '텍스트 복사', de: 'Text kopieren', fr: 'Copier le texte', es: 'Copiar texto', pt: 'Copiar texto', it: 'Copia testo'), icon: Icons.copy_outlined, onPressed: _copy)),
                const SizedBox(width: 12),
                Expanded(
                  child: DsButton(
                    label: tr(zh: '分享笔记', en: 'Share note', zht: '分享筆記', ja: 'メモを共有', ko: '메모 공유', de: 'Notiz teilen', fr: 'Partager la note', es: 'Compartir nota', pt: 'Compartilhar nota', it: 'Condividi nota'),
                    icon: Icons.ios_share,
                    onPressed: _text.text.trim().isEmpty ? null : _share,
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ShareBody extends StatefulWidget {
  const _ShareBody({required this.note, required this.text, this.origin});
  final Note note;
  final String text;
  final Rect? origin;

  @override
  State<_ShareBody> createState() => _ShareBodyState();
}

class _ShareBodyState extends State<_ShareBody> {
  final _key = GlobalKey();
  bool _includeText = false;
  bool _busy = false;

  Future<void> _shareCard() async {
    setState(() => _busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/echojot-note.png');
      await f.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')], sharePositionOrigin: widget.origin));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) dsToast(context, tr(zh: '分享失败，请重试。', en: 'Could not share. Please try again.', zht: '分享失敗，請再試一次。', ja: '共有できませんでした。もう一度お試しください。', ko: '공유하지 못했습니다. 다시 시도해 주세요.', de: 'Teilen nicht möglich. Bitte erneut versuchen.', fr: 'Impossible de partager. Veuillez réessayer.', es: 'No se pudo compartir. Inténtalo de nuevo.', pt: 'Não foi possível compartilhar. Tente novamente.', it: 'Impossibile condividere. Riprova.'), long: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareText() async {
    Navigator.pop(context);
    await SharePlus.instance.share(ShareParams(text: widget.text, sharePositionOrigin: widget.origin));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: SizedBox(
          width: 176,
          height: 220,
          child: FittedBox(
            child: RepaintBoundary(key: _key, child: _NoteCard(note: widget.note, text: widget.text, includeText: _includeText)),
          ),
        ),
      ),
      const SizedBox(height: 8),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(tr(zh: '包含笔记文字', en: 'Include the text', zht: '包含筆記文字', ja: '本文を入れる', ko: '본문 포함', de: 'Text einfügen', fr: 'Inclure le texte', es: 'Incluir el texto', pt: 'Incluir o texto', it: 'Includi il testo'), style: sys(15, FontWeight.w400, color: c.ink)),
        subtitle: Text(tr(zh: '默认只显示标题和字数', en: 'Off: only the title and word count', zht: '預設只顯示標題和字數', ja: 'オフ：タイトルと文字数だけ', ko: '끔: 제목과 글자 수만', de: 'Aus: nur Titel und Wortzahl', fr: 'Désactivé : titre et nombre de mots seulement', es: 'Desactivado: solo título y número de palabras', pt: 'Desligado: só título e contagem de palavras', it: 'Disattivato: solo titolo e numero di parole'), style: sys(12, FontWeight.w400, color: c.muted)),
        value: _includeText,
        onChanged: (v) => setState(() => _includeText = v),
      ),
      const SizedBox(height: 8),
      DsButton(label: tr(zh: '分享图片', en: 'Share image', zht: '分享圖片', ja: '画像を共有', ko: '이미지 공유', de: 'Bild teilen', fr: 'Partager l’image', es: 'Compartir imagen', pt: 'Compartilhar imagem', it: 'Condividi immagine'), icon: Icons.ios_share, onPressed: _busy ? null : _shareCard),
      const SizedBox(height: 6),
      Center(child: DsLink(label: tr(zh: '改为分享纯文字', en: 'Share the plain text instead', zht: '改為分享純文字', ja: 'テキストだけを共有', ko: '텍스트만 공유', de: 'Stattdessen nur Text teilen', fr: 'Partager plutôt le texte brut', es: 'Compartir solo el texto', pt: 'Compartilhar só o texto', it: 'Condividi solo il testo'), onPressed: _shareText)),
    ]);
  }
}

/// 360×450 card → 1080×1350 at 3×. Always the light palette.
class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.note, required this.text, required this.includeText});
  final Note note;
  final String text;
  final bool includeText;

  @override
  Widget build(BuildContext context) {
    const c = DsColors.light;
    return Container(
      width: 360,
      height: 450,
      color: c.bg,
      padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('EchoJot', style: display(16, FontWeight.w500, color: c.muted)),
        const SizedBox(height: 18),
        Text(note.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: display(26, FontWeight.w500, height: 32, color: c.ink)),
        const SizedBox(height: 14),
        if (includeText)
          Expanded(
            child: Text(text, overflow: TextOverflow.fade, style: display(15, FontWeight.w400, height: 22, color: c.ink)),
          )
        else ...[
          const Spacer(),
          VoiceLine(levels: const [], demo: true, color: c.accent, height: 46),
          const Spacer(),
        ],
        const SizedBox(height: 14),
        Text(tr(zh: '${lengthOf(text)} · 在手机上离线转写', en: '${lengthOf(text)} · transcribed offline on the phone', zht: '${lengthOf(text)} · 在手機上離線轉寫', ja: '${lengthOf(text)} · 端末内でオフライン文字起こし', ko: '${lengthOf(text)} · 휴대폰에서 오프라인 변환', de: '${lengthOf(text)} · offline auf dem Telefon transkribiert', fr: '${lengthOf(text)} · transcrit hors ligne sur le téléphone', es: '${lengthOf(text)} · transcrito sin conexión en el teléfono', pt: '${lengthOf(text)} · transcrito offline no celular', it: '${lengthOf(text)} · trascritto offline sul telefono'),
            style: sys(11, FontWeight.w400, color: c.muted)),
      ]),
    );
  }
}
