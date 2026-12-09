import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../export.dart';
import '../geo_format.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'gallery_screen.dart';

/// Share one stamped photo; a failure is shown, never swallowed.
Future<void> _shareOne(BuildContext context, FieldStampStore store, StampPhoto photo, Rect origin) async {
  try {
    await sharePhotos([photo], store, origin: origin);
  } catch (e) {
    if (context.mounted) dsToast(context, tr(zh: '分享失败：$e', en: 'Share failed: $e'), long: true);
  }
}

/// Pixel size of a photo file, once decoded.
class _PhotoSize extends StatefulWidget {
  const _PhotoSize({required this.file, required this.builder});
  final File file;
  final Widget Function(Size? size) builder;

  @override
  State<_PhotoSize> createState() => _PhotoSizeState();
}

class _PhotoSizeState extends State<_PhotoSize> {
  Size? _size;
  ImageStream? _stream;
  late final ImageStreamListener _listener = ImageStreamListener((info, _) {
    if (mounted) setState(() => _size = Size(info.image.width.toDouble(), info.image.height.toDouble()));
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream?.removeListener(_listener);
    _stream = FileImage(widget.file).resolve(createLocalImageConfiguration(context))..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_size);
}

/// Right after capture: the photo exactly as stored, stamp and all.
class StampedPhotoScreen extends StatelessWidget {
  const StampedPhotoScreen({super.key, required this.store, required this.photo});
  final FieldStampStore store;
  final StampPhoto photo;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final file = File(store.photoPath(photo.fileName));
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: '已盖章的照片', en: 'Stamped photo'),
        trailing: Builder(
          builder: (btn) => IconButton(
            tooltip: tr(zh: '分享', en: 'Share'),
            onPressed: () => _shareOne(context, store, photo, shareOriginOf(btn)),
            icon: Icon(Icons.ios_share, color: c.ink),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(tr(zh: '这就是写进照片像素的内容', en: 'What is saved to the photo’s pixels'), style: sys(13, FontWeight.w400, color: c.muted)),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(DsRadius.control),
              child: file.existsSync()
                  ? Image.file(file, fit: BoxFit.contain, excludeFromSemantics: true)
                  : AspectRatio(aspectRatio: 3 / 4, child: ColoredBox(color: c.line)),
            ),
            const SizedBox(height: 18),
            DsNote(
              text: tr(zh: '水印标签固定为英文，背景高对比，在亮的混凝土和暗的阴影上都看得清。', en: 'Fixed English labels, high-contrast backing. Legible against bright concrete and dark shadows.'),
            ),
            const SizedBox(height: 18),
            _PhotoSize(
              file: file,
              builder: (size) => Text(
                '${photoLabel(store, photo)}${size == null ? '' : ' · ${size.width.toInt()} × ${size.height.toInt()}'}',
                style: narrow(14, FontWeight.w400, color: c.muted),
              ),
            ),
            const SizedBox(height: 2),
            Text(tr(zh: '原始水印拍摄后不能再修改。', en: 'The original stamp cannot be edited afterwards.'), style: sys(13, FontWeight.w400, color: c.muted)),
          ],
        ),
      ),
    );
  }
}

/// One photo: the stamped image, every recorded value, the inspection note,
/// Share and Delete.
class PhotoScreen extends StatefulWidget {
  const PhotoScreen({super.key, required this.store, required this.photo});
  final FieldStampStore store;
  final StampPhoto photo;

  @override
  State<PhotoScreen> createState() => _PhotoScreenState();
}

class _PhotoScreenState extends State<PhotoScreen> {
  late final TextEditingController _note = TextEditingController(text: widget.photo.note);
  Timer? _debounce;

  FieldStampStore get store => widget.store;
  StampPhoto get p => widget.photo;

  @override
  void initState() {
    super.initState();
    // The note saves itself shortly after typing stops.
    _note.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 800), _commit);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    // Not now: dispose runs while the tree is locked and the store notifies
    // listeners. Save right after this frame instead.
    final v = _note.text.trim();
    if (v != p.note) Future.microtask(() => store.updateNote(p, v));
    _note.dispose();
    super.dispose();
  }

  void _commit() {
    final v = _note.text.trim();
    if (v != p.note) store.updateNote(p, v);
  }

  Future<void> _delete() async {
    final label = photoLabel(store, p);
    final ok = await confirmDelete(
      context,
      title: tr(zh: '删除$label？', en: 'Delete $label?'),
      body: tr(zh: '这张照片和它的记录会从这台手机上永久删除，无法恢复。', en: 'The photo and its record are removed from this device for good. This cannot be undone.'),
    );
    if (!ok || !mounted) return;
    _debounce?.cancel();
    Navigator.of(context).pop();
    await store.deletePhoto(p);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final file = File(store.photoPath(p.fileName));
    String two(int n) => n.toString().padLeft(2, '0');
    final t = p.capturedAt.toUtc().add(Duration(minutes: p.utcOffsetMinutes));
    final rows = <(String, String)>[
      (tr(zh: '纬度', en: 'Latitude'), formatCoord(p.latitude, isLat: true, fmt: store.coordFormat)),
      (tr(zh: '经度', en: 'Longitude'), formatCoord(p.longitude, isLat: false, fmt: store.coordFormat)),
      (tr(zh: '海拔', en: 'Altitude'), formatAltitudeFine(p.altitude, store.altUnit)),
      (tr(zh: '方位', en: 'Bearing'), formatHeading(p.heading)),
      (tr(zh: 'GPS 精度', en: 'GPS accuracy'), formatAccuracy(p.accuracy) ?? '—'),
      (tr(zh: '拍摄时间', en: 'Captured'), p.stampTime),
      (tr(zh: '项目', en: 'Project'), store.projectName(p.projectId)),
      (tr(zh: '文件', en: 'File'), p.fileName),
    ];
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: photoLabel(store, p)),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(DsRadius.control),
                  child: file.existsSync()
                      ? Image.file(file, fit: BoxFit.contain, excludeFromSemantics: true)
                      : AspectRatio(aspectRatio: 3 / 4, child: ColoredBox(color: c.line)),
                ),
                const SizedBox(height: 14),
                for (final (k, v) in rows)
                  Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                    child: Row(children: [
                      Text(k, style: sys(14, FontWeight.w400, color: c.muted)),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(v,
                            textAlign: TextAlign.right,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: narrow(16, FontWeight.w500, color: c.ink)),
                      ),
                    ]),
                  ),
                const SizedBox(height: 18),
                DsField(
                  label: tr(zh: '巡检备注', en: 'Inspection note'),
                  controller: _note,
                  maxLines: 5,
                  minLines: 1,
                ),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: Text(
                      tr(zh: '备注随项目记录保存，会出现在 PDF 和 CSV 里。拍摄于 ${t.month}月${t.day}日 ${two(t.hour)}:${two(t.minute)}。',
                          en: 'Saved with the project record and included in PDF and CSV.'),
                      style: sys(12, FontWeight.w400, color: c.muted),
                    ),
                  ),
                  DsLink(label: tr(zh: '删除', en: 'Delete'), icon: Icons.delete_outline, color: c.danger, onPressed: _delete),
                ]),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Builder(
              builder: (btn) => DsButton(
                label: tr(zh: '分享照片', en: 'Share photo'),
                icon: Icons.ios_share,
                onPressed: () => _shareOne(context, store, p, shareOriginOf(btn)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
