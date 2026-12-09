import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../engine/output.dart';
import '../engine/resize_math.dart';
import '../models.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'widgets.dart';
import '../pro.dart';
import '../store.dart';

/// Results of one run: per-image before/after rows, a save-to-Photos hero
/// button and a share button. Tapping a row opens the swipe comparison.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.meta, required this.results, this.cancelled = false});
  final ToolMeta meta;
  final List<JobResult> results;
  final bool cancelled;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

/// One line under the headline, about what the tool changed.
String _detail(ToolKind kind, List<JobResult> ok) {
  if (ok.isEmpty) return '';
  final first = ok.first;
  final s = first.source;
  final dims = '${s.width} × ${s.height} → ${first.outputWidth ?? s.width} × ${first.outputHeight ?? s.height}';
  final more = ok.length > 1 ? tr(zh: '(第 1 张)', en: ' (first photo)') : '';
  final before = ok.fold<int>(0, (a, r) => a + r.source.bytes);
  final after = ok.fold<int>(0, (a, r) => a + (r.outputBytes ?? r.source.bytes));
  return switch (kind) {
    ToolKind.compress => '${formatBytes(before)} → ${formatBytes(after)}',
    ToolKind.resize => '$dims$more · ${formatBytes(before)} → ${formatBytes(after)}',
    ToolKind.convert => '${s.shownFormat.label} → ${(first.outputFormat ?? s.shownFormat).label}$more',
    ToolKind.crop => '$dims$more',
    ToolKind.metadata => tr(zh: '位置、相机型号、拍摄时间已删除', en: 'Location, camera and capture time removed'),
    ToolKind.watermark => '${s.width} × ${s.height}$more',
  };
}

class _ResultScreenState extends State<ResultScreen> {
  bool _saving = false;
  bool _saved = false;
  bool _sharing = false;

  int get _okCount => widget.results.where((r) => r.ok).length;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final o = await saveResultsToPhotos(widget.results);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = o.saved > 0;
    });
    if (o.error != null) {
      showNotice(context, o.error!,
          action: o.permanentlyDenied
              ? SnackBarAction(label: tr(zh: '去设置', en: 'Settings'), onPressed: openSystemSettings)
              : null);
    } else if (o.failed > 0) {
      showNotice(context, tr(zh: '已保存 ${o.saved} 张,${o.failed} 张失败', en: 'Saved ${o.saved}, ${o.failed} failed'));
    } else {
      showNotice(context, tr(zh: '已保存 ${o.saved} 张到相册', en: 'Saved ${o.saved} to Photos'));
    }
  }

  /// Share: the branded summary card by default (sizes only, no file
  /// names), or deliberately the processed photos themselves.
  Future<void> _shareMenu(BuildContext btnContext) async {
    // The summary card is about bytes saved; for a crop, a conversion or a
    // watermark the photos themselves are what gets shared.
    if (!isSizeTool(widget.meta.kind)) {
      await _share(btnContext);
      return;
    }
    final c = DsColors.of(context);
    final ok = widget.results.where((r) => r.ok).toList();
    final choice = await dsSheet<int>(
      context,
      title: tr(zh: '分享', en: 'Share'),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        DsRow(
          title: tr(zh: '摘要卡片', en: 'Summary card'),
          subtitle: tr(zh: '1080 × 1350 · 只有大小,不含文件名', en: '1080 × 1350 · sizes only, no file names'),
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () => Navigator.pop(ctx, 1),
        ),
        DsRow(
          title: tr(zh: '处理好的 ${ok.length} 张照片', en: 'The ${ok.length} processed ${ok.length == 1 ? 'photo' : 'photos'}'),
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: () => Navigator.pop(ctx, 2),
        ),
      ]),
    );
    if (!mounted || !btnContext.mounted) return;
    if (choice == 2) {
      await _share(btnContext);
    } else if (choice == 1) {
      await _shareCard(btnContext);
    }
  }

  final GlobalKey _cardKey = GlobalKey();

  Future<void> _shareCard(BuildContext btnContext) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final origin = shareOriginOf(btnContext);
    final entry = OverlayEntry(
      builder: (_) => Positioned(
        left: -2000,
        top: 0,
        child: RepaintBoundary(key: _cardKey, child: _SummaryCard(results: widget.results)),
      ),
    );
    Overlay.of(context).insert(entry);
    try {
      final ui.Image image;
      try {
        await WidgetsBinding.instance.endOfFrame;
        final boundary = _cardKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
        image = await boundary.toImage(pixelRatio: 3);
      } finally {
        entry.remove();
      }
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/picworks-summary.png');
      await f.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')], sharePositionOrigin: origin));
    } catch (_) {
      if (mounted) showNotice(context, tr(zh: '分享失败,请重试。', en: 'Could not share. Please try again.'));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _share(BuildContext btnContext) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final err = await shareResults(widget.results, origin: shareOriginOf(btnContext));
      if (err != null && mounted) showNotice(context, err);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final ok = widget.results.where((r) => r.ok).toList();
    final failed = widget.results.where((r) => !r.ok).toList();
    final before = ok.fold<int>(0, (a, r) => a + r.source.bytes);
    final after = ok.fold<int>(0, (a, r) => a + (r.outputBytes ?? r.source.bytes));
    final saved = before - after;
    final pct = before == 0 ? 0 : (saved / before * 100).round();
    final kind = widget.meta.kind;
    final sizeTool = isSizeTool(kind);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(widget.meta.title),
        actions: [
          Builder(
            builder: (btnCtx) => IconButton(
              tooltip: tr(zh: '分享', en: 'Share'),
              icon: const Icon(Icons.ios_share),
              onPressed: _okCount == 0 || _sharing ? null : () => _shareMenu(btnCtx),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Text(
                      ok.isEmpty
                          ? tr(zh: '没有完成的图片。', en: 'Nothing finished.')
                          : sizeTool && saved > 0
                              ? tr(zh: '省下 ${formatBytes(saved)}。', en: '${formatBytes(saved)} saved.')
                              : doneHeadline(kind, ok.length),
                      style: display(30, FontWeight.w700, height: 34, color: c.ink, tabular: true),
                    ),
                  ),
                  if (sizeTool && saved > 0)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      color: c.soft,
                      child: Text('−$pct%', style: sys(11, FontWeight.w600, color: c.accent, tabular: true)),
                    ),
                ]),
                const SizedBox(height: 8),
                Text(
                  '${widget.meta.title} · ${_detail(kind, ok)}${widget.cancelled ? tr(zh: ' · 已取消', en: ' · cancelled') : ''}',
                  style: sys(13, FontWeight.w400, color: c.muted, tabular: true),
                ),
                if (ok.isNotEmpty && sizeTool) ...[
                  const SizedBox(height: 14),
                  ByteBars(pairs: [for (final r in ok.take(5)) (r.source.bytes, r.outputBytes ?? r.source.bytes)]),
                ],
                const SizedBox(height: 10),
                for (final r in widget.results) _ResultRow(result: r, meta: widget.meta),
                if (failed.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  if (failed.any((r) => r.error == freeLimitReason()))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: DsLink(label: tr(zh: '解锁 Pro,整批处理', en: 'Unlock Pro for whole batches'), onPressed: () => showProSheet(context)),
                    ),
                  DsNote(
                    text: failed.length == 1
                        ? tr(zh: '${failed.first.source.name} 没有处理:${failed.first.error}', en: '${failed.first.source.name} was not processed: ${failed.first.error}')
                        : tr(zh: '${failed.length} 张没有处理,原因见上面每一行。', en: '${failed.length} files were not processed; each row says why.'),
                  ),
                ],
                const SizedBox(height: 14),
                Text(
                  tr(
                    zh: '结果先放在临时目录,保存或分享后才会离开应用。原图不会被改动。',
                    en: 'Results sit in temporary storage until saved or shared. Originals remain unchanged.',
                  ),
                  style: sys(12, FontWeight.w400, height: 18, color: c.muted),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Row(children: [
                Expanded(
                  child: DsButton(
                    // Once saved the button stays put as confirmation; leaving
                    // it live wrote a second copy of every picture to Photos.
                    label: _saving
                        ? tr(zh: '保存中…', en: 'Saving…')
                        : _saved
                            ? tr(zh: '已保存', en: 'Saved')
                            : tr(zh: '保存到相册 ($_okCount)', en: 'Save to Photos ($_okCount)'),
                    icon: _saved ? Icons.check : null,
                    onPressed: _okCount == 0 || _saving || _saved ? null : _save,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Builder(
                    builder: (btnCtx) => DsButton(
                      label: tr(zh: '分享 $_okCount', en: 'Share $_okCount'),
                      icon: Icons.ios_share,
                      secondary: true,
                      onPressed: _okCount == 0 || _sharing ? null : () => _shareMenu(btnCtx),
                    ),
                  ),
                ),
              ]),
            ),
          ),
          SafeArea(
            top: false,
            child: DsLink(
              label: tr(zh: '更改选择', en: 'Change selection'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.result, required this.meta});
  final JobResult result;
  final ToolMeta meta;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final r = result;
    final s = r.source;
    final ok = r.ok;
    final outFmt = r.outputFormat ?? s.shownFormat;
    final small = sys(11, FontWeight.w400, height: 16, color: c.muted, tabular: true);
    return InkWell(
      onTap: ok ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompareScreen(result: r))) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [
          ImageThumb(path: ok ? r.outputPath! : s.path, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: sys(14, FontWeight.w600, color: c.ink)),
              const SizedBox(height: 6),
              Text('${formatBytes(s.bytes)} · ${s.width} × ${s.height}', style: small),
              if (ok)
                Text(
                  '${formatBytes(r.outputBytes ?? 0)} · ${r.outputWidth ?? s.width} × ${r.outputHeight ?? s.height} · ${outFmt.label}${r.note != null ? ' · ${r.note}' : ''}',
                  maxLines: 2,
                  style: small.copyWith(color: c.ink),
                )
              else
                Text(r.error ?? '', maxLines: 2, style: small.copyWith(color: c.danger)),
            ]),
          ),
          if (ok) Icon(Icons.chevron_right, color: c.ink),
        ]),
      ),
    );
  }
}

/// Before/after for one image: swipe split or side by side, pinch to
/// inspect, with the size / pixels / format rows underneath.
class CompareScreen extends StatefulWidget {
  const CompareScreen({super.key, required this.result});
  final JobResult result;

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  double _split = 0.5;
  bool _sideBySide = false;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final r = widget.result;
    final cw = _compareCacheWidth(context);
    Widget img(String path) => InteractiveViewer(
          maxScale: 6,
          child: Image.file(File(path), fit: BoxFit.cover, cacheWidth: cw),
        );
    Widget row(String k, String v) => Container(
          constraints: const BoxConstraints(minHeight: 46),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            Expanded(child: Text(k, style: sys(14, FontWeight.w600, color: c.ink))),
            Text(v, style: sys(13, FontWeight.w400, color: c.ink, tabular: true)),
          ]),
        );
    final aspect = r.source.width > 0 ? (r.source.width / r.source.height).clamp(0.6, 1.6) : 1.0;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(tr(zh: '对比 · ${r.source.stem}', en: 'Compare · ${r.source.stem}'), maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: Column(children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            children: [
              Row(children: [
                Expanded(child: Text(tr(zh: '原图 / 结果', en: 'Original / result'), style: display(19, FontWeight.w700, color: c.ink))),
                DsLink(
                  label: tr(zh: '切换布局', en: 'Toggle layout'),
                  onPressed: () => setState(() => _sideBySide = !_sideBySide),
                ),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(DsRadius.card),
                child: AspectRatio(
                  aspectRatio: aspect.toDouble(),
                  child: _sideBySide
                      ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(child: Stack(fit: StackFit.expand, children: [img(r.source.path), Positioned(left: 8, top: 8, child: _Tag(tr(zh: '原图', en: 'Before')))])),
                          Container(width: 2, color: c.bg),
                          Expanded(child: Stack(fit: StackFit.expand, children: [img(r.outputPath!), Positioned(right: 8, top: 8, child: _Tag(tr(zh: '处理后', en: 'After')))])),
                        ])
                      : LayoutBuilder(
                          builder: (context, box) => GestureDetector(
                            onHorizontalDragUpdate: (d) => setState(() => _split = (_split + d.delta.dx / box.maxWidth).clamp(0.02, 0.98)),
                            onTapDown: (d) => setState(() => _split = (d.localPosition.dx / box.maxWidth).clamp(0.02, 0.98)),
                            child: Stack(fit: StackFit.expand, children: [
                              Image.file(File(r.outputPath!), fit: BoxFit.cover, cacheWidth: cw),
                              ClipRect(clipper: _LeftClipper(_split), child: Image.file(File(r.source.path), fit: BoxFit.cover, cacheWidth: cw)),
                              Positioned(left: box.maxWidth * _split - 1, top: 0, bottom: 0, child: Container(width: 2, color: Colors.white)),
                              Positioned(
                                left: box.maxWidth * _split - 18,
                                top: box.maxHeight / 2 - 18,
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  color: Colors.white,
                                  child: Icon(Icons.tune, color: c.ink, size: 20),
                                ),
                              ),
                              Positioned(left: 8, top: 8, child: _Tag(tr(zh: '原图', en: 'Before'))),
                              Positioned(right: 8, top: 8, child: _Tag(tr(zh: '处理后', en: 'After'))),
                            ]),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 18),
              row(tr(zh: '大小', en: 'Size'), '${formatBytes(r.source.bytes)} → ${formatBytes(r.outputBytes ?? 0)}'),
              row(tr(zh: '像素', en: 'Pixels'), '${r.source.width}×${r.source.height} → ${r.outputWidth ?? '?'}×${r.outputHeight ?? '?'}'),
              row(tr(zh: '格式', en: 'Format'), '${r.source.shownFormat.label} → ${(r.outputFormat ?? r.source.shownFormat).label}'),
              const SizedBox(height: 16),
              Text(
                tr(zh: '拖动分界线或切换并排;双指缩放查看细节。分享的图片不会附上文件名。', en: 'Swipe the divider or toggle side-by-side. Pinch to inspect; filenames are not added to shared images.'),
                style: sys(12, FontWeight.w400, height: 18, color: c.muted),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 10),
            child: DsButton(label: tr(zh: '返回批处理结果', en: 'Back to batch results'), secondary: true, onPressed: () => Navigator.of(context).pop()),
          ),
        ),
      ]),
    );
  }
}

/// Decode the two compare images at screen width, not at full resolution
/// (a pair of 48 MP originals decoded raw is a jetsam kill).
int _compareCacheWidth(BuildContext context) =>
    (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round();

class _LeftClipper extends CustomClipper<Rect> {
  const _LeftClipper(this.frac);
  final double frac;
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * frac, size.height);
  @override
  bool shouldReclip(_LeftClipper old) => old.frac != frac;
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        color: DsColors.of(context).soft,
        child: Text(label, style: sys(10, FontWeight.w600, color: DsColors.of(context).accent)),
      );
}

/// 360×450 summary card → 1080×1350 at 3×: what was saved, no file names.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.results});
  final List<JobResult> results;

  @override
  Widget build(BuildContext context) {
    const c = DsColors.light;
    final ok = results.where((r) => r.ok).toList();
    final before = ok.fold<int>(0, (a, r) => a + r.source.bytes);
    final after = ok.fold<int>(0, (a, r) => a + (r.outputBytes ?? r.source.bytes));
    final saved = before - after;
    final pct = before == 0 ? 0 : (saved / before * 100).round();
    return Theme(
      data: Theme.of(context).copyWith(extensions: const [DsColors.light]),
      child: Material(
        color: c.bg,
        child: Container(
          width: 360,
          height: 450,
          padding: const EdgeInsets.fromLTRB(28, 30, 28, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('PicWorks', style: display(16, FontWeight.w600, color: c.muted)),
            const SizedBox(height: 18),
            Text(
              saved > 0 ? tr(zh: '省下 ${formatBytes(saved)}', en: '${formatBytes(saved)} saved') : tr(zh: '完成 ${ok.length} 张', en: '${ok.length} done'),
              style: display(34, FontWeight.w700, height: 38, color: c.ink, tabular: true),
            ),
            const SizedBox(height: 8),
            Text(
              tr(zh: '${ok.length} 张 · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct%' : ''}',
                  en: '${ok.length} ${ok.length == 1 ? 'photo' : 'photos'} · ${formatBytes(before)} → ${formatBytes(after)}${saved > 0 ? ' · −$pct%' : ''}'),
              style: sys(13, FontWeight.w400, color: c.muted, tabular: true),
            ),
            const Spacer(),
            ByteBars(pairs: [for (final r in ok.take(5)) (r.source.bytes, r.outputBytes ?? r.source.bytes)]),
            const Spacer(),
            Text(tr(zh: '在手机上离线处理 · 原图未改动', en: 'Processed offline on the phone · originals unchanged'),
                style: sys(10, FontWeight.w400, color: c.muted)),
          ]),
        ),
      ),
    );
  }
}
