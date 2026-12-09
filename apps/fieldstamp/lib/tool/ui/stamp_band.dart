import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../geo_format.dart';
import '../models.dart';

/// Everything printed on the stamp band. Labels and number formats follow the
/// app language (2026-12-09: ten languages); units stay m/ft and the
/// timestamp stays ISO-like with its UTC offset.
class StampData {
  const StampData({
    required this.project,
    required this.accuracy,
    required this.latitude,
    required this.longitude,
    required this.altitude,
    required this.heading,
    required this.time,
    required this.tag,
  });

  final String project;

  /// "±4 m", or "No GPS fix".
  final String accuracy;
  final String latitude;
  final String longitude;
  final String altitude;
  final double? heading;
  final String time;

  /// The free plan's small "SiteStamp" tag; null on Pro.
  final String? tag;

  factory StampData.from(StampReading r,
          {required String project, required CoordFormat fmt, required AltUnit unit, required bool pro}) =>
      StampData(
        project: project,
        accuracy: r.hasFix
            ? (formatAccuracy(r.accuracy) ?? tr(zh: 'GPS 已定位', en: 'GPS fix', zht: 'GPS 已定位', ja: 'GPS 測位済み', ko: 'GPS 위치 확인', de: 'GPS-Fix', fr: 'Position GPS', es: 'GPS fijado', pt: 'GPS fixado', it: 'GPS agganciato'))
            : tr(zh: '没有 GPS 定位', en: 'No GPS fix', zht: '沒有 GPS 定位', ja: 'GPS 未測位', ko: 'GPS 위치 없음', de: 'Kein GPS-Fix', fr: 'Pas de position GPS', es: 'Sin señal GPS', pt: 'Sem posição GPS', it: 'Nessuna posizione GPS'),
        latitude: formatCoord(r.latitude, isLat: true, fmt: fmt),
        longitude: formatCoord(r.longitude, isLat: false, fmt: fmt),
        altitude: formatAltitudeFine(r.altitude, unit),
        heading: r.heading,
        time: formatTimestamp(r.time),
        tag: pro ? null : 'SiteStamp',
      );

  String get bearing => formatHeading(heading);
}

/// Height of the band for a given width (the same proportion on screen and
/// in the photo's pixels).
double stampBandHeight(double width) => width * 0.335;

const _bandColor = Color(0xEB16201A);
const _white = Color(0xFFFFFFFF);
const _soft = Color(0xD9FFFFFF);
const _tick = Color(0x99FFFFFF);
const _mark = Color(0xFF8DCB7F);

/// Burns the band across the bottom of a [w]×[h] photo. A landscape photo
/// gets the band of a portrait-proportioned width (3:4 of the height),
/// centred on a full-width strip, so it never covers more of the frame than
/// on a portrait shot.
double paintStampBandOnPhoto(Canvas canvas, int w, int h, StampData d) {
  final dw = math.min(w.toDouble(), h * 0.75);
  final bh = stampBandHeight(dw);
  if (dw < w) {
    canvas.drawRect(Rect.fromLTWH(0, h - bh, w.toDouble(), bh), Paint()..color = _bandColor);
  }
  paintStampBand(canvas, Offset((w - dw) / 2, h - bh), dw, d);
  return bh;
}

/// Paints the band into a [width] × [stampBandHeight] box at [origin]. Shared
/// by the live viewfinder, the gallery and the pixel burner, so what the
/// user sees is exactly what gets written into the photo.
void paintStampBand(Canvas canvas, Offset origin, double width, StampData d) {
  final h = stampBandHeight(width);
  final u = width / 100; // one "unit" = 1 % of the width
  canvas.save();
  canvas.translate(origin.dx, origin.dy);
  canvas.drawRect(Rect.fromLTWH(0, 0, width, h), Paint()..color = _bandColor);

  final pad = 3.4 * u;
  TextPainter text(String s, double size, Color color, {FontWeight w = FontWeight.w500, double maxW = double.infinity}) =>
      TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: 'Archivo Narrow',
            fontFamilyFallback: const ['PingFang SC', 'Noto Sans CJK SC'],
            fontSize: size,
            fontWeight: w,
            fontVariations: [FontVariation('wght', w.value.toDouble())],
            fontFeatures: const [FontFeature.tabularFigures()],
            color: color,
            height: 1.1,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxW);

  // Line 1: project · accuracy.
  var y = 3.0 * u;
  final acc = text(d.accuracy, 3.3 * u, _white);
  final proj = text(d.project, 3.6 * u, _white, maxW: width - pad * 3 - acc.width);
  proj.paint(canvas, Offset(pad, y));
  acc.paint(canvas, Offset(width - pad - acc.width, y + (proj.height - acc.height) / 2));
  y += proj.height + 1.6 * u;

  // Compass ruler: a tick every 5°, taller every 15° and 45°, the bearing
  // under a centre mark.
  final rulerTop = y + 2.6 * u;
  final rulerH = 3.2 * u;
  final rulerW = width - pad * 2;
  final heading = d.heading;
  final tickPaint = Paint()
    ..color = _tick
    ..strokeWidth = math.max(1, 0.25 * u);
  canvas.drawLine(Offset(pad, rulerTop + rulerH), Offset(pad + rulerW, rulerTop + rulerH), tickPaint);
  const span = 120.0; // degrees across the ruler
  final centre = heading ?? 0;
  final start = (centre - span / 2);
  for (var deg = (start / 5).ceil() * 5.0; deg <= centre + span / 2; deg += 5) {
    final x = pad + (deg - start) / span * rulerW;
    final norm = ((deg % 360) + 360) % 360;
    final len = norm % 45 == 0 ? rulerH : (norm % 15 == 0 ? rulerH * .65 : rulerH * .38);
    canvas.drawLine(Offset(x, rulerTop + rulerH - len), Offset(x, rulerTop + rulerH), tickPaint);
  }
  final cx = pad + rulerW / 2;
  final label = text(heading == null ? '—' : d.bearing, 2.2 * u, _white, w: FontWeight.w600);
  label.paint(canvas, Offset(cx - label.width / 2, rulerTop - label.height - 0.2 * u));
  if (heading != null) {
    final tri = Path()
      ..moveTo(cx - 1.1 * u, rulerTop - 0.1 * u)
      ..lineTo(cx + 1.1 * u, rulerTop - 0.1 * u)
      ..lineTo(cx, rulerTop + 1.6 * u)
      ..close();
    canvas.drawPath(tri, Paint()..color = _mark);
  }
  y = rulerTop + rulerH + 2.4 * u;

  // Line 3: the coordinates, large.
  final lat = text('${tr(zh: '纬度', en: 'Latitude', zht: '緯度', ja: '緯度', ko: '위도', de: 'Breite', fr: 'Latitude', es: 'Latitud', pt: 'Latitude', it: 'Latitudine')} ${d.latitude}', 4.4 * u, _white, w: FontWeight.w500, maxW: rulerW * .49);
  final lon = text('${tr(zh: '经度', en: 'Longitude', zht: '經度', ja: '経度', ko: '경도', de: 'Länge', fr: 'Longitude', es: 'Longitud', pt: 'Longitude', it: 'Longitudine')} ${d.longitude}', 4.4 * u, _white, w: FontWeight.w500, maxW: rulerW * .49);
  lat.paint(canvas, Offset(pad, y));
  lon.paint(canvas, Offset(width - pad - lon.width, y));
  y += lat.height + 1.0 * u;

  // Line 4: altitude · bearing.
  final alt = text('${tr(zh: '海拔', en: 'Altitude', zht: '高度', ja: '高度', ko: '고도', de: 'Höhe', fr: 'Altitude', es: 'Altitud', pt: 'Altitude', it: 'Altitudine')} ${d.altitude} · ${tr(zh: '方位', en: 'Bearing', zht: '方位', ja: '方位', ko: '방위', de: 'Richtung', fr: 'Cap', es: 'Rumbo', pt: 'Direção', it: 'Direzione')} ${d.bearing}', 3.0 * u, _soft, w: FontWeight.w600);
  alt.paint(canvas, Offset(pad, y));
  y += alt.height + 1.0 * u;

  // Line 5: timestamp, and the free tag at the right.
  final time = text(d.time, 3.0 * u, _soft, w: FontWeight.w600);
  time.paint(canvas, Offset(pad, y));
  if (d.tag != null) {
    final tag = text(d.tag!, 3.0 * u, _white, w: FontWeight.w600);
    tag.paint(canvas, Offset(width - pad - tag.width, y));
  }
  canvas.restore();
}

/// The band as a widget, at whatever width it is given.
class StampBand extends StatelessWidget {
  const StampBand({super.key, required this.data});
  final StampData data;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      return Semantics(
        label: 'Stamp: ${data.project}, latitude ${data.latitude}, longitude ${data.longitude}, '
            'altitude ${data.altitude}, bearing ${data.bearing}, ${data.time}, accuracy ${data.accuracy}',
        child: SizedBox(
          width: w,
          height: stampBandHeight(w),
          child: CustomPaint(painter: _BandPainter(data)),
        ),
      );
    });
  }
}

class _BandPainter extends CustomPainter {
  _BandPainter(this.d);
  final StampData d;

  @override
  void paint(Canvas canvas, Size size) => paintStampBand(canvas, Offset.zero, size.width, d);

  @override
  bool shouldRepaint(_BandPainter old) =>
      old.d.latitude != d.latitude ||
      old.d.longitude != d.longitude ||
      old.d.heading != d.heading ||
      old.d.time != d.time ||
      old.d.accuracy != d.accuracy ||
      old.d.project != d.project ||
      old.d.altitude != d.altitude ||
      old.d.tag != d.tag;
}
