import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../dictation_controller.dart';
import '../dictation_engine.dart';
import '../dictation_language.dart';
import '../note.dart';
import '../ui_common.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'language_help_screen.dart';
import 'note_screen.dart';
import 'paywall_screen.dart';
import 'prefs_screen.dart';
import 'settings_screen.dart';
import 'wave.dart';

/// Short engine name for the dock and the dictating header.
String engineShort(DictationEngine e) => switch (e) {
      DictationEngine.system => tr(zh: '设备端', en: 'On-device', zht: '裝置端', ja: 'オンデバイス', ko: '온디바이스', de: 'Auf dem Gerät', fr: 'Sur l’appareil', es: 'En el dispositivo', pt: 'No aparelho', it: 'Sul dispositivo'),
      DictationEngine.whisper => tr(zh: 'Whisper 离线', en: 'Whisper offline', zht: 'Whisper 離線', ja: 'Whisper オフライン', ko: 'Whisper 오프라인', de: 'Whisper offline', fr: 'Whisper hors ligne', es: 'Whisper sin conexión', pt: 'Whisper offline', it: 'Whisper offline'),
    };

/// Home: the notebook timeline, and — while a session runs — the dictation
/// page in its place. The session logic lives here (not in a pushed route)
/// so lifecycle handling, auto-save of a session the recognizer ends on its
/// own, and the note quota stay in one place.
class EchoJotHome extends StatefulWidget {
  const EchoJotHome({super.key, required this.store, this.controller});

  final NoteStore store;

  /// Shared app-wide controller (owned by EchoJotTool). Tests may omit it.
  final DictationController? controller;

  @override
  State<EchoJotHome> createState() => _EchoJotHomeState();
}

class _EchoJotHomeState extends State<EchoJotHome> with WidgetsBindingObserver {
  late final DictationController _controller = widget.controller ?? DictationController();
  late final bool _ownsController = widget.controller == null;
  final _searchCtrl = TextEditingController();
  bool _searchOpen = false;
  Timer? _ticker;

  /// True while [_finishSession] runs — keeps the controller's own state
  /// change from triggering a second save of the same session.
  bool _finishing = false;

  /// Last known "a session is live" state, so a session the recognizer ends
  /// on its own (fatal error) still gets saved instead of vanishing.
  bool _wasLive = false;

  NoteStore get _store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onControllerChanged);
    _store.addListener(_onStoreChanged);
    // Probe the on-device recognizer up front so home can tell the truth
    // before the user taps Start.
    unawaited(_controller.probe());
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerRecovery());
  }

  /// A Whisper note whose transcription was cut off (the app was killed in
  /// the background) left its recording behind. Offer it back instead of
  /// losing it silently.
  Future<void> _offerRecovery() async {
    final files = await _controller.unfinishedRecordings();
    if (files.isEmpty || !mounted) return;
    final n = files.length;
    final go = await dsSheet<bool>(
      context,
      title: tr(zh: '有录音还没转成文字', en: 'A recording was not transcribed', zht: '有錄音還沒轉成文字', ja: '文字起こしされていない録音があります', ko: '아직 변환되지 않은 녹음이 있어요', de: 'Eine Aufnahme wurde nicht transkribiert', fr: 'Un enregistrement n’a pas été transcrit', es: 'Hay una grabación sin transcribir', pt: 'Uma gravação não foi transcrita', it: 'Una registrazione non è stata trascritta'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          tr(
            zh: '上次转写还没完成，应用就被系统关掉了。$n 段录音还在这台手机上，现在转成笔记吗？',
            en: 'The app was closed before the last transcription finished. $n ${n == 1 ? 'recording is' : 'recordings are'} still on this phone. Turn ${n == 1 ? 'it' : 'them'} into ${n == 1 ? 'a note' : 'notes'} now?',
            zht: '上次轉寫還沒完成，App 就被系統關掉了。$n 段錄音還在這支手機上，現在轉成筆記嗎？',
            ja: '前回の文字起こしが終わる前にアプリが閉じられました。録音が $n 件この端末に残っています。いまメモにしますか？',
            ko: '지난번 변환이 끝나기 전에 앱이 닫혔습니다. 녹음 $n개가 아직 이 휴대폰에 있어요. 지금 메모로 바꿀까요?',
            de: 'Die App wurde geschlossen, bevor die letzte Transkription fertig war. ${n == 1 ? 'Eine Aufnahme ist' : '$n Aufnahmen sind'} noch auf diesem Telefon. Jetzt in ${n == 1 ? 'eine Notiz' : 'Notizen'} umwandeln?',
            fr: 'L’app a été fermée avant la fin de la dernière transcription. ${n == 1 ? 'Un enregistrement est' : '$n enregistrements sont'} encore sur ce téléphone. ${n == 1 ? 'Le transformer en note' : 'Les transformer en notes'} maintenant ?',
            es: 'La app se cerró antes de terminar la última transcripción. ${n == 1 ? 'Queda 1 grabación' : 'Quedan $n grabaciones'} en este teléfono. ¿${n == 1 ? 'Convertirla en nota' : 'Convertirlas en notas'} ahora?',
            pt: 'O app foi fechado antes de terminar a última transcrição. ${n == 1 ? 'Ainda há 1 gravação' : 'Ainda há $n gravações'} neste celular. ${n == 1 ? 'Transformar em nota' : 'Transformar em notas'} agora?',
            it: 'L’app è stata chiusa prima che l’ultima trascrizione finisse. ${n == 1 ? 'C’è ancora 1 registrazione' : 'Ci sono ancora $n registrazioni'} su questo telefono. ${n == 1 ? 'Trasformarla in nota' : 'Trasformarle in note'} ora?',
          ),
          style: sys(15, FontWeight.w400, height: 22, color: DsColors.of(ctx).muted),
        ),
        const SizedBox(height: 20),
        DsButton(label: tr(zh: '现在转写', en: 'Transcribe now', zht: '現在轉寫', ja: '今すぐ文字起こし', ko: '지금 변환', de: 'Jetzt transkribieren', fr: 'Transcrire maintenant', es: 'Transcribir ahora', pt: 'Transcrever agora', it: 'Trascrivi ora'), onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 10),
        DsButton(label: tr(zh: '删除录音', en: 'Delete recording', zht: '刪除錄音', ja: '録音を削除', ko: '녹음 삭제', de: 'Aufnahme löschen', fr: 'Supprimer l’enregistrement', es: 'Eliminar grabación', pt: 'Apagar gravação', it: 'Elimina registrazione'), secondary: true, onPressed: () => Navigator.pop(ctx, false)),
      ]),
    );
    if (go == null || !mounted) return; // dismissed: ask again next launch
    if (!go) {
      for (final f in files) {
        try {
          await f.delete();
        } catch (_) {}
      }
      return;
    }
    _finishing = true; // keeps the live-session watcher from "finishing" this
    try {
      for (final f in files) {
        final at = f.statSync().modified;
        final ms = ((f.lengthSync() - 44) / (2 * 16000) * 1000).round();
        final text = (await _controller.transcribeRecovered(f.path)).trim();
        if (text.isNotEmpty) {
          await _store.add(Note(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            createdAt: at.subtract(Duration(milliseconds: ms)),
            durationMs: ms,
            text: text,
            language: _controller.language,
          ));
        }
        if (_controller.wasCancelled) break; // the rest stay for next launch
      }
      if (mounted) _snack(tr(zh: '已保存', en: 'Note saved', zht: '已儲存', ja: 'メモを保存しました', ko: '메모를 저장했어요', de: 'Notiz gespeichert', fr: 'Note enregistrée', es: 'Nota guardada', pt: 'Nota salva', it: 'Nota salvata'));
      _showControllerMessage();
    } finally {
      _finishing = false;
      _wasLive = false;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onControllerChanged);
    _store.removeListener(_onStoreChanged);
    if (_ownsController) _controller.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {});
    // Whisper's transcribing state counts as live: the session is not over
    // until the text exists.
    // A start that never reached listening is not a session to finish: the
    // controller already explains why it failed, and finishing it here used
    // to replace that message with "Nothing was heard" (2026-12-08 G8e).
    final live = _controller.busy && _controller.state != DictationState.starting;
    if (_wasLive && !live && !_finishing) {
      _wasLive = false;
      unawaited(_finishSession());
      return;
    }
    _wasLive = live;
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The system recognizer is foreground-only: finish and save rather than
    // leave a session half-listening in the background.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      if (_controller.listening || _controller.state == DictationState.finishing) {
        unawaited(_finishSession(background: true));
      } else if (!_controller.busy) {
        // A Whisper transcription in flight is left alone (it needs no mic);
        // an idle app gives the parked model's memory back.
        unawaited(_controller.releaseWhisperIfIdle());
      }
    } else if (state == AppLifecycleState.resumed) {
      // The user may have installed a language pack while we were away.
      if (_controller.capabilities?.ready != true) unawaited(_controller.probe());
    }
  }

  bool get _systemNotReady =>
      _controller.engine == DictationEngine.system && _controller.capabilities != null && !_controller.capabilities!.ready;

  Future<void> _start() async {
    if (_controller.busy) return;
    if (!await checkNoteQuota(context, _store)) return;
    if (!mounted) return;
    if (_systemNotReady) {
      await openLanguageHelp(context, _controller);
      if (!mounted || _systemNotReady) return;
    }
    final started = await _controller.start();
    if (!started) {
      _showControllerMessage();
      return;
    }
    _wasLive = true;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  /// The stop button, the back arrow and the system back gesture all mean
  /// "stop and keep what I said". While Whisper works it means "end after this
  /// part, keep what is done".
  Future<void> _stop() async {
    if (_controller.transcribing) {
      _controller.cancelTranscription();
      return;
    }
    if (_controller.listening || _controller.state == DictationState.finishing) {
      await _finishSession();
    }
  }

  Future<void> _finishSession({bool background = false}) async {
    if (_finishing) return;
    _finishing = true;
    try {
      _ticker?.cancel();
      _ticker = null;
      final startedAt = DateTime.now().subtract(_controller.elapsed);
      final durationMs = _controller.elapsed.inMilliseconds;
      final text = background ? await _controller.stopForBackground() : await _controller.stop();
      final trimmed = (text ?? '').trim();
      if (trimmed.isNotEmpty) {
        await _store.add(Note(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          createdAt: startedAt,
          durationMs: durationMs,
          text: trimmed,
          language: _controller.language,
        ));
        final saveErr = _store.takeSaveError();
        if (saveErr != null) {
          _snack(tr(
            zh: '笔记没能写入存储（$saveErr）。请先复制文字，再检查手机空间。',
            en: 'The note could not be written to storage ($saveErr). Copy the text, then check free space.',
            zht: '筆記沒能寫入儲存空間（$saveErr）。請先複製文字，再檢查手機空間。',
            ja: 'メモを保存できませんでした（$saveErr）。テキストをコピーしてから空き容量を確認してください。',
            ko: '메모를 저장하지 못했습니다($saveErr). 텍스트를 복사한 뒤 저장 공간을 확인하세요.',
            de: 'Die Notiz konnte nicht gespeichert werden ($saveErr). Kopiere den Text und prüfe dann den freien Speicher.',
            fr: 'La note n’a pas pu être enregistrée ($saveErr). Copiez le texte, puis vérifiez l’espace libre.',
            es: 'No se pudo guardar la nota ($saveErr). Copia el texto y luego revisa el espacio libre.',
            pt: 'Não foi possível salvar a nota ($saveErr). Copie o texto e depois verifique o espaço livre.',
            it: 'Impossibile salvare la nota ($saveErr). Copia il testo, poi controlla lo spazio libero.',
          ));
        } else {
          _snack(tr(zh: '已保存', en: 'Note saved', zht: '已儲存', ja: 'メモを保存しました', ko: '메모를 저장했어요', de: 'Notiz gespeichert', fr: 'Note enregistrée', es: 'Nota guardada', pt: 'Nota salva', it: 'Nota salvata'));
          // G8b-7: a dictated note that reached storage is the core action.
          unawaited(ReviewPrompt.noteCoreAction());
        }
      } else if (!background && _controller.message == null) {
        // Silence never makes an empty note.
        _snack(tr(zh: '没听到内容，这条没有保存。', en: 'Nothing was heard, so no note was saved.', zht: '沒有聽到內容，這則沒有儲存。', ja: '何も聞き取れなかったため、メモは保存していません。', ko: '아무것도 들리지 않아 메모를 저장하지 않았어요.', de: 'Es wurde nichts gehört, daher keine Notiz gespeichert.', fr: 'Rien n’a été entendu, aucune note n’a été enregistrée.', es: 'No se oyó nada, así que no se guardó ninguna nota.', pt: 'Nada foi ouvido, então nenhuma nota foi salva.', it: 'Non si è sentito nulla, quindi nessuna nota è stata salvata.'));
      }
      _showControllerMessage();
    } finally {
      _finishing = false;
      _wasLive = false;
    }
  }

  void _showControllerMessage() {
    final msg = _controller.message;
    if (msg == null) return;
    final denied = _controller.permissionPermanentlyDenied || _controller.lastErrorNeedsSettings;
    _controller.clearMessage();
    _snack(
      msg,
      action: denied ? tr(zh: '去设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni') : null,
      onAction: denied ? _controller.openSystemSettings : null,
      long: true,
    );
  }

  void _snack(String message, {String? action, VoidCallback? onAction, bool long = false}) {
    if (!mounted) return;
    dsToast(context, message, action: action, onAction: onAction, long: long || action != null);
  }

  /// A note is often the only copy of a thought, and a swipe is easy to
  /// trigger by accident — so deletion is always undoable.
  Future<void> _deleteWithUndo(Note note) async {
    final index = _store.indexOf(note);
    await _store.remove(note);
    if (!mounted) return;
    _snack(
      tr(zh: '已删除「${note.title}」', en: 'Deleted “${note.title}”', zht: '已刪除「${note.title}」', ja: '「${note.title}」を削除しました', ko: '‘${note.title}’ 삭제됨', de: '„${note.title}“ gelöscht', fr: '« ${note.title} » supprimée', es: '«${note.title}» eliminada', pt: '“${note.title}” excluída', it: '«${note.title}» eliminata'),
      action: tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'),
      onAction: () => _store.insertAt(index < 0 ? 0 : index, note),
    );
  }

  void _openNote(Note n) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => NoteScreen(note: n, store: _store, onDelete: () => _deleteWithUndo(n)),
      ));

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final dictating = _controller.busy;
    return PopScope(
      canPop: !dictating,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && dictating) unawaited(_stop());
      },
      child: Scaffold(
        backgroundColor: c.bg,
        body: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 280),
          switchInCurve: const Cubic(.23, 1, .32, 1),
          child: dictating
              ? _DictatingView(key: const ValueKey('dictating'), controller: _controller, onStop: _stop)
              : ValueListenableBuilder<DictationEngine>(
                  key: const ValueKey('timeline'),
                  valueListenable: DictationEnginePref.current,
                  builder: (context, _, _) => _timeline(c),
                ),
        ),
      ),
    );
  }

  Widget _timeline(DsColors c) {
    final notes = _store.search(_searchCtrl.text);
    final searching = _searchCtrl.text.trim().isNotEmpty;
    final whisper = _controller.engine == DictationEngine.whisper;
    return SafeArea(
      bottom: false,
      child: Column(children: [
        Expanded(
          child: CustomScrollView(slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 4, 12, 0),
              sliver: SliverToBoxAdapter(
                child: Row(children: [
                  Expanded(child: Text(Branding.appName, style: display(26, FontWeight.w500, color: c.ink))),
                  IconButton(
                    tooltip: tr(zh: '搜索', en: 'Search', zht: '搜尋', ja: '検索', ko: '검색', de: 'Suchen', fr: 'Rechercher', es: 'Buscar', pt: 'Buscar', it: 'Cerca'),
                    onPressed: () => setState(() {
                      _searchOpen = !_searchOpen;
                      if (!_searchOpen) _searchCtrl.clear();
                    }),
                    icon: Icon(_searchOpen ? Icons.close : Icons.search, color: c.ink, size: 26),
                  ),
                  IconButton(
                    tooltip: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => SettingsScreen(store: _store, controller: _controller))),
                    icon: Icon(Icons.settings_outlined, color: c.ink),
                  ),
                ]),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
              sliver: SliverToBoxAdapter(
                child: _searchOpen
                    ? _SearchField(controller: _searchCtrl, onChanged: () => setState(() {}))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(formatTodayLine(DateTime.now()), style: sys(14, FontWeight.w400, color: c.muted)),
                        const SizedBox(height: 2),
                        Text(tr(zh: '想法，留住了。', en: 'Thoughts, kept.', zht: '想法，留住了。', ja: '思いつきを、残す。', ko: '생각, 놓치지 않게.', de: 'Gedanken, festgehalten.', fr: 'Vos idées, gardées.', es: 'Ideas, guardadas.', pt: 'Ideias, guardadas.', it: 'Pensieri, al sicuro.'),
                            style: display(46, FontWeight.w500, height: 52, color: c.ink)),
                      ]),
              ),
            ),
            if (_store.loadError != null)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(24, 8, 24, 0),
                sliver: SliverToBoxAdapter(child: _LoadErrorNotice()),
              ),
            if (_systemNotReady)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                sliver: SliverToBoxAdapter(
                  child: _NotReadyNotice(onFix: () => openLanguageHelp(context, _controller)),
                ),
              ),
            if (notes.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyTimeline(searching: searching),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                sliver: SliverList.builder(
                  itemCount: notes.length,
                  itemBuilder: (context, i) => NoteRow(
                    note: notes[i],
                    onTap: () => _openNote(notes[i]),
                    onDelete: () => _deleteWithUndo(notes[i]),
                  ),
                ),
              ),
          ]),
        ),
        _Dock(
          controller: _controller,
          whisper: whisper,
          onStart: _start,
          onPrefs: () => openPrefs(context, _controller),
        ),
      ]),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.control),
        border: Border.all(color: c.accent, width: 2),
      ),
      child: Row(children: [
        Icon(Icons.search, color: c.muted, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: controller,
            autofocus: true,
            onChanged: (_) => onChanged(),
            textInputAction: TextInputAction.search,
            cursorColor: c.accent,
            style: sys(17, FontWeight.w400, color: c.ink),
            decoration: InputDecoration.collapsed(
              hintText: tr(zh: '搜索笔记内容', en: 'Search your notes', zht: '搜尋筆記內容', ja: 'メモを検索', ko: '메모 검색', de: 'Notizen durchsuchen', fr: 'Rechercher dans vos notes', es: 'Buscar en tus notas', pt: 'Buscar nas notas', it: 'Cerca nelle note'),
              hintStyle: sys(17, FontWeight.w400, color: c.muted),
            ),
          ),
        ),
      ]),
    );
  }
}

/// One note on the timeline: serif title, a two-line excerpt in the same
/// voice, then duration · length · when. Swipe left to delete (undoable).
class NoteRow extends StatelessWidget {
  const NoteRow({super.key, required this.note, required this.onTap, required this.onDelete});
  final Note note;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final excerpt = noteExcerpt(note);
    return Dismissible(
      key: ValueKey(note.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: c.soft,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.delete_outline, color: c.danger),
          const SizedBox(width: 6),
          Text(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina'), style: sys(15, FontWeight.w600, color: c.danger)),
        ]),
      ),
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(note.title,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: display(24, FontWeight.w500, height: 30, color: c.ink)),
            if (excerpt.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(excerpt,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: display(18, FontWeight.w400, height: 26, color: c.muted)),
            ],
            const SizedBox(height: 12),
            Text(noteMeta(note), style: sys(12, FontWeight.w400, color: c.muted, tabular: true)),
          ]),
        ),
      ),
    );
  }
}

class _EmptyTimeline extends StatelessWidget {
  const _EmptyTimeline({required this.searching});
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(height: 1, color: c.line),
        const SizedBox(height: 24),
        Text(
          searching ? tr(zh: '没有匹配的笔记', en: 'No matching notes', zht: '沒有符合的筆記', ja: '一致するメモはありません', ko: '일치하는 메모가 없어요', de: 'Keine passenden Notizen', fr: 'Aucune note correspondante', es: 'No hay notas que coincidan', pt: 'Nenhuma nota encontrada', it: 'Nessuna nota corrispondente') : tr(zh: '说出第一条笔记', en: 'Speak your first note', zht: '說出第一則筆記', ja: '最初のメモを話してみましょう', ko: '첫 메모를 말해 보세요', de: 'Sprich deine erste Notiz', fr: 'Dictez votre première note', es: 'Dicta tu primera nota', pt: 'Fale sua primeira nota', it: 'Detta la tua prima nota'),
          style: display(26, FontWeight.w500, height: 32, color: c.ink),
        ),
        const SizedBox(height: 10),
        Text(
          searching
              ? tr(zh: '换个词再试试。', en: 'Try another word.', zht: '換個詞再試試。', ja: '別の言葉で試してください。', ko: '다른 단어로 찾아보세요.', de: 'Versuch es mit einem anderen Wort.', fr: 'Essayez un autre mot.', es: 'Prueba con otra palabra.', pt: 'Tente outra palavra.', it: 'Prova con un’altra parola.')
              : tr(
                  zh: '点「开始听写」说话，说完就是一条可搜索的文字笔记。转写全程在这台手机上完成，不上传、不留录音。\n\n试试说：「提醒我明天上午给房东打电话」',
                  en: 'Tap Start dictation and talk. What you say becomes a searchable note, transcribed on this phone with nothing uploaded and no recording kept.\n\nTry: “Remind me to call the landlord tomorrow morning.”',
                  zht: '點「開始聽寫」說話，說完就是一則可搜尋的文字筆記。轉寫全程在這支手機上完成，不上傳、不留錄音。\n\n試試說：「提醒我明天早上打電話給房東」',
                  ja: '「音声入力を開始」をタップして話すだけ。話した内容は検索できるメモになり、文字起こしはこの端末内で行われます。アップロードも録音の保存もありません。\n\n例：「明日の朝、大家さんに電話するのを忘れないで」',
                  ko: '‘받아쓰기 시작’을 누르고 말해 보세요. 말한 내용이 검색 가능한 메모가 되며, 변환은 이 휴대폰 안에서 이루어집니다. 업로드도 녹음 보관도 없습니다.\n\n예: “내일 아침에 집주인에게 전화하라고 알려 줘.”',
                  de: 'Tippe auf „Diktat starten“ und sprich. Was du sagst, wird zu einer durchsuchbaren Notiz – transkribiert auf diesem Telefon, ohne Upload und ohne gespeicherte Aufnahme.\n\nProbier: „Erinnere mich, morgen früh den Vermieter anzurufen.“',
                  fr: 'Touchez « Commencer la dictée » et parlez. Ce que vous dites devient une note consultable, transcrite sur ce téléphone, sans envoi ni enregistrement conservé.\n\nEssayez : « Rappelle-moi d’appeler le propriétaire demain matin. »',
                  es: 'Toca «Empezar a dictar» y habla. Lo que digas se convierte en una nota que puedes buscar, transcrita en este teléfono, sin subir nada ni guardar la grabación.\n\nPrueba: «Recuérdame llamar al casero mañana por la mañana».',
                  pt: 'Toque em “Começar a ditar” e fale. O que você disser vira uma nota pesquisável, transcrita neste celular, sem envio e sem gravação guardada.\n\nExperimente: “Me lembre de ligar para o proprietário amanhã de manhã.”',
                  it: 'Tocca «Inizia a dettare» e parla. Quello che dici diventa una nota ricercabile, trascritta su questo telefono, senza caricamenti e senza conservare la registrazione.\n\nProva: «Ricordami di chiamare il padrone di casa domattina.»',
                ),
          style: display(18, FontWeight.w400, height: 27, color: c.muted),
        ),
      ]),
    );
  }
}

/// Bottom dock: engine and language on one line, the voice line, Start.
class _Dock extends StatelessWidget {
  const _Dock({required this.controller, required this.whisper, required this.onStart, required this.onPrefs});
  final DictationController controller;
  final bool whisper;
  final VoidCallback onStart;
  final VoidCallback onPrefs;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget pick(String label, String semantic) => Semantics(
          button: true,
          label: semantic,
          child: InkWell(
            onTap: onPrefs,
            borderRadius: BorderRadius.circular(DsRadius.control),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                  child: Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: sys(15, FontWeight.w600, color: c.accent)),
                ),
                const SizedBox(width: 4),
                Icon(Icons.keyboard_arrow_down, size: 20, color: c.accent),
              ]),
            ),
          ),
        );
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
      padding: EdgeInsets.fromLTRB(24, 6, 24, 6 + MediaQuery.of(context).viewPadding.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListenableBuilder(
          listenable: DictationLanguage.override,
          builder: (context, _) => Row(children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: pick(engineShort(controller.engine), tr(zh: '转写引擎', en: 'Transcription engine', zht: '轉寫引擎', ja: '文字起こしエンジン', ko: '변환 엔진', de: 'Transkriptions-Engine', fr: 'Moteur de transcription', es: 'Motor de transcripción', pt: 'Motor de transcrição', it: 'Motore di trascrizione')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: pick(DictationLanguage.label(DictationLanguage.effectiveTag), tr(zh: '听写语言', en: 'Dictation language', zht: '聽寫語言', ja: '音声入力の言語', ko: '받아쓰기 언어', de: 'Diktiersprache', fr: 'Langue de dictée', es: 'Idioma del dictado', pt: 'Idioma do ditado', it: 'Lingua di dettatura')),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 6),
        // The idle voice line: a rule with one short mark where the voice
        // will appear.
        SizedBox(
          height: 18,
          child: Stack(alignment: Alignment.center, children: [
            Container(height: 1, color: c.line),
            Container(height: 2, width: 52, color: c.accent),
          ]),
        ),
        const SizedBox(height: 10),
        DsButton(label: tr(zh: '开始听写', en: 'Start dictation', zht: '開始聽寫', ja: '音声入力を開始', ko: '받아쓰기 시작', de: 'Diktat starten', fr: 'Commencer la dictée', es: 'Empezar a dictar', pt: 'Começar a ditar', it: 'Inizia a dettare'), icon: Icons.mic_none, onPressed: onStart),
        const SizedBox(height: 8),
        Text(
          whisper
              ? tr(zh: '文字留在本机。录音转写完即删除。', en: 'Words stay here. The recording is deleted after transcription.', zht: '文字留在本機。錄音轉寫完即刪除。', ja: '文字は端末内に。録音は文字起こし後に削除します。', ko: '텍스트는 휴대폰에. 녹음은 변환 후 삭제됩니다.', de: 'Der Text bleibt hier. Die Aufnahme wird nach der Transkription gelöscht.', fr: 'Le texte reste ici. L’enregistrement est supprimé après la transcription.', es: 'El texto se queda aquí. La grabación se borra tras la transcripción.', pt: 'O texto fica aqui. A gravação é apagada após a transcrição.', it: 'Il testo resta qui. La registrazione viene eliminata dopo la trascrizione.')
              : tr(zh: '文字留在本机，不保留任何录音。', en: 'Words stay here. No audio is kept.', zht: '文字留在本機，不保留任何錄音。', ja: '文字は端末内に。音声は残しません。', ko: '텍스트는 휴대폰에. 음성은 남기지 않아요.', de: 'Der Text bleibt hier. Kein Audio wird gespeichert.', fr: 'Le texte reste ici. Aucun audio n’est conservé.', es: 'El texto se queda aquí. No se guarda audio.', pt: 'O texto fica aqui. Nenhum áudio é guardado.', it: 'Il testo resta qui. Nessun audio viene conservato.'),
          textAlign: TextAlign.center,
          style: sys(13, FontWeight.w400, color: c.muted),
        ),
      ]),
    );
  }
}

class _LoadErrorNotice extends StatelessWidget {
  const _LoadErrorNotice();

  @override
  Widget build(BuildContext context) => DsNote(
        icon: Icons.warning_amber_rounded,
        text: tr(
          zh: '上次的笔记文件读不出来，已原样备份到应用目录（notes.json.corrupt-…），这里从空列表开始。新笔记会正常保存。',
          en: 'The previous notes file could not be read. It was kept as notes.json.corrupt-… in the app folder and the list starts empty. New notes save normally.',
          zht: '上次的筆記檔讀不出來，已原樣備份到 App 目錄（notes.json.corrupt-…），這裡從空清單開始。新筆記會正常儲存。',
          ja: '前回のメモファイルを読み込めなかったため、アプリのフォルダに notes.json.corrupt-… として保管し、空の一覧から始めます。新しいメモは通常どおり保存されます。',
          ko: '이전 메모 파일을 읽지 못해 앱 폴더에 notes.json.corrupt-…로 보관하고 빈 목록으로 시작합니다. 새 메모는 정상적으로 저장됩니다.',
          de: 'Die bisherige Notizdatei war nicht lesbar. Sie wurde als notes.json.corrupt-… im App-Ordner aufbewahrt, die Liste beginnt leer. Neue Notizen werden normal gespeichert.',
          fr: 'Le fichier de notes précédent était illisible. Il a été conservé sous notes.json.corrupt-… dans le dossier de l’app et la liste repart de zéro. Les nouvelles notes s’enregistrent normalement.',
          es: 'No se pudo leer el archivo de notas anterior. Se guardó como notes.json.corrupt-… en la carpeta de la app y la lista empieza vacía. Las notas nuevas se guardan con normalidad.',
          pt: 'O arquivo de notas anterior não pôde ser lido. Ele foi guardado como notes.json.corrupt-… na pasta do app e a lista começa vazia. As notas novas são salvas normalmente.',
          it: 'Il file delle note precedente non era leggibile. È stato conservato come notes.json.corrupt-… nella cartella dell’app e l’elenco riparte vuoto. Le nuove note si salvano normalmente.',
        ),
      );
}

class _NotReadyNotice extends StatelessWidget {
  const _NotReadyNotice({required this.onFix});
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final lang = DictationLanguage.label(DictationLanguage.effectiveTag);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline, size: 18, color: c.ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tr(zh: '$lang 的离线识别还没就绪。EchoJot 不会改用联网识别。', en: '$lang isn’t ready offline yet. EchoJot won’t switch to online recognition.', zht: '$lang 的離線辨識還沒準備好。EchoJot 不會改用連網辨識。', ja: '$langのオフライン認識はまだ準備できていません。EchoJot はオンライン認識に切り替えません。', ko: '$lang 오프라인 인식이 아직 준비되지 않았습니다. EchoJot은 온라인 인식으로 바꾸지 않습니다.', de: '$lang ist offline noch nicht bereit. EchoJot wechselt nicht zur Online-Erkennung.', fr: '$lang n’est pas encore prêt hors ligne. EchoJot ne passe pas à la reconnaissance en ligne.', es: '$lang aún no está listo sin conexión. EchoJot no pasará al reconocimiento en línea.', pt: '$lang ainda não está pronto offline. O EchoJot não muda para reconhecimento online.', it: '$lang non è ancora pronto offline. EchoJot non passa al riconoscimento online.'),
              style: sys(14, FontWeight.w400, height: 20, color: c.ink),
            ),
          ),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: DsLink(label: tr(zh: '看看怎么解决', en: 'See how to fix it', zht: '看看怎麼解決', ja: '解決方法を見る', ko: '해결 방법 보기', de: 'So behebst du es', fr: 'Voir comment régler', es: 'Ver cómo arreglarlo', pt: 'Ver como resolver', it: 'Scopri come risolvere'), trailingIcon: Icons.chevron_right, onPressed: onFix),
        ),
      ]),
    );
  }
}

/// The dictation page: what was heard, the voice line, time and length, Stop.
class _DictatingView extends StatefulWidget {
  const _DictatingView({super.key, required this.controller, required this.onStop});
  final DictationController controller;
  final Future<void> Function() onStop;

  @override
  State<_DictatingView> createState() => _DictatingViewState();
}

class _DictatingViewState extends State<_DictatingView> {
  final _scroll = ScrollController();
  String _lastText = '';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final ctl = widget.controller;
    final whisper = ctl.engine == DictationEngine.whisper;
    final transcribing = ctl.transcribing;
    final finishing = ctl.state == DictationState.finishing;
    final text = ctl.previewText;
    if (text != _lastText) {
      _lastText = text;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
    }
    final status = transcribing
        ? (ctl.cancelRequested ? tr(zh: '正在收尾', en: 'Finishing', zht: '正在收尾', ja: '仕上げ中', ko: '마무리 중', de: 'Wird beendet', fr: 'Finalisation', es: 'Terminando', pt: 'Finalizando', it: 'Sto finendo') : tr(zh: '转写中', en: 'Transcribing', zht: '轉寫中', ja: '文字起こし中', ko: '변환 중', de: 'Transkribiert', fr: 'Transcription', es: 'Transcribiendo', pt: 'Transcrevendo', it: 'Trascrizione'))
        : finishing
            ? tr(zh: '正在收尾', en: 'Wrapping up', zht: '正在收尾', ja: '仕上げ中', ko: '마무리 중', de: 'Abschluss', fr: 'Finalisation', es: 'Terminando', pt: 'Finalizando', it: 'Sto finendo')
            : whisper
                ? tr(zh: '录音中', en: 'Recording', zht: '錄音中', ja: '録音中', ko: '녹음 중', de: 'Aufnahme', fr: 'Enregistrement', es: 'Grabando', pt: 'Gravando', it: 'Registrazione')
                : tr(zh: '正在听', en: 'Listening', zht: '正在聽', ja: '聞き取り中', ko: '듣는 중', de: 'Hört zu', fr: 'À l’écoute', es: 'Escuchando', pt: 'Ouvindo', it: 'In ascolto');
    final empty = text.trim().isEmpty;
    final placeholder = whisper
        ? tr(zh: '停止后开始转写。', en: 'Transcribes after you stop.', zht: '停止後開始轉寫。', ja: '停止すると文字起こしが始まります。', ko: '멈추면 변환을 시작합니다.', de: 'Wird nach dem Stoppen transkribiert.', fr: 'La transcription commence à l’arrêt.', es: 'Se transcribe al detenerte.', pt: 'Transcreve quando você parar.', it: 'Trascrive quando ti fermi.')
        : tr(zh: '开始说话吧，文字会出现在这里。', en: 'Start talking. The text appears here.', zht: '開始說話吧，文字會出現在這裡。', ja: '話しかけてください。ここに文字が表示されます。', ko: '말해 보세요. 여기에 텍스트가 나타납니다.', de: 'Sprich los. Der Text erscheint hier.', fr: 'Parlez. Le texte s’affiche ici.', es: 'Empieza a hablar. El texto aparece aquí.', pt: 'Comece a falar. O texto aparece aqui.', it: 'Inizia a parlare. Il testo appare qui.');
    final pct = (ctl.progress * 100).round();
    return Column(children: [
      DsTopBar(
        title: transcribing ? tr(zh: '转写中', en: 'Transcribing', zht: '轉寫中', ja: '文字起こし中', ko: '변환 중', de: 'Transkribiert', fr: 'Transcription', es: 'Transcribiendo', pt: 'Transcrevendo', it: 'Trascrizione') : tr(zh: '听写中', en: 'Dictating', zht: '聽寫中', ja: '音声入力中', ko: '받아쓰는 중', de: 'Diktat', fr: 'Dictée', es: 'Dictando', pt: 'Ditando', it: 'Dettatura'),
        onBack: () => widget.onStop(),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('${engineShort(ctl.engine)} · ${DictationLanguage.label(ctl.language)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: sys(14, FontWeight.w400, color: c.muted)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(DsRadius.control)),
                child: Text(status, style: sys(13, FontWeight.w600, color: c.accent)),
              ),
            ]),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                child: Semantics(
                  liveRegion: true,
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: empty ? placeholder : text),
                      if (!empty && !transcribing)
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Container(width: 2, height: 30, margin: const EdgeInsets.only(left: 2), color: c.accent),
                        ),
                    ]),
                    style: display(30, FontWeight.w400, height: 42, color: empty ? c.muted : c.ink),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(height: 1, color: c.line),
            const SizedBox(height: 12),
            if (transcribing) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: ctl.progress <= 0 ? null : ctl.progress,
                  minHeight: 4,
                  backgroundColor: c.line,
                  color: c.accent,
                  semanticsLabel: tr(zh: '转写进度', en: 'Transcription progress', zht: '轉寫進度', ja: '文字起こしの進行状況', ko: '변환 진행률', de: 'Fortschritt der Transkription', fr: 'Progression de la transcription', es: 'Progreso de la transcripción', pt: 'Progresso da transcrição', it: 'Avanzamento della trascrizione'),
                  semanticsValue: '$pct%',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                [
                  if (ctl.chunkCount > 1) tr(zh: '第 ${ctl.chunk} / ${ctl.chunkCount} 段', en: 'Part ${ctl.chunk} of ${ctl.chunkCount}', zht: '第 ${ctl.chunk} / ${ctl.chunkCount} 段', ja: 'パート ${ctl.chunk} / ${ctl.chunkCount}', ko: '${ctl.chunkCount}개 중 ${ctl.chunk}번째', de: 'Teil ${ctl.chunk} von ${ctl.chunkCount}', fr: 'Partie ${ctl.chunk} sur ${ctl.chunkCount}', es: 'Parte ${ctl.chunk} de ${ctl.chunkCount}', pt: 'Parte ${ctl.chunk} de ${ctl.chunkCount}', it: 'Parte ${ctl.chunk} di ${ctl.chunkCount}'),
                  if (ctl.progress > 0) '$pct%',
                  tr(zh: '只在本机', en: 'On this phone only', zht: '只在本機', ja: 'この端末内のみ', ko: '이 휴대폰에서만', de: 'Nur auf diesem Telefon', fr: 'Sur ce téléphone uniquement', es: 'Solo en este teléfono', pt: 'Só neste celular', it: 'Solo su questo telefono'),
                ].join(' · '),
                style: sys(14, FontWeight.w400, color: c.muted, tabular: true),
              ),
            ] else ...[
              VoiceLine(levels: ctl.levels),
              const SizedBox(height: 4),
              Row(children: [
                Text(finishing ? tr(zh: '收尾中…', en: 'Wrapping up…', zht: '收尾中…', ja: '仕上げ中…', ko: '마무리 중…', de: 'Wird abgeschlossen …', fr: 'Finalisation…', es: 'Terminando…', pt: 'Finalizando…', it: 'Sto finendo…') : formatElapsed(ctl.elapsed),
                    style: sys(15, FontWeight.w400, color: c.muted, tabular: true)),
                const Spacer(),
                Text(empty ? '' : lengthOf(text), style: sys(15, FontWeight.w400, color: c.muted, tabular: true)),
              ]),
            ],
            const SizedBox(height: 12),
            Container(height: 1, color: c.line),
            const SizedBox(height: 14),
            Text(
              transcribing
                  ? tr(zh: '提前结束的话，已转好的部分会保存。', en: 'End early and what is done so far is kept.', zht: '提前結束的話，已轉好的部分會保留。', ja: '途中で終えても、変換済みの部分は残ります。', ko: '일찍 끝내도 이미 변환된 부분은 저장됩니다.', de: 'Wenn du früher beendest, bleibt das Fertige erhalten.', fr: 'Arrêtez plus tôt et la partie déjà faite est conservée.', es: 'Si terminas antes, se conserva lo ya hecho.', pt: 'Se encerrar antes, o que já foi feito é mantido.', it: 'Se termini prima, la parte già fatta viene conservata.')
                  : whisper
                      ? tr(zh: '录音只存在本机，转写完就删除。', en: 'The recording stays on this phone and is deleted once transcribed.', zht: '錄音只存在本機，轉寫完就刪除。', ja: '録音は端末内に置かれ、文字起こし後に削除されます。', ko: '녹음은 이 휴대폰에만 있고 변환이 끝나면 삭제됩니다.', de: 'Die Aufnahme bleibt auf diesem Telefon und wird nach der Transkription gelöscht.', fr: 'L’enregistrement reste sur ce téléphone et est supprimé une fois transcrit.', es: 'La grabación se queda en este teléfono y se borra al transcribirse.', pt: 'A gravação fica neste celular e é apagada depois de transcrita.', it: 'La registrazione resta su questo telefono e viene eliminata dopo la trascrizione.')
                      : tr(zh: '自然地说，文字边说边出现。\n不会发送到任何服务器。', en: 'Speak naturally. The text appears as you talk.\nNothing is sent to a server.', zht: '自然地說，文字邊說邊出現。\n不會傳送到任何伺服器。', ja: '自然に話してください。話すそばから文字になります。\nサーバーには何も送りません。', ko: '자연스럽게 말하세요. 말하는 대로 텍스트가 나타납니다.\n어떤 서버로도 전송하지 않습니다.', de: 'Sprich ganz normal. Der Text erscheint beim Sprechen.\nNichts wird an einen Server gesendet.', fr: 'Parlez naturellement. Le texte s’écrit pendant que vous parlez.\nRien n’est envoyé à un serveur.', es: 'Habla con naturalidad. El texto aparece mientras hablas.\nNo se envía nada a ningún servidor.', pt: 'Fale naturalmente. O texto aparece enquanto você fala.\nNada é enviado a um servidor.', it: 'Parla con naturalezza. Il testo appare mentre parli.\nNiente viene inviato a un server.'),
              style: sys(14, FontWeight.w400, height: 20, color: c.muted),
            ),
          ]),
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(24, 12, 24, 12 + MediaQuery.of(context).viewPadding.bottom),
        child: transcribing
            ? DsButton(
                secondary: true,
                label: ctl.cancelRequested ? tr(zh: '正在结束…', en: 'Ending…', zht: '正在結束…', ja: '終了しています…', ko: '끝내는 중…', de: 'Wird beendet …', fr: 'Arrêt en cours…', es: 'Terminando…', pt: 'Encerrando…', it: 'Sto terminando…') : tr(zh: '提前结束并保存', en: 'End early & save', zht: '提前結束並儲存', ja: '途中で終えて保存', ko: '일찍 끝내고 저장', de: 'Früher beenden & sichern', fr: 'Arrêter et enregistrer', es: 'Terminar y guardar', pt: 'Encerrar e salvar', it: 'Termina e salva'),
                icon: Icons.stop_outlined,
                onPressed: ctl.cancelRequested ? null : () => widget.onStop(),
              )
            : DsButton(
                label: tr(zh: '停止并保存', en: 'Stop & save note', zht: '停止並儲存', ja: '停止して保存', ko: '멈추고 저장', de: 'Stoppen & sichern', fr: 'Arrêter et enregistrer', es: 'Detener y guardar', pt: 'Parar e salvar', it: 'Ferma e salva'),
                icon: Icons.crop_square,
                onPressed: finishing ? null : () => widget.onStop(),
              ),
      ),
    ]);
  }
}
