import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../models.dart';
import 'calendar_block.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';

/// Share a day as a 1080 × 1350 image. The preview *is* the image: the card
/// is laid out at 360 × 450 and captured at 3×. The note stays out unless
/// the user switches it on.
class ShareScreen extends StatefulWidget {
  const ShareScreen({super.key, required this.event});
  final CountdownEvent event;

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  final _boundary = GlobalKey();
  bool _includeNote = false;
  bool _busy = false;

  Future<void> _shareImage() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final ro = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/daybird-${DateTime.now().millisecondsSinceEpoch}.png');
      await f.writeAsBytes(png!.buffer.asUint8List());
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles(
        [XFile(f.path, mimeType: 'image/png')],
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (_) {
      if (mounted) dsToast(context, tr(zh: '这次没能生成图片，请再试一次。', en: 'The image could not be made. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final hasNote = widget.event.note.isNotEmpty;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: '分享这一天', en: 'Share a day'),
        trailing: IconButton(
          tooltip: tr(zh: '分享图片', en: 'Share image'),
          onPressed: _shareImage,
          icon: Icon(Icons.ios_share, color: c.ink),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              children: [
                Row(children: [
                  Expanded(child: Text(tr(zh: '预览', en: 'Share preview'), style: display(28, FontWeight.w400, color: c.ink))),
                  Text('1080 × 1350', style: sys(15, FontWeight.w400, color: c.muted, tabular: true)),
                ]),
                const SizedBox(height: 20),
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: paperSheet(c).copyWith(color: ShareCard.ground),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(DsRadius.card),
                    child: FittedBox(
                      child: RepaintBoundary(
                        key: _boundary,
                        child: ShareCard(event: widget.event, includeNote: _includeNote && hasNote),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                MergeSemantics(
                  child: Row(children: [
                    Expanded(child: Text(tr(zh: '包含备注', en: 'Include note'), style: sys(18, FontWeight.w400, color: c.ink))),
                    CupertinoSwitch(
                      value: _includeNote && hasNote,
                      onChanged: hasNote ? (v) => setState(() => _includeNote = v) : null,
                      activeTrackColor: c.accent,
                      inactiveTrackColor: c.line,
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
                Text(
                  hasNote
                      ? tr(zh: '备注默认不出现在图片上，打开才会加上。', en: 'Notes are hidden unless you choose to include them.')
                      : tr(zh: '这个日子没有备注。', en: 'This day has no note.'),
                  style: sys(15, FontWeight.w400, height: 21, color: c.muted),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
            child: DsButton(
              label: tr(zh: '分享图片', en: 'Share image'),
              icon: Icons.ios_share,
              onPressed: _busy ? null : _shareImage,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 12),
            child: Text(
              tr(zh: '在分享面板里选「存储图像」即可存到相册。', en: 'To keep a copy, choose Save Image in the share sheet.'),
              textAlign: TextAlign.center,
              style: DsText.small(c),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The share card itself, always in the light paper palette so the image
/// looks the same whichever theme it was made in.
class ShareCard extends StatelessWidget {
  const ShareCard({super.key, required this.event, required this.includeNote});
  final CountdownEvent event;
  final bool includeNote;

  static const ground = Color(0xFFF6F0E5);

  @override
  Widget build(BuildContext context) {
    const c = DsColors.light;
    final today = dateOnly(DateTime.now());
    final s = statusOf(event, today);
    return Container(
      width: 360,
      height: 450,
      color: ground,
      padding: const EdgeInsets.fromLTRB(32, 30, 32, 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(Branding.appName, style: display(13, FontWeight.w400, color: c.ink)),
        const SizedBox(height: 16),
        const DashedRule(color: Color(0xFFDFD4C4)),
        const Spacer(flex: 3),
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Theme(
              data: ThemeData(extensions: const [DsColors.light]),
              child: BigCount(status: s, size: 104, color: c.ink),
            ),
          ),
        ),
        if (!s.isToday)
          Center(child: Text(countWord(s), style: display(14, FontWeight.w400, color: c.ink))),
        const SizedBox(height: 6),
        Center(
          child: Text(displayTitle(event),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: display(28, FontWeight.w400, height: 34, color: c.ink)),
        ),
        const SizedBox(height: 10),
        Center(child: Text(fullDate(s.target), style: sys(10, FontWeight.w400, color: c.muted))),
        if (includeNote) ...[
          const SizedBox(height: 14),
          Center(
            child: Text(event.note,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: sys(11, FontWeight.w400, height: 16, color: c.muted)),
          ),
        ],
        const Spacer(flex: 4),
        Text(tr(zh: '值得记住的每一天。', en: 'A day worth keeping.'), style: sys(8, FontWeight.w400, color: c.muted)),
      ]),
    );
  }
}
