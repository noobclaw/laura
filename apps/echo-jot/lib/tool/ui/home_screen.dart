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
      DictationEngine.system => tr(zh: '设备端', en: 'On-device'),
      DictationEngine.whisper => tr(zh: 'Whisper 离线', en: 'Whisper offline'),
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
      title: tr(zh: '有录音还没转成文字', en: 'A recording was not transcribed'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          tr(
            zh: '上次转写还没完成，应用就被系统关掉了。$n 段录音还在这台手机上，现在转成笔记吗？',
            en: 'The app was closed before the last transcription finished. $n ${n == 1 ? 'recording is' : 'recordings are'} still on this phone. Turn ${n == 1 ? 'it' : 'them'} into ${n == 1 ? 'a note' : 'notes'} now?',
          ),
          style: sys(15, FontWeight.w400, height: 22, color: DsColors.of(ctx).muted),
        ),
        const SizedBox(height: 20),
        DsButton(label: tr(zh: '现在转写', en: 'Transcribe now'), onPressed: () => Navigator.pop(ctx, true)),
        const SizedBox(height: 10),
        DsButton(label: tr(zh: '删除录音', en: 'Delete recording'), secondary: true, onPressed: () => Navigator.pop(ctx, false)),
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
      if (mounted) _snack(tr(zh: '已保存', en: 'Note saved'));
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
          ));
        } else {
          _snack(tr(zh: '已保存', en: 'Note saved'));
          // G8b-7: a dictated note that reached storage is the core action.
          unawaited(ReviewPrompt.noteCoreAction());
        }
      } else if (!background && _controller.message == null) {
        // Silence never makes an empty note.
        _snack(tr(zh: '没听到内容，这条没有保存。', en: 'Nothing was heard, so no note was saved.'));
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
      action: denied ? tr(zh: '去设置', en: 'Settings') : null,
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
      tr(zh: '已删除「${note.title}」', en: 'Deleted “${note.title}”'),
      action: tr(zh: '撤销', en: 'Undo'),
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
                    tooltip: tr(zh: '搜索', en: 'Search'),
                    onPressed: () => setState(() {
                      _searchOpen = !_searchOpen;
                      if (!_searchOpen) _searchCtrl.clear();
                    }),
                    icon: Icon(_searchOpen ? Icons.close : Icons.search, color: c.ink, size: 26),
                  ),
                  IconButton(
                    tooltip: tr(zh: '设置', en: 'Settings'),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => SettingsScreen(store: _store, controller: _controller))),
                    icon: Icon(Icons.more_horiz, color: c.ink),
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
                        Text(tr(zh: '想法，留住了。', en: 'Thoughts, kept.'),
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
              hintText: tr(zh: '搜索笔记内容', en: 'Search your notes'),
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
          Text(tr(zh: '删除', en: 'Delete'), style: sys(15, FontWeight.w600, color: c.danger)),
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
          searching ? tr(zh: '没有匹配的笔记', en: 'No matching notes') : tr(zh: '说出第一条笔记', en: 'Speak your first note'),
          style: display(26, FontWeight.w500, height: 32, color: c.ink),
        ),
        const SizedBox(height: 10),
        Text(
          searching
              ? tr(zh: '换个词再试试。', en: 'Try another word.')
              : tr(
                  zh: '点「开始听写」说话，说完就是一条可搜索的文字笔记。转写全程在这台手机上完成，不上传、不留录音。\n\n试试说：「提醒我明天上午给房东打电话」',
                  en: 'Tap Start dictation and talk. What you say becomes a searchable note, transcribed on this phone with nothing uploaded and no recording kept.\n\nTry: “Remind me to call the landlord tomorrow morning.”',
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
                child: pick(engineShort(controller.engine), tr(zh: '转写引擎', en: 'Transcription engine')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: pick(DictationLanguage.label(DictationLanguage.effectiveTag), tr(zh: '听写语言', en: 'Dictation language')),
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
        DsButton(label: tr(zh: '开始听写', en: 'Start dictation'), icon: Icons.mic_none, onPressed: onStart),
        const SizedBox(height: 8),
        Text(
          whisper
              ? tr(zh: '文字留在本机。录音转写完即删除。', en: 'Words stay here. The recording is deleted after transcription.')
              : tr(zh: '文字留在本机，不保留任何录音。', en: 'Words stay here. No audio is kept.'),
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
              tr(zh: '$lang 的离线识别还没就绪。EchoJot 不会改用联网识别。', en: '$lang isn’t ready offline yet. EchoJot won’t switch to online recognition.'),
              style: sys(14, FontWeight.w400, height: 20, color: c.ink),
            ),
          ),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: DsLink(label: tr(zh: '看看怎么解决', en: 'See how to fix it'), trailingIcon: Icons.chevron_right, onPressed: onFix),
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
        ? (ctl.cancelRequested ? tr(zh: '正在收尾', en: 'Finishing') : tr(zh: '转写中', en: 'Transcribing'))
        : finishing
            ? tr(zh: '正在收尾', en: 'Wrapping up')
            : whisper
                ? tr(zh: '录音中', en: 'Recording')
                : tr(zh: '正在听', en: 'Listening');
    final empty = text.trim().isEmpty;
    final placeholder = whisper
        ? tr(zh: '停止后开始转写。', en: 'Transcribes after you stop.')
        : tr(zh: '开始说话吧，文字会出现在这里。', en: 'Start talking. The text appears here.');
    final pct = (ctl.progress * 100).round();
    return Column(children: [
      DsTopBar(
        title: transcribing ? tr(zh: '转写中', en: 'Transcribing') : tr(zh: '听写中', en: 'Dictating'),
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
                  semanticsLabel: tr(zh: '转写进度', en: 'Transcription progress'),
                  semanticsValue: '$pct%',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                [
                  if (ctl.chunkCount > 1) tr(zh: '第 ${ctl.chunk} / ${ctl.chunkCount} 段', en: 'Part ${ctl.chunk} of ${ctl.chunkCount}'),
                  if (ctl.progress > 0) '$pct%',
                  tr(zh: '只在本机', en: 'On this phone only'),
                ].join(' · '),
                style: sys(14, FontWeight.w400, color: c.muted, tabular: true),
              ),
            ] else ...[
              VoiceLine(levels: ctl.levels),
              const SizedBox(height: 4),
              Row(children: [
                Text(finishing ? tr(zh: '收尾中…', en: 'Wrapping up…') : formatElapsed(ctl.elapsed),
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
                  ? tr(zh: '提前结束的话，已转好的部分会保存。', en: 'End early and what is done so far is kept.')
                  : whisper
                      ? tr(zh: '录音只存在本机，转写完就删除。', en: 'The recording stays on this phone and is deleted once transcribed.')
                      : tr(zh: '自然地说，文字边说边出现。\n不会发送到任何服务器。', en: 'Speak naturally. The text appears as you talk.\nNothing is sent to a server.'),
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
                label: ctl.cancelRequested ? tr(zh: '正在结束…', en: 'Ending…') : tr(zh: '提前结束并保存', en: 'End early & save'),
                icon: Icons.stop_outlined,
                onPressed: ctl.cancelRequested ? null : () => widget.onStop(),
              )
            : DsButton(
                label: tr(zh: '停止并保存', en: 'Stop & save note'),
                icon: Icons.crop_square,
                onPressed: finishing ? null : () => widget.onStop(),
              ),
      ),
    ]);
  }
}
