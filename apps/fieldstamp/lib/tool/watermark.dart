import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;

import 'models.dart';
import 'ui/stamp_band.dart';

/// Burn the stamp band ([paintStampBand], the same drawing as the live
/// viewfinder) across the bottom of the JPEG in [jpegBytes] and return the
/// re-encoded JPEG. The stamp is composited into the actual pixels at capture
/// time (not overlaid later), so the photo itself carries the evidence.
///
/// With a [reading], the capture time (with its UTC offset) and, when there
/// is a fix, the GPS position, altitude and bearing are also written as EXIF,
/// so Photos, maps and GIS tools place the picture without reading pixels.
/// The re-encode drops the camera's own EXIF; the pixels are already upright,
/// so no Orientation tag is written.
Future<Uint8List> burnWatermark(Uint8List jpegBytes, StampData data, {StampReading? reading}) async {
  final ui.Image src = await decodeImageFromList(jpegBytes);
  final int w = src.width;
  final int h = src.height;

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImage(src, Offset.zero, Paint());
  paintStampBandOnPhoto(canvas, w, h, data);

  final picture = recorder.endRecording();
  final ui.Image composited = await picture.toImage(w, h);
  final byteData =
      await composited.toByteData(format: ui.ImageByteFormat.rawRgba);
  src.dispose();
  composited.dispose();
  picture.dispose();

  if (byteData == null) return jpegBytes;
  final rgba = byteData.buffer.asUint8List();
  return compute(_encodeJpg, _EncodeReq(rgba, w, h, reading == null ? null : ExifStamp.of(reading)));
}

/// The EXIF fields written for one capture, as plain values so they can
/// cross into the encoding isolate.
class ExifStamp {
  const ExifStamp({
    required this.wallClock,
    required this.offset,
    required this.utc,
    this.latitude,
    this.longitude,
    this.altitude,
    this.heading,
  });

  factory ExifStamp.of(StampReading r) {
    String two(int n) => n.toString().padLeft(2, '0');
    final t = r.time;
    final off = t.timeZoneOffset;
    final sign = off.isNegative ? '-' : '+';
    return ExifStamp(
      wallClock: '${t.year}:${two(t.month)}:${two(t.day)} ${two(t.hour)}:${two(t.minute)}:${two(t.second)}',
      offset: '$sign${two(off.inHours.abs())}:${two(off.inMinutes.abs() % 60)}',
      utc: t.toUtc(),
      latitude: r.hasFix ? r.latitude : null,
      longitude: r.hasFix ? r.longitude : null,
      altitude: r.hasFix ? r.altitude : null,
      heading: r.heading,
    );
  }

  /// "2026:12:08 10:32:18", the clock the photo was taken on.
  final String wallClock;

  /// "-08:00".
  final String offset;
  final DateTime utc;
  final double? latitude;
  final double? longitude;
  final double? altitude;

  /// Magnetic bearing of the lens, as burned into the band.
  final double? heading;
}

class _EncodeReq {
  const _EncodeReq(this.rgba, this.w, this.h, this.exif);
  final Uint8List rgba;
  final int w;
  final int h;
  final ExifStamp? exif;
}

/// A multi-value RATIONAL from (numerator, denominator) pairs.
img.IfdValueRational _rationals(List<(int, int)> parts) {
  final v = img.IfdValueRational(parts.first.$1, parts.first.$2);
  for (final p in parts.skip(1)) {
    v.value.addAll(img.IfdValueRational(p.$1, p.$2).value);
  }
  return v;
}

/// Degrees as EXIF's three rationals: whole degrees, whole minutes and
/// seconds to 1/1000.
img.IfdValueRational _dmsRationals(double value) {
  final milli = (value.abs() * 3600 * 1000).round();
  final deg = milli ~/ 3600000;
  final min = (milli % 3600000) ~/ 60000;
  final sec = milli % 60000;
  return _rationals([(deg, 1), (min, 1), (sec, 1000)]);
}

void _writeExif(img.Image image, ExifStamp e) {
  String two(int n) => n.toString().padLeft(2, '0');
  final ifd0 = image.exif.imageIfd;
  ifd0[0x0131] = img.IfdValueAscii('SiteStamp'); // Software
  ifd0[0x0132] = img.IfdValueAscii(e.wallClock); // DateTime
  final exif = image.exif.exifIfd;
  exif[0x9003] = img.IfdValueAscii(e.wallClock); // DateTimeOriginal
  exif[0x9004] = img.IfdValueAscii(e.wallClock); // DateTimeDigitized
  exif[0x9010] = img.IfdValueAscii(e.offset); // OffsetTime
  exif[0x9011] = img.IfdValueAscii(e.offset); // OffsetTimeOriginal
  exif[0x9012] = img.IfdValueAscii(e.offset); // OffsetTimeDigitized
  final lat = e.latitude, lon = e.longitude;
  if (lat == null || lon == null) return;
  final gps = image.exif.gpsIfd;
  gps[0x0000] = img.IfdByteValue.list(Uint8List.fromList([2, 3, 0, 0])); // GPSVersionID
  gps[0x0001] = img.IfdValueAscii(lat >= 0 ? 'N' : 'S');
  gps[0x0002] = _dmsRationals(lat);
  gps[0x0003] = img.IfdValueAscii(lon >= 0 ? 'E' : 'W');
  gps[0x0004] = _dmsRationals(lon);
  final alt = e.altitude;
  if (alt != null) {
    gps[0x0005] = img.IfdByteValue(alt < 0 ? 1 : 0); // above / below sea level
    gps[0x0006] = img.IfdValueRational((alt.abs() * 100).round(), 100);
  }
  // Tags in ascending order, as TIFF readers expect.
  final u = e.utc;
  gps[0x0007] = _rationals([(u.hour, 1), (u.minute, 1), (u.second, 1)]);
  final hd = e.heading;
  if (hd != null) {
    gps[0x0010] = img.IfdValueAscii('M'); // magnetic north, like the band
    gps[0x0011] = img.IfdValueRational((((hd % 360) + 360) % 360 * 100).round() % 36000, 100);
  }
  gps[0x001D] = img.IfdValueAscii('${u.year}:${two(u.month)}:${two(u.day)}'); // GPSDateStamp
}

/// Runs in a background isolate via [compute] to keep the UI responsive while
/// a full-resolution photo is re-encoded.
Uint8List _encodeJpg(_EncodeReq req) {
  final image = img.Image.fromBytes(
    width: req.w,
    height: req.h,
    bytes: req.rgba.buffer,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  final e = req.exif;
  if (e != null) _writeExif(image, e);
  return img.encodeJpg(image, quality: 90);
}
