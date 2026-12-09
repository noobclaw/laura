// PixelLift 1.2 end to end on the simulator. Needs the packs served on
// 127.0.0.1:8765 (ci_serve.sh; run with -f serve=yes and
// --dart-define=PACK_BASE=http://127.0.0.1:8765/pixellift/packs/v1/).
//
// Every check opens what the app produced: downloaded pack files against the
// manifest, output pixels, formats and EXIF. The pack download is driven
// through the real UI (ask first, cancel mid-way, then download).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photolift/core/l10n.dart';
import 'package:photolift/main.dart' as app;
import 'package:photolift/tool/batch_screen.dart';
import 'package:photolift/tool/lift_screen.dart';
import 'package:photolift/tool/media.dart';
import 'package:photolift/tool/native_upscaler.dart';
import 'package:photolift/tool/models.dart';
import 'package:photolift/tool/packs.dart';
import 'package:photolift/tool/result_screen.dart';
import 'package:photolift/tool/ui/settings_screen.dart';
import 'package:photolift/tool/upscaler.dart';

import 'demo_photo.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');
const serverRoot = 'http://127.0.0.1:8765/';

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<Uint8List> fetch(String url) async {
  final c = HttpClient();
  try {
    final r = await (await c.getUrl(Uri.parse(url))).close();
    final b = BytesBuilder();
    await for (final chunk in r) {
      b.add(chunk);
    }
    return b.takeBytes();
  } finally {
    c.close();
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PixelLift 1.2 features', timeout: const Timeout(Duration(minutes: 40)), (t) async {
    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    final runner = app.tool.runner;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }
    final failures = <String>[];
    void check(bool ok, String what) {
      debugPrint('${ok ? 'PASS' : 'FAIL'} $what');
      if (!ok) failures.add(what);
    }

    final packs = PackManager.instance;
    await packs.init();
    check(packs.supported, 'packs supported on iOS');
    check(packs.spec(PackFeature.faces) != null && packs.spec(PackFeature.color) != null, 'bundled manifest lists both packs');
    for (final f in PackFeature.values) {
      if (packs.installed(f)) await packs.remove(f);
    }

    final dir = await getTemporaryDirectory();
    final faceBytes = await fetch('${serverRoot}test/face.png');
    final faceImg = img.decodeImage(faceBytes)!;
    final facePath = '${dir.path}/face.png';
    await File(facePath).writeAsBytes(faceBytes, flush: true);
    final face = PickedPhoto(path: facePath, width: faceImg.width, height: faceImg.height);
    debugPrint('face test image ${faceImg.width}x${faceImg.height}');

    final nav = t.state<NavigatorState>(find.byType(Navigator).first);

    // ---- 1. Ask-first download through the UI: Not now, then cancel, then download.
    store.unlockPro();
    nav.push(MaterialPageRoute(builder: (_) => LiftScreen(photo: face, store: store, runner: runner)));
    await settle(t, 3000);
    await binding.takeScreenshot('e2e-01-setup-before-packs');
    Finder switchFor(String title) => find.descendant(
        of: find.ancestor(of: find.text(title), matching: find.byType(Row)).first, matching: find.byType(Switch));
    Future<void> reveal(Finder f) async {
      await t.scrollUntilVisible(f, 150, scrollable: find.byType(Scrollable).first);
      await Scrollable.ensureVisible(t.element(f), alignment: 0.4);
      await settle(t, 600);
    }

    final facesTitle = tr(zh: '修复人脸', en: 'Restore faces', zht: '修復人臉');
    final colorTitle = tr(zh: '黑白照片上色', en: 'Colorize black & white', zht: '黑白照片上色');
    final facesSwitch = switchFor(facesTitle);
    await reveal(find.text(facesTitle));
    await t.tap(facesSwitch);
    await settle(t, 1500);
    final size = formatMB(packs.spec(PackFeature.faces)!.bytes);
    check(find.textContaining(size).evaluate().isNotEmpty, 'download prompt shows the size ($size) before anything downloads');
    await binding.takeScreenshot('e2e-02-download-prompt');
    check(packs.state(PackFeature.faces).phase == PackPhase.absent, 'nothing downloads before the user taps Download');
    await t.tap(find.textContaining(tr(zh: '以后再说', en: 'Not now', zht: '以後再說')));
    await settle(t, 1200);
    check(!packs.installed(PackFeature.faces) && packs.active == null, 'Not now: no download started');

    await reveal(find.text(facesTitle));
    await t.tap(facesSwitch);
    await settle(t, 1200);
    await t.tap(find.textContaining(tr(zh: '下载 ·', en: 'Download ·', zht: '下載 ·')));
    for (var i = 0; i < 300 && packs.state(PackFeature.faces).received < 8 << 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await binding.takeScreenshot('e2e-03-downloading');
    check(packs.state(PackFeature.faces).received > 0, 'download progress reported (${packs.state(PackFeature.faces).received} bytes)');
    await t.tap(find.textContaining(tr(zh: '取消下载', en: 'Cancel download', zht: '取消下載')));
    await settle(t, 2500);
    final support = await getApplicationSupportDirectory();
    final staging = Directory('${support.path}/packs/.staging');
    final stagingLeft = await staging.exists() && (await staging.list().toList()).isNotEmpty;
    check(!packs.installed(PackFeature.faces) && packs.active == null && !stagingLeft,
        'Cancel stops the download and removes the partial files');

    await reveal(find.text(facesTitle));
    await reveal(find.text(facesTitle));
    await t.tap(facesSwitch);
    await settle(t, 1200);
    await t.tap(find.textContaining(tr(zh: '下载 ·', en: 'Download ·', zht: '下載 ·')));
    for (var i = 0; i < 3000 && !packs.installed(PackFeature.faces); i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await settle(t, 1500);
    check(packs.installed(PackFeature.faces), 'faces pack downloaded, verified and installed');
    // Colour pack through the same sheet.
    final colorSwitch = switchFor(colorTitle);
    await reveal(find.text(colorTitle));
    await t.tap(colorSwitch);
    await settle(t, 1200);
    await t.tap(find.textContaining(tr(zh: '下载 ·', en: 'Download ·', zht: '下載 ·')));
    for (var i = 0; i < 3000 && !packs.installed(PackFeature.color); i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await settle(t, 1500);
    check(packs.installed(PackFeature.color), 'colour pack downloaded, verified and installed');
    // Installed files match the manifest byte for byte (sizes; hashes were checked by the app).
    for (final f in PackFeature.values) {
      var ok = true;
      for (final file in packs.spec(f)!.files) {
        final fl = File('${support.path}/packs/${f.id}.mlpackage/${file.path}');
        ok &= await fl.exists() && await fl.length() == file.bytes;
      }
      check(ok, '${f.id}: installed files match the manifest');
    }
    await binding.takeScreenshot('e2e-04-setup-faces');
    nav.popUntil((r) => r.isFirst);
    await settle(t, 1000);

    // ---- 2. Face restoration: faces found, restored, natural vs strong differ.
    Future<UpscaleResult?> direct(UpscaleRequest r) async {
      try {
        final eng = await runner.engine();
        return await eng.run(r);
      } catch (e) {
        debugPrint('run failed: $e');
        return null;
      }
    }

    Future<String> out(String name) async => '${dir.path}/$name';
    final boxes = await NativeUpscaler.detectFaces(facePath);
    check(boxes.isNotEmpty, 'faces detected in the test portrait (${boxes.length})');
    final plain = await direct(UpscaleRequest(jobId: 'plain', inputPath: facePath, outputPath: await out('plain.jpg'),
        scale: 2, denoise: DenoiseLevel.light, useGpu: false, tag: false));
    final natural = await direct(UpscaleRequest(jobId: 'nat', inputPath: facePath, outputPath: await out('natural.jpg'),
        scale: 2, denoise: DenoiseLevel.light, useGpu: false, tag: false,
        options: const LiftOptions(faces: true)));
    final strong = await direct(UpscaleRequest(jobId: 'str', inputPath: facePath, outputPath: await out('strong.jpg'),
        scale: 2, denoise: DenoiseLevel.light, useGpu: false, tag: false,
        options: const LiftOptions(faces: true, faceStrength: 1.0)));
    check((natural?.faces ?? 0) >= 1, 'faces restored: ${natural?.faces}');
    double meanDiff(String a, String b) {
      final x = img.decodeImage(File(a).readAsBytesSync())!, y = img.decodeImage(File(b).readAsBytesSync())!;
      if (x.width != y.width || x.height != y.height) return -1;
      var d = 0.0, n = 0;
      for (var yy = 0; yy < x.height; yy += 4) {
        for (var xx = 0; xx < x.width; xx += 4) {
          final p = x.getPixel(xx, yy), q = y.getPixel(xx, yy);
          d += (p.r - q.r).abs() + (p.g - q.g).abs() + (p.b - q.b).abs();
          n++;
        }
      }
      return d / n;
    }

    if (plain != null && natural != null && strong != null) {
      final dn = meanDiff(plain.outputPath, natural.outputPath), ds = meanDiff(plain.outputPath, strong.outputPath);
      check(dn > 0.3, 'natural strength changes the face (mean diff ${dn.toStringAsFixed(2)})');
      check(ds > dn, 'strong changes more than natural (${ds.toStringAsFixed(2)} > ${dn.toStringAsFixed(2)})');
    }
    // Per-face toggle: keeping no face box = nothing restored.
    final none = await direct(UpscaleRequest(jobId: 'none', inputPath: facePath, outputPath: await out('none.jpg'),
        scale: 2, denoise: DenoiseLevel.light, useGpu: false, tag: false,
        options: const LiftOptions(faces: true, faceBoxes: [[0, 0, 0.01, 0.01]])));
    check(none != null && none.faces == 0, 'a face switched off is left alone (restored ${none?.faces})');

    // ---- 3. Colorize a black-and-white photo.
    final demo = img.decodeJpg(base64Decode(demoPhotoBase64))!;
    final gray = img.grayscale(img.Image.from(demo));
    final grayPath = '${dir.path}/bw.jpg';
    await File(grayPath).writeAsBytes(img.encodeJpg(gray, quality: 95), flush: true);
    final col = await direct(UpscaleRequest(jobId: 'col', inputPath: grayPath, outputPath: await out('color.jpg'),
        scale: 2, denoise: DenoiseLevel.light, useGpu: false, tag: false,
        options: const LiftOptions(colorize: true)));
    double chroma(String p) {
      final x = img.decodeImage(File(p).readAsBytesSync())!;
      var s = 0.0, n = 0;
      for (var yy = 0; yy < x.height; yy += 4) {
        for (var xx = 0; xx < x.width; xx += 4) {
          final q = x.getPixel(xx, yy);
          s += (q.r - q.g).abs() + (q.g - q.b).abs();
          n++;
        }
      }
      return s / n;
    }

    final grayChroma = chroma(grayPath);
    final colChroma = col == null ? 0.0 : chroma(col.outputPath);
    check(colChroma > grayChroma + 8, 'colorize adds colour (chroma ${grayChroma.toStringAsFixed(1)} -> ${colChroma.toStringAsFixed(1)})');

    // ---- 4. 8x to PNG.
    final small = img.copyResize(demo, width: 200, height: 150);
    final smallPath = '${dir.path}/small.jpg';
    await File(smallPath).writeAsBytes(img.encodeJpg(small, quality: 92), flush: true);
    final x8 = await direct(UpscaleRequest(jobId: 'x8', inputPath: smallPath, outputPath: await out('x8.png'),
        scale: 8, denoise: DenoiseLevel.light, useGpu: false, tag: false,
        options: const LiftOptions(format: OutputFormat.png)));
    final x8Bytes = x8 == null ? Uint8List(0) : File(x8.outputPath).readAsBytesSync();
    check(x8Bytes.length > 8 && x8Bytes[1] == 0x50 && x8Bytes[2] == 0x4E && x8Bytes[3] == 0x47, 'PNG output is a PNG');
    final x8Img = x8Bytes.isEmpty ? null : img.decodePng(x8Bytes);
    check(x8Img?.width == 1600 && x8Img?.height == 1200, '8x: 200x150 -> ${x8Img?.width}x${x8Img?.height}');

    // ---- 5. HEIC output, and Flutter can show it.
    final heic = await direct(UpscaleRequest(jobId: 'heic', inputPath: smallPath, outputPath: await out('h.heic'),
        scale: 2, denoise: DenoiseLevel.light, useGpu: false, tag: false,
        options: const LiftOptions(format: OutputFormat.heic)));
    final hb = heic == null ? Uint8List(0) : File(heic.outputPath).readAsBytesSync();
    check(hb.length > 12 && String.fromCharCodes(hb.sublist(4, 8)) == 'ftyp', 'HEIC output has an ftyp box (${hb.length} bytes)');
    var heicShows = false;
    try {
      final codec = await ui.instantiateImageCodec(hb);
      final f = await codec.getNextFrame();
      heicShows = f.image.width == 400;
    } catch (e) {
      debugPrint('HEIC decode in Flutter: $e');
    }
    check(heicShows, 'Flutter decodes the HEIC result (result screen can show it)');

    // ---- 6. Date and location kept (and removable).
    final ex = img.Image.from(small);
    ex.exif.exifIfd['DateTimeOriginal'] = img.IfdValueAscii('1988:07:14 15:20:00');
    ex.exif.gpsIfd[0x0001] = img.IfdValueAscii('N');
    ex.exif.gpsIfd[0x0002] = _rat3(46, 1, 33, 1, 1800, 100);
    ex.exif.gpsIfd[0x0003] = img.IfdValueAscii('E');
    ex.exif.gpsIfd[0x0004] = _rat3(8, 1, 1, 1, 4200, 100);
    final exPath = '${dir.path}/exif.jpg';
    await File(exPath).writeAsBytes(img.encodeJpg(ex, quality: 92), flush: true);
    final kept = await direct(UpscaleRequest(jobId: 'kept', inputPath: exPath, outputPath: await out('kept.jpg'),
        scale: 2, denoise: DenoiseLevel.light, useGpu: false, tag: false));
    final keptEx = kept == null ? null : img.decodeJpgExif(File(kept.outputPath).readAsBytesSync());
    final keptDate = keptEx?.exifIfd['DateTimeOriginal']?.toString() ?? '';
    check(keptDate.contains('1988:07:14'), 'capture date kept ("$keptDate")');
    check(keptEx != null && !keptEx.gpsIfd.isEmpty, 'location kept');
    final dropped = await direct(UpscaleRequest(jobId: 'drop', inputPath: exPath, outputPath: await out('drop.jpg'),
        scale: 2, denoise: DenoiseLevel.light, useGpu: false, tag: false,
        options: const LiftOptions(keepMetadata: false)));
    final dropEx = dropped == null ? null : img.decodeJpgExif(File(dropped.outputPath).readAsBytesSync());
    check(dropEx == null || (dropEx.gpsIfd.isEmpty && dropEx.exifIfd['DateTimeOriginal'] == null), 'switch off: date and location removed');

    // ---- 7. Document mode: shaded paper comes out white, ink stays dark.
    final page = img.Image(width: 400, height: 300);
    for (var y = 0; y < 300; y++) {
      for (var x = 0; x < 400; x++) {
        final shade = (200 - x * 0.18 - y * 0.12).round().clamp(0, 255); // uneven light
        page.setPixelRgb(x, y, shade, shade, (shade * 0.95).round());
      }
    }
    for (var line = 0; line < 8; line++) {
      img.fillRect(page, x1: 30, y1: 30 + line * 30, x2: 360, y2: 36 + line * 30, color: img.ColorRgb8(35, 35, 40));
    }
    final pagePath = '${dir.path}/page.jpg';
    await File(pagePath).writeAsBytes(img.encodeJpg(page, quality: 90), flush: true);
    final doc = await direct(UpscaleRequest(jobId: 'doc', inputPath: pagePath, outputPath: await out('doc.jpg'),
        scale: 2, denoise: DenoiseLevel.strong, useGpu: false, tag: false,
        options: const LiftOptions(mode: LiftMode.document)));
    if (doc != null) {
      final d = img.decodeImage(File(doc.outputPath).readAsBytesSync())!;
      final paperCorner = d.getPixel(d.width - 20, d.height - 20).luminance;
      final ink = d.getPixel(200 * 2, 33 * 2).luminance;
      check(paperCorner > 225, 'document: dark corner of the page becomes white (${paperCorner.round()})');
      check(ink < 90, 'document: ink stays dark (${ink.round()})');
    } else {
      check(false, 'document mode ran');
    }

    // ---- 8. Illustration mode runs the illustration network on Core ML.
    final art = await direct(UpscaleRequest(jobId: 'art', inputPath: smallPath, outputPath: await out('art.jpg'),
        scale: 4, denoise: DenoiseLevel.light, useGpu: false, tag: false,
        options: const LiftOptions(mode: LiftMode.art)));
    check(art != null && art.engine == EngineKind.coreml && art.outWidth == 800, 'art mode: ${art?.engine.wire} ${art?.outWidth}x${art?.outHeight}');

    // ---- 9. Full UI run with faces on, then the result screen.
    nav.push(MaterialPageRoute(builder: (_) => LiftScreen(photo: face, store: store, runner: runner)));
    await settle(t, 3500);
    await binding.takeScreenshot('e2e-05-setup-faces-on');
    await t.tap(find.byIcon(Icons.arrow_forward));
    for (var i = 0; i < 900 && find.byType(ResultScreen).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await settle(t, 2500);
    final rec = store.history.isEmpty ? null : store.history.first;
    check(rec != null && rec.faces >= 1, 'UI run restored faces (${rec?.faces})');
    await binding.takeScreenshot('e2e-06-result-faces');
    nav.popUntil((r) => r.isFirst);
    await settle(t, 1500);

    // ---- 10. Batch of three.
    final batchFiles = <PickedPhoto>[];
    for (var i = 0; i < 3; i++) {
      final p = '${dir.path}/batch_$i.jpg';
      await File(p).writeAsBytes(img.encodeJpg(img.copyResize(demo, width: 320 + i * 40), quality: 90), flush: true);
      final d = img.decodeJpg(File(p).readAsBytesSync())!;
      batchFiles.add(PickedPhoto(path: p, width: d.width, height: d.height));
    }
    final before = store.history.length;
    nav.push(MaterialPageRoute(builder: (_) => BatchScreen(photos: batchFiles, store: store, runner: runner)));
    await settle(t, 2500);
    await binding.takeScreenshot('e2e-07-batch-setup');
    await t.tap(find.byIcon(Icons.arrow_forward));
    for (var i = 0; i < 900 && store.history.length < before + 3; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await settle(t, 2000);
    check(store.history.length == before + 3, 'batch restored 3 photos (${store.history.length - before})');
    await binding.takeScreenshot('e2e-08-batch-done');
    nav.popUntil((r) => r.isFirst);
    await settle(t, 1500);

    // ---- 11. Settings shows the packs; removing one frees it.
    nav.push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store)));
    await settle(t, 2000);
    await binding.takeScreenshot('e2e-09-settings-packs');
    await packs.remove(PackFeature.color);
    final gone = !await Directory('${support.path}/packs/${PackFeature.color.id}.mlpackage').exists();
    check(gone && !packs.installed(PackFeature.color), 'removing a pack deletes its files');
    nav.popUntil((r) => r.isFirst);
    await settle(t, 1000);
    await binding.takeScreenshot('e2e-10-home');

    debugPrint('E2E SUMMARY: ${failures.isEmpty ? 'ALL PASS' : 'FAILED ${failures.join(' | ')}'}');
    expect(failures, isEmpty);
  });
}

img.IfdValueRational _rat3(int n1, int d1, int n2, int d2, int n3, int d3) {
  final b = ByteData(24);
  for (final (i, v) in [n1, d1, n2, d2, n3, d3].indexed) {
    b.setUint32(i * 4, v, Endian.little);
  }
  return img.IfdValueRational.data(img.InputBuffer(b.buffer.asUint8List()), 3);
}
