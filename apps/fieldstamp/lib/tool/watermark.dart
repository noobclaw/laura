import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;

import 'ui/stamp_band.dart';

/// Burn the stamp band ([paintStampBand], the same drawing as the live
/// viewfinder) across the bottom of the JPEG in [jpegBytes] and return the
/// re-encoded JPEG. The stamp is composited into the actual pixels at capture
/// time (not overlaid later), so the photo itself carries the evidence.
Future<Uint8List> burnWatermark(Uint8List jpegBytes, StampData data) async {
  final ui.Image src = await decodeImageFromList(jpegBytes);
  final int w = src.width;
  final int h = src.height;

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImage(src, Offset.zero, Paint());
  final bandH = stampBandHeight(w.toDouble());
  paintStampBand(canvas, Offset(0, h - bandH), w.toDouble(), data);

  final picture = recorder.endRecording();
  final ui.Image composited = await picture.toImage(w, h);
  final byteData =
      await composited.toByteData(format: ui.ImageByteFormat.rawRgba);
  src.dispose();
  composited.dispose();
  picture.dispose();

  if (byteData == null) return jpegBytes;
  final rgba = byteData.buffer.asUint8List();
  return compute(_encodeJpg, _EncodeReq(rgba, w, h));
}

class _EncodeReq {
  const _EncodeReq(this.rgba, this.w, this.h);
  final Uint8List rgba;
  final int w;
  final int h;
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
  return img.encodeJpg(image, quality: 90);
}
