// Core ML vs ncnn: the same Real-ESRGAN weights must give the same picture.
// Runs on the iOS simulator (store-shots.yml with target=engine_parity_test.dart),
// where Core ML falls back to its CPU path — slower than a phone, but the maths
// is the same, so a conversion or tiling mistake shows up as a low PSNR.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photolift/tool/models.dart';
import 'package:photolift/tool/native_upscaler.dart';
import 'package:photolift/tool/upscaler.dart';

import 'demo_photo.dart';

double psnr(img.Image a, img.Image b) {
  expect(a.width, b.width);
  expect(a.height, b.height);
  var se = 0.0;
  var n = 0;
  for (var y = 0; y < a.height; y++) {
    for (var x = 0; x < a.width; x++) {
      final p = a.getPixel(x, y), q = b.getPixel(x, y);
      final dr = p.r - q.r, dg = p.g - q.g, db = p.b - q.b;
      se += dr * dr + dg * dg + db * db;
      n += 3;
    }
  }
  final mse = se / n;
  return mse == 0 ? 99 : 10 * math.log(255 * 255 / mse) / math.ln10;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Core ML matches ncnn', timeout: const Timeout(Duration(minutes: 20)), (t) async {
    final dir = await getTemporaryDirectory();
    final src = File('${dir.path}/parity_src.jpg');
    // A crop keeps the simulator run short while still spanning several tiles.
    final full = img.decodeJpg(base64Decode(demoPhotoBase64))!;
    final crop = img.copyCrop(full, x: 0, y: 0, width: math.min(560, full.width), height: math.min(420, full.height));
    await src.writeAsBytes(img.encodeJpg(crop, quality: 95), flush: true);

    final up = await NativeUpscaler.probe();
    expect(up, isNotNull, reason: 'native engine missing');

    Future<(UpscaleResult, img.Image)> run(String engine, DenoiseLevel d, int scale) async {
      final out = '${dir.path}/parity_${engine}_${d.name}_$scale.jpg';
      final sw = Stopwatch()..start();
      final r = await t.runAsync(() => up!.run(UpscaleRequest(
            jobId: 'parity-$engine-${d.name}-$scale',
            inputPath: src.path,
            outputPath: out,
            scale: scale,
            denoise: d,
            useGpu: false,
            tag: false,
            forceEngine: engine,
          )));
      debugPrint('PARITY $engine ${d.name} x$scale engine=${r!.engine.wire} ${sw.elapsedMilliseconds} ms '
          '${r.outWidth}x${r.outHeight}');
      return (r, img.decodeJpg(await File(out).readAsBytes())!);
    }

    for (final (d, scale) in [(DenoiseLevel.light, 4), (DenoiseLevel.off, 2), (DenoiseLevel.strong, 4)]) {
      final (rc, ic) = await run('coreml', d, scale);
      final (rn, iN) = await run('ncnn', d, scale);
      expect(rc.engine, EngineKind.coreml);
      expect(rn.engine, EngineKind.ncnnCpu);
      final p = psnr(ic, iN);
      debugPrint('PARITY ${d.name} x$scale PSNR ${p.toStringAsFixed(2)} dB');
      // fp16 Core ML vs fp32-accumulating ncnn plus two JPEG encodes: well
      // above 35 dB when the conversion and tiling are right; a wrong channel
      // order, scale or seam lands far below.
      expect(p, greaterThan(35), reason: '${d.name} x$scale');
    }
  });
}
