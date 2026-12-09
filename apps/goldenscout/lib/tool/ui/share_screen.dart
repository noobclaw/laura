import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../location_store.dart';
import '../models.dart';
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
      if (mounted) dsToast(context, tr(zh: '这次没能生成图片，请再试一次。', en: 'The image could not be made. Please try again.', zht: '這次沒能產生圖片，請再試一次。', ja: '画像を作成できませんでした。もう一度お試しください。', ko: '이미지를 만들지 못했습니다. 다시 시도하세요.', de: 'Das Bild konnte nicht erstellt werden. Bitte erneut versuchen.', fr: 'Impossible de créer l’image. Réessayez.', es: 'No se pudo crear la imagen. Inténtalo de nuevo.', pt: 'Não foi possível criar a imagem. Tente de novo.', it: 'Impossibile creare l’immagine. Riprova.'), long: true);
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
        title: tr(zh: '分享这段光线', en: 'Share the light', zht: '分享這段光線', ja: 'この光を共有', ko: '이 빛 공유하기', de: 'Licht teilen', fr: 'Partager la lumière', es: 'Compartir la luz', pt: 'Compartilhar a luz', it: 'Condividi la luce'),
        trailing: IconButton(tooltip: tr(zh: '分享图片', en: 'Share image', zht: '分享圖片', ja: '画像を共有', ko: '이미지 공유', de: 'Bild teilen', fr: 'Partager l’image', es: 'Compartir imagen', pt: 'Compartilhar imagem', it: 'Condividi immagine'), onPressed: a == null ? null : _share, icon: Icon(Icons.ios_share, color: c.ink)),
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
                        Expanded(child: Text(tr(zh: '预览', en: 'Share preview', zht: '預覽', ja: 'プレビュー', ko: '미리 보기', de: 'Vorschau', fr: 'Aperçu', es: 'Vista previa', pt: 'Prévia', it: 'Anteprima'), style: display(19, FontWeight.w600, color: c.ink))),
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
                          Expanded(child: Text(tr(zh: '包含精确坐标', en: 'Include exact coordinates', zht: '包含精確座標', ja: '正確な座標を入れる', ko: '정확한 좌표 포함', de: 'Genaue Koordinaten zeigen', fr: 'Inclure les coordonnées exactes', es: 'Incluir coordenadas exactas', pt: 'Incluir coordenadas exatas', it: 'Includi coordinate esatte'), style: sys(15, FontWeight.w400, color: c.ink))),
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
                            ? tr(zh: '图片上会显示机位的经纬度。', en: 'The spot’s latitude and longitude are on the image.', zht: '圖片上會顯示機位的經緯度。', ja: '画像にスポットの緯度・経度が入ります。', ko: '이미지에 촬영지의 위도와 경도가 표시됩니다.', de: 'Breite und Länge des Spots stehen auf dem Bild.', fr: 'La latitude et la longitude du spot figurent sur l’image.', es: 'La latitud y longitud del lugar aparecen en la imagen.', pt: 'A latitude e a longitude do local aparecem na imagem.', it: 'Latitudine e longitudine del punto compaiono sull’immagine.')
                            : tr(zh: '只显示地点名称，精确坐标不出现。', en: 'Place name is shown. Exact coordinates are hidden.', zht: '只顯示地點名稱，精確座標不出現。', ja: '場所の名前だけを表示し、正確な座標は隠します。', ko: '장소 이름만 표시되고 정확한 좌표는 숨겨집니다.', de: 'Nur der Ortsname wird gezeigt, keine genauen Koordinaten.', fr: 'Seul le nom du lieu apparaît, pas les coordonnées exactes.', es: 'Solo se muestra el nombre del lugar, no las coordenadas exactas.', pt: 'Só o nome do local aparece, sem as coordenadas exatas.', it: 'Compare solo il nome del luogo, senza coordinate esatte.'),
                        style: sys(12, FontWeight.w400, color: c.muted),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: DsButton(label: tr(zh: '分享图片', en: 'Share image', zht: '分享圖片', ja: '画像を共有', ko: '이미지 공유', de: 'Bild teilen', fr: 'Partager l’image', es: 'Compartir imagen', pt: 'Compartilhar imagem', it: 'Condividi immagine'), icon: Icons.ios_share, onPressed: _busy ? null : _share),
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
          Text(coordPair(store.activeLat!, store.activeLon!),
              style: display(9, FontWeight.w400, color: c.muted, tabular: true)),
        const SizedBox(height: 4),
        Text('${fullDate(day.date)} · ${zoneLabel(day)}', style: sys(8, FontWeight.w400, color: c.muted)),
        const Spacer(),
        Center(child: LightDial(day: day, atMinute: a.minute, sunAz: a.sun.azimuth, sunAlt: a.sun.altitude, size: 190)),
        const Spacer(),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(zh: '傍晚黄金时段', en: 'Golden hour', zht: '黃金時刻', ja: 'ゴールデンアワー', ko: '골든아워', de: 'Goldene Stunde', fr: 'Heure dorée', es: 'Hora dorada', pt: 'Hora dourada', it: 'Ora d’oro'), style: sys(10, FontWeight.w400, color: c.ink)),
              Text(range(day, day.goldenStartPm, day.goldenEndPm), style: display(11, FontWeight.w600, color: c.ink, tabular: true)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(tr(zh: '日落', en: 'Sunset', zht: '日落', ja: '日の入り', ko: '일몰', de: 'Sonnenuntergang', fr: 'Coucher du soleil', es: 'Puesta de sol', pt: 'Pôr do sol', it: 'Tramonto'), style: sys(10, FontWeight.w400, color: c.ink)),
            Text('${clock(day, day.sunset.time)}${day.sunset.azimuth == null ? '' : ' · ${day.sunset.azimuth!.round()}°'}',
                style: display(11, FontWeight.w600, color: c.ink, tabular: true)),
          ]),
        ]),
      ]),
    );
  }
}
