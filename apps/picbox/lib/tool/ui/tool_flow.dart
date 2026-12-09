import 'dart:math' as math;
import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../app_theme.dart';
import '../engine/jobs.dart';
import '../engine/output.dart';
import '../engine/picker.dart';
import '../engine/resize_math.dart';
import '../models.dart';
import '../pro.dart';
import '../store.dart';
import 'result_screen.dart';
import 'widgets.dart';
import 'ds_tokens.dart';

/// Per-run facts handed to every [RunOne] call.
class RunContext {
  RunContext({required this.outDir, required this.meta});
  final String outDir;
  final ToolMeta meta;
  final Set<String> _taken = {};

  /// Unique output path for [s] with extension [ext] (no dot).
  String pathFor(SourceImage s, String ext) =>
      '$outDir/${outputFileName(s.stem, meta.suffix, ext, _taken)}';
}

typedef RunOne = Future<JobResult> Function(SourceImage src, RunContext ctx);
typedef ImagesBuilder =
    Widget Function(BuildContext context, List<SourceImage> images);

/// The shared skeleton of every tool screen: header → picked images →
/// optional preview → options → hero "Process" button; then the progress
/// sheet and the result screen. Tools only supply their options widget and
/// a per-image [runOne].
class ToolScaffold extends StatefulWidget {
  const ToolScaffold({
    super.key,
    required this.kind,
    required this.store,
    required this.options,
    required this.runOne,
    this.preview,
    this.blocker,
    this.onImagesChanged,
    this.onBeforeRun,
    this.actions = const [],
  });

  final ToolKind kind;
  final PicboxStore store;

  /// Options panel. Rebuilt whenever the image list changes.
  final ImagesBuilder options;

  /// Optional large preview shown above the options (crop editor,
  /// watermark preview).
  final ImagesBuilder? preview;

  /// Non-null = the start button is disabled and this text explains why.
  final String? blocker;
  final RunOne runOne;
  final ValueChanged<List<SourceImage>>? onImagesChanged;

  /// Called right before processing starts (persist settings, etc.).
  final VoidCallback? onBeforeRun;

  /// Extra app-bar actions.
  final List<Widget> actions;

  @override
  State<ToolScaffold> createState() => _ToolScaffoldState();
}

class _ToolScaffoldState extends State<ToolScaffold> {
  final List<SourceImage> _images = [];
  final ImageImporter _importer = ImageImporter();
  // Drives insert/remove animations of the thumbnail strip (see _ImageStrip).
  final GlobalKey<AnimatedListState> _stripKey = GlobalKey<AnimatedListState>();
  bool _importing = false;
  bool _running = false;
  bool _pressed = false;
  List<SourceImage> _excluded = const [];

  ToolMeta get meta => ToolMeta.of(widget.kind);

  // The Pro sheet is opened from this screen (locked WebP chip, batch cap),
  // so the purchase lands while it is on top. Without this the chip keeps its
  // lock and tapping it again reopens the paywall right after paying for it.
  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onStoreChanged);
    // Photos picked first on the home screen arrive here.
    final pending = widget.store.takePendingImages();
    if (pending.isNotEmpty) {
      _images.addAll(pending);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onImagesChanged?.call(List.unmodifiable(_images));
      });
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _import({required bool camera}) async {
    if (_importing) return;
    setState(() => _importing = true);
    final r = camera
        ? await _importer.captureFromCamera()
        : await _importer.pickFromLibrary(limit: pickLimit(widget.store));
    if (!mounted) return;
    final wasEmpty = _images.isEmpty;
    final from = _images.length;
    setState(() {
      _importing = false;
      _images.addAll(r.images);
    });
    // The strip is created with initialItemCount when the first pictures
    // arrive (the AnimatedSwitcher fades it in); later additions animate in
    // one by one.
    if (!wasEmpty && r.images.isNotEmpty) {
      _stripKey.currentState?.insertAllItems(
        from,
        r.images.length,
        duration: Motion.of(context, Motion.slow),
      );
    }
    widget.onImagesChanged?.call(List.unmodifiable(_images));
    if (r.error != null) {
      showNotice(
        context,
        r.error!,
        action: r.permissionDenied
            ? SnackBarAction(
                label: tr(zh: '去设置', en: 'Settings'),
                onPressed: openSystemSettings,
              )
            : null,
      );
    } else if (r.skipped.isNotEmpty) {
      showNotice(
        context,
        '${tr(zh: '已跳过', en: 'Skipped')} ${r.skipped.length}: ${r.skipped.first}'
        '${r.skipped.length > 1 ? ' …' : ''}',
      );
    } else if (r.converted > 0) {
      showNotice(
        context,
        tr(
          zh: '${r.converted} 张 HEIC 已转成 JPEG,结果将以 JPEG 输出',
          en: '${r.converted} HEIC converted to JPEG; results will be JPEG',
        ),
      );
    }
  }

  void _remove(SourceImage s) {
    final i = _images.indexWhere((e) => e.id == s.id);
    if (i < 0) return;
    if (_images.length > 1) {
      // Collapse the tile; the list itself shrinks in the same frame.
      _stripKey.currentState?.removeItem(
        i,
        (context, anim) => _StripTile.removed(image: s, animation: anim),
        duration: Motion.of(context, Motion.normal),
      );
    }
    setState(() => _images.removeAt(i));
    widget.onImagesChanged?.call(List.unmodifiable(_images));
  }

  void _clear() {
    setState(_images.clear);
    widget.onImagesChanged?.call(const []);
  }

  Future<void> _run() async {
    if (_images.isEmpty || _running) return; // double-tap guard
    setState(() => _running = true);
    try {
      await _runBatch();
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _runBatch() async {
    widget.onBeforeRun?.call();
    final dir = await WorkDirs.fresh('out');
    final ctx = RunContext(outDir: dir.path, meta: meta);
    // Free: the first $kFreeBatchLimit are processed; the rest are listed in
    // the result as not processed (never silently dropped).
    final over = !widget.store.pro && _images.length > kFreeBatchLimit;
    final batch = List<SourceImage>.from(over ? _images.take(kFreeBatchLimit) : _images);
    _excluded = over ? _images.skip(kFreeBatchLimit).toList() : const [];
    final progress = ValueNotifier<_Progress>(
      _Progress(0, batch.length, batch.first.name),
    );
    var cancelled = false;
    if (!mounted) {
      progress.dispose();
      return;
    }
    try {
      await _runWithSheet(
        batch,
        ctx,
        progress,
        () => cancelled,
        () => cancelled = true,
      );
    } finally {
      // Disposed only after the result page has been popped, i.e. long
      // after the progress sheet stopped listening.
      progress.dispose();
    }
  }

  Future<void> _runWithSheet(
    List<SourceImage> batch,
    RunContext ctx,
    ValueNotifier<_Progress> progress,
    bool Function() isCancelled,
    VoidCallback cancel,
  ) async {
    // The sheet is not dismissible by tapping outside; cancel stops after
    // the current image (the isolate finishes its picture, then we stop).
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isDismissible: false,
        enableDrag: false,
        builder: (_) => _ProgressSheet(progress: progress, onCancel: cancel),
      ),
    );
    final results = <JobResult>[];
    for (var i = 0; i < batch.length; i++) {
      if (isCancelled()) break;
      final src = batch[i];
      progress.value = _Progress(i, batch.length, src.name);
      JobResult r;
      try {
        r = await widget.runOne(src, ctx);
      } catch (e) {
        r = JobResult(source: src, error: describeJobError(e));
      }
      results.add(r);
    }
    for (final x in _excluded) {
      results.add(JobResult(
        source: x,
        error: freeLimitReason(),
      ));
    }
    progress.value = _Progress(batch.length, batch.length, '');
    if (!mounted) return;
    Navigator.of(context).pop(); // progress sheet
    if (results.isEmpty) return;
    final okCount = results.where((r) => r.ok).length;
    widget.store.addProcessed(okCount);
    widget.store.setLastBatch(widget.kind, results);
    // G8b-7: a batch with at least one finished image is the core action.
    if (okCount > 0) unawaited(ReviewPrompt.noteCoreAction());
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ResultScreen(
          meta: meta,
          results: results,
          cancelled: isCancelled(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final total = _images.fold<int>(0, (a, b) => a + b.bytes);
    final canRun =
        _images.isNotEmpty &&
        widget.blocker == null &&
        !_importing &&
        !_running;
    // Hero button: accent background with an AA foreground — lime / orange /
    // amber take charcoal ink, the darker accents keep white.
    final fill = DsColors.of(context).accent;
    final onFill = DsColors.of(context).onAccent;
    return Scaffold(
      appBar: AppBar(
        title: Text(meta.title),
        actions: [
          ...widget.actions,
          if (_images.isNotEmpty)
            IconButton(
              tooltip: tr(zh: '清空', en: 'Clear'),
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: _clear,
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                AnimatedSwitcher(
                  duration: Motion.of(context, Motion.normal),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SizeTransition(sizeFactor: anim, alignment: Alignment.topCenter, child: child),
                  ),
                  child: _images.isEmpty
                      ? _EmptyPicker(
                          key: const ValueKey('empty'),
                          meta: meta,
                          busy: _importing,
                          onPick: () => _import(camera: false),
                          onCamera: () => _import(camera: true),
                        )
                      : _ImageStrip(
                          key: const ValueKey('strip'),
                          listKey: _stripKey,
                          images: _images,
                          busy: _importing,
                          onAdd: () => _import(camera: false),
                          onCamera: () => _import(camera: true),
                          onRemove: _remove,
                          pro: widget.store.pro,
                        ),
                ),
                if (_images.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    !widget.store.pro && _images.length > kFreeBatchLimit
                        ? tr(
                            zh: '包含 $kFreeBatchLimit 张 · 其余需要 Pro · 点缩略图可移除',
                            en: '$kFreeBatchLimit included · the rest need Pro · tap × to change selection',
                          )
                        : tr(
                            zh: '${_images.length} 张 · 共 ${formatBytes(total)}',
                            en: '${_images.length} photo${_images.length == 1 ? '' : 's'} · ${formatBytes(total)} total',
                          ),
                    style: sys(11, FontWeight.w400, color: DsColors.of(context).muted),
                  ),
                ],
                if (widget.preview != null && _images.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  widget.preview!(context, List.unmodifiable(_images)),
                ],
                const SizedBox(height: 16),
                widget.options(context, List.unmodifiable(_images)),
              ],
            ),
          ),
          // Why the start button is disabled, right above it: at the end of
          // a long options list the reason was off-screen and the button just
          // looked broken.
          if (widget.blocker != null && _images.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.blocker!,
                      style: text.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
              // Hero button: squashes under the finger, and its face
              // cross-fades between "pick first" / "process N" / "working".
              child: Listener(
                onPointerDown: canRun ? (_) => setState(() => _pressed = true) : null,
                onPointerUp: (_) => setState(() => _pressed = false),
                onPointerCancel: (_) => setState(() => _pressed = false),
                child: AnimatedScale(
                  scale: _pressed ? 0.965 : 1,
                  duration: Motion.of(context, Motion.fast),
                  curve: Curves.easeOut,
                  child: FilledButton(
                    onPressed: canRun ? _run : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: canRun ? fill : null,
                      foregroundColor: canRun ? onFill : null,
                    ),
                    child: AnimatedSwitcher(
                      duration: Motion.of(context, Motion.normal),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, 0.35), end: Offset.zero).animate(anim),
                          child: child,
                        ),
                      ),
                      child: _running
                          ? Row(
                              key: const ValueKey('running'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2.2, color: onFill),
                                ),
                                const SizedBox(width: 10),
                                Text(tr(zh: '处理中…', en: 'Working…')),
                              ],
                            )
                          : Row(
                              key: ValueKey(_images.isEmpty ? 'empty' : 'ready'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(meta.icon, size: 20),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _images.isEmpty
                                        ? tr(zh: '先选择图片', en: 'Pick photos first')
                                        : meta.action(widget.store.pro ? _images.length : math.min(_images.length, kFreeBatchLimit)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPicker extends StatelessWidget {
  const _EmptyPicker({
    super.key,
    required this.meta,
    required this.busy,
    required this.onPick,
    required this.onCamera,
  });
  final ToolMeta meta;
  final bool busy;
  final VoidCallback onPick;
  final VoidCallback onCamera;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      decoration: BoxDecoration(
        color: DsColors.of(context).paper,
        border: Border.all(color: DsColors.of(context).line),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: DsColors.of(context).soft),
            child: Icon(
              Icons.add_photo_alternate_outlined,
              size: 32,
              color: DsColors.of(context).accent,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            tr(zh: '选几张图片开始', en: 'Pick some pictures to begin'),
            style: text.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            tr(
              zh: '可多选 · 免费版每次最多 $kFreeBatchLimit 张 · 图片不会离开手机',
              en: 'Multi-select · free: up to $kFreeBatchLimit per run · nothing leaves the phone',
            ),
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: busy ? null : onPick,
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_library_outlined),
                  label: Text(tr(zh: '从相册选择', en: 'From library')),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: busy ? null : onCamera,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(tr(zh: '拍摄', en: 'Take photo')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Horizontal thumbnail strip as an [AnimatedList]: new pictures scale-fade
/// in, removed ones collapse. The last item is always the pair of add
/// tiles, so image indices map 1:1 onto list indices below [images.length].
class _ImageStrip extends StatelessWidget {
  const _ImageStrip({
    super.key,
    required this.listKey,
    required this.images,
    required this.busy,
    required this.onAdd,
    required this.onCamera,
    required this.onRemove,
    required this.pro,
  });
  final GlobalKey<AnimatedListState> listKey;
  final List<SourceImage> images;
  final bool busy;
  final VoidCallback onAdd;
  final VoidCallback onCamera;
  final ValueChanged<SourceImage> onRemove;
  final bool pro;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      child: AnimatedList(
        key: listKey,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        initialItemCount: images.length + 1,
        itemBuilder: (context, i, anim) {
          if (i >= images.length) {
            return Row(
              children: [
                _AddTile(
                  icon: Icons.add_photo_alternate_outlined,
                  onTap: busy ? null : onAdd,
                  busy: busy,
                ),
                const SizedBox(width: 8),
                _AddTile(
                  icon: Icons.photo_camera_outlined,
                  onTap: busy ? null : onCamera,
                  busy: false,
                ),
              ],
            );
          }
          final s = images[i];
          return _StripTile(
            image: s,
            animation: anim,
            locked: !pro && i >= kFreeBatchLimit,
            onRemove: () => onRemove(s),
          );
        },
      ),
    );
  }
}

class _StripTile extends StatelessWidget {
  const _StripTile({
    required this.image,
    required this.animation,
    required this.locked,
    required this.onRemove,
  });

  /// Ghost used while a removed tile collapses: no remove button, no lock.
  const _StripTile.removed({required this.image, required this.animation})
      : locked = false,
        onRemove = null;

  final SourceImage image;
  final Animation<double> animation;
  final bool locked;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = image;
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return SizeTransition(
      sizeFactor: curved,
      axis: Axis.horizontal,
      child: FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.8, end: 1.0).animate(curved),
          child: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Tooltip(
                  message: '${s.name}\n${describeImage(s)}',
                  child: _FormatThumb(image: s),
                ),
                if (locked)
                  Positioned.fill(
                    child: Semantics(
                      button: true,
                      label: tr(zh: '超出免费张数,解锁 Pro', en: 'Over the free limit, unlock Pro'),
                      child: GestureDetector(
                        onTap: () => showProSheet(
                          context,
                          reason: tr(
                            zh: '免费版每次处理 $kFreeBatchLimit 张;解锁 Pro 后整批一起处理。',
                            en: 'Free batches include $kFreeBatchLimit images. Pro processes the whole batch.',
                          ),
                        ),
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.55),
                          child: const Icon(Icons.lock_outline, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                if (onRemove != null)
                  Positioned(
                    top: -6,
                    right: -6,
                    child: Material(
                      color: cs.inverseSurface,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onRemove,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.close,
                            size: 14,
                            color: cs.onInverseSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.icon, required this.onTap, required this.busy});
  final IconData icon;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: DsColors.of(context).paper,
      shape: Border.all(color: DsColors.of(context).line),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 76,
          height: 64,
          child: busy
              ? const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : Icon(icon, color: cs.primary),
        ),
      ),
    );
  }
}

class _Progress {
  const _Progress(this.done, this.total, this.current);
  final int done;
  final int total;
  final String current;
}

class _ProgressSheet extends StatelessWidget {
  const _ProgressSheet({required this.progress, required this.onCancel});
  final ValueNotifier<_Progress> progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: ValueListenableBuilder<_Progress>(
            valueListenable: progress,
            builder: (context, p, _) {
              final frac = p.total == 0 ? 0.0 : p.done / p.total;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr(zh: '正在处理…', en: 'Processing…'),
                          style: text.titleMedium,
                        ),
                      ),
                      Text(
                        '${p.done} / ${p.total}',
                        style: text.titleMedium?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // The bar glides to each new fraction instead of stepping.
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: frac),
                    duration: Motion.of(context, Motion.slow),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(value: v, minHeight: 10),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    p.current.isEmpty
                        ? tr(zh: '收尾中', en: 'Finishing')
                        : p.current,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: onCancel,
                      child: Text(
                        tr(zh: '完成当前这张后停止', en: 'Stop after this one'),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Strip thumbnail with its source format tag.
class _FormatThumb extends StatelessWidget {
  const _FormatThumb({required this.image});
  final SourceImage image;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      width: 76,
      height: 64,
      child: Stack(fit: StackFit.expand, children: [
        ColoredBox(color: c.line),
        Image.file(
          File(image.path),
          fit: BoxFit.cover,
          cacheWidth: (76 * dpr).round(),
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, color: c.muted),
        ),
        Positioned(
          left: 4,
          bottom: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            color: c.soft,
            child: Text(image.shownFormat.label, style: sys(8, FontWeight.w700, color: c.accent)),
          ),
        ),
      ]),
    );
  }
}
