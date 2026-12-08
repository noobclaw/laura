import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../location_store.dart';
import 'almanac.dart';
import 'dial.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';

/// Share the day's light as a 1080 × 1350 card. The preview is the image
/// (laid out at 360 × 450, captured at 3×). Exact coordinates stay out unless
/// switched on.
class ShareScreen extends StatefulWidget {
  const ShareScreen({super.key, required this.store, this.date});
  final LocationStore store;
  final DateTime? date;

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  final _boundary = GlobalKey();
  bool _coords = false;
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final ro = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/goldenscout-${DateTime.now().millisecondsSinceEpoch}.png');
      await f.writeAsBytes(png!.buffer.asUint8List());
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles([XFile(f.path, mimeType: 'image/png')],
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size);
    } catch (_) {
      if (mounted) dsToast(context, tr(zh: '这次没能生成图片，请再试一次。', en: 'The image could not be made. Please try again.'), long: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final a = Almanac.of(widget.store, date: widget.date);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: tr(zh: '分享这段光线', en: 'Share the light'),
        trailing: IconButton(tooltip: tr(zh: '分享图片', en: 'Share image'), onPressed: a == null ? null : _share, icon: Icon(Icons.ios_share, color: c.ink)),
      ),
      body: SafeArea(
        top: false,
        child: a == null
            ? const SizedBox()
            : Column(children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    children: [
                      Row(children: [
                        Expanded(child: Text(tr(zh: '预览', en: 'Share preview'), style: display(19, FontWeight.w600, color: c.ink))),
                        Text('1080 × 1350', style: sys(12, FontWeight.w400, color: c.muted, tabular: true)),
                      ]),
                      const SizedBox(height: 14),
                      Container(
                        decoration: BoxDecoration(border: Border.all(color: c.line), borderRadius: BorderRadius.circular(DsRadius.card)),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(DsRadius.card),
                          child: FittedBox(
                            child: RepaintBoundary(
                              key: _boundary,
                              child: Theme(
                                data: Theme.of(context).copyWith(extensions: const [DsColors.light]),
                                child: _Card(a: a, store: widget.store, coords: _coords),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      MergeSemantics(
                        child: Row(children: [
                          Expanded(child: Text(tr(zh: '包含精确坐标', en: 'Include exact coordinates'), style: sys(15, FontWeight.w400, color: c.ink))),
                          CupertinoSwitch(
                            value: _coords,
                            onChanged: (v) => setState(() => _coords = v),
                            activeTrackColor: c.accent,
                            inactiveTrackColor: c.line,
                          ),
                        ]),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _coords
                            ? tr(zh: '图片上会显示机位的经纬度。', en: 'The spot’s latitude and longitude are on the image.')
                            : tr(zh: '只显示地点名称，精确坐标不出现。', en: 'Place name is shown. Exact coordinates are hidden.'),
                        style: sys(12, FontWeight.w400, color: c.muted),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: DsButton(label: tr(zh: '分享图片', en: 'Share image'), icon: Icons.ios_share, onPressed: _busy ? null : _share),
                ),
              ]),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.a, required this.store, required this.coords});
  final Almanac a;
  final LocationStore store;
  final bool coords;

  @override
  Widget build(BuildContext context) {
    const c = DsColors.light;
    final day = a.day;
    return Container(
      width: 360,
      height: 450,
      color: c.bg,
      padding: const EdgeInsets.fromLTRB(28, 26, 28, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('GoldenScout', style: sys(10, FontWeight.w500, color: c.muted)),
        const SizedBox(height: 10),
        Text(placeName(store), maxLines: 2, style: display(21, FontWeight.w600, height: 26, color: c.ink)),
        if (coords)
          Text('${store.activeLat!.toStringAsFixed(5)}, ${store.activeLon!.toStringAsFixed(5)}',
              style: display(9, FontWeight.w400, color: c.muted, tabular: true)),
        const SizedBox(height: 4),
        Text('${dayMonth(day.date)} ${day.date.year} · ${zoneLabel(day)}', style: sys(8, FontWeight.w400, color: c.muted)),
        const Spacer(),
        Center(child: LightDial(day: day, atMinute: a.minute, sunAz: a.sun.azimuth, sunAlt: a.sun.altitude, size: 190)),
        const Spacer(),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(zh: '傍晚黄金时段', en: 'Golden hour'), style: sys(10, FontWeight.w400, color: c.ink)),
              Text(range(day, day.goldenStartPm, day.goldenEndPm), style: display(11, FontWeight.w600, color: c.ink, tabular: true)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(tr(zh: '日落', en: 'Sunset'), style: sys(10, FontWeight.w400, color: c.ink)),
            Text('${clock(day, day.sunset.time)}${day.sunset.azimuth == null ? '' : ' · ${day.sunset.azimuth!.round()}°'}',
                style: display(11, FontWeight.w600, color: c.ink, tabular: true)),
          ]),
        ]),
      ]),
    );
  }
}
