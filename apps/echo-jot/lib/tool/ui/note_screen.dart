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
        tr(zh: '保存失败：$err。请先复制文字，再检查手机空间。', en: 'Save failed: $err. Copy the text, then check free space.'),
        long: true,
      );
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _text.text));
    if (mounted) dsToast(context, tr(zh: '已复制', en: 'Copied'));
  }

  /// Share: a branded 1080×1350 card (words hidden unless the user turns
  /// them on) or, deliberately, the plain text.
  Future<void> _share() async {
    if (_text.text.trim().isEmpty) return;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    await dsSheet<void>(
      context,
      title: tr(zh: '分享笔记', en: 'Share note'),
      builder: (ctx) => _ShareBody(note: widget.note, text: _text.text.trim(), origin: origin),
    );
  }

  Future<void> _delete() async {
    final c = DsColors.of(context);
    final title = firstSentenceTitle(_text.text, emptyLabel: tr(zh: '(空白笔记)', en: '(empty note)'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(zh: '删除「$title」？', en: 'Delete “$title”?')),
        content: Text(tr(zh: '删除后几秒内可以在首页撤销。', en: 'You can undo this on the home screen for a few seconds.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr(zh: '保留', en: 'Keep it'), style: sys(16, FontWeight.w600, color: c.ink))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr(zh: '删除', en: 'Delete'), style: sys(16, FontWeight.w600, color: c.danger))),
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
    final title = firstSentenceTitle(_text.text, emptyLabel: tr(zh: '(空白笔记)', en: '(empty note)'));
    final (IconData icon, String label) = switch (_state) {
      _SaveState.saved => (Icons.check, tr(zh: '已自动保存', en: 'Autosaved')),
      _SaveState.pending => (Icons.more_horiz, tr(zh: '保存中', en: 'Saving')),
      _SaveState.failed => (Icons.error_outline, tr(zh: '未保存', en: 'Not saved')),
    };
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _save();
      },
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: DsTopBar(title: tr(zh: '笔记', en: 'Note')),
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
                      hintText: tr(zh: '转写的文字在这里，可以直接修改', en: 'Your dictated text. Edit it freely.'),
                      hintStyle: display(22, FontWeight.w400, color: c.muted),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(tr(zh: '点文字即可修改，改动会自动保存。', en: 'Tap the text to edit. Changes save automatically.'),
                      style: sys(14, FontWeight.w400, color: c.muted)),
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: DsLink(label: tr(zh: '删除笔记', en: 'Delete note'), icon: Icons.delete_outline, color: c.danger, onPressed: _delete),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
              child: Row(children: [
                Expanded(child: DsButton(secondary: true, label: tr(zh: '复制文字', en: 'Copy text'), icon: Icons.copy_outlined, onPressed: _copy)),
                const SizedBox(width: 12),
                Expanded(
                  child: DsButton(
                    label: tr(zh: '分享笔记', en: 'Share note'),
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
      if (mounted) dsToast(context, tr(zh: '分享失败,请重试。', en: 'Could not share. Please try again.'), long: true);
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
        title: Text(tr(zh: '包含笔记文字', en: 'Include the text'), style: sys(15, FontWeight.w400, color: c.ink)),
        subtitle: Text(tr(zh: '默认只显示标题和字数', en: 'Off: only the title and word count'), style: sys(12, FontWeight.w400, color: c.muted)),
        value: _includeText,
        onChanged: (v) => setState(() => _includeText = v),
      ),
      const SizedBox(height: 8),
      DsButton(label: tr(zh: '分享图片', en: 'Share image'), icon: Icons.ios_share, onPressed: _busy ? null : _shareCard),
      const SizedBox(height: 6),
      Center(child: DsLink(label: tr(zh: '改为分享纯文字', en: 'Share the plain text instead'), onPressed: _shareText)),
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
        Text(tr(zh: '${lengthOf(text)} · 在手机上离线转写', en: '${lengthOf(text)} · transcribed offline on the phone'),
            style: sys(11, FontWeight.w400, color: c.muted)),
      ]),
    );
  }
}
