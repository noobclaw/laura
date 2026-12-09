// End-to-end check of every tool on the simulator: open the tool, run it on
// two real camera-sized files through the UI, then check the files it wrote
// actually have the property the tool promises, and that the result screen
// describes the tool that ran (a crop must not be reported as compression).
// Screenshots of each result screen go to the store-shots branch for review.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:picbox/core/l10n.dart';
import 'package:picbox/main.dart' as app;
import 'package:picbox/tool/models.dart';
import 'package:picbox/tool/ui/compress_screen.dart';
import 'package:picbox/tool/ui/convert_screen.dart';
import 'package:picbox/tool/ui/crop_screen.dart';
import 'package:picbox/tool/ui/metadata_screen.dart';
import 'package:picbox/tool/ui/resize_screen.dart';
import 'package:picbox/tool/ui/result_screen.dart';
import 'package:picbox/tool/ui/watermark_screen.dart';
import 'package:picbox/tool/ui/widgets.dart';

import 'demo_photo.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every tool does what it says', timeout: const Timeout(Duration(minutes: 12)), (t) async {
    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }

    final dir = await getTemporaryDirectory();
    final base = img.decodeJpg(base64Decode(demoPhotoBase64))!;
    final big = img.copyResize(base, width: 4000, height: 3000, interpolation: img.Interpolation.cubic);
    big.exif.imageIfd['Make'] = img.IfdValueAscii('Apple');
    big.exif.imageIfd['Model'] = img.IfdValueAscii('iPhone 15');
    big.exif.imageIfd['DateTime'] = img.IfdValueAscii('2026:08:14 18:42:07');
    big.exif.gpsIfd[0x0001] = img.IfdValueAscii('N');
    big.exif.gpsIfd[0x0002] = _rat3(46, 1, 33, 1, 1800, 100);
    big.exif.gpsIfd[0x0003] = img.IfdValueAscii('E');
    big.exif.gpsIfd[0x0004] = _rat3(8, 1, 1, 1, 4200, 100);
    final jpg = img.encodeJpg(big, quality: 96);
    final png = img.encodePng(img.copyResize(base, width: 1600, height: 1200));

    Future<List<SourceImage>> files(String tag, {bool asPng = false}) async {
      final out = <SourceImage>[];
      for (var i = 0; i < 2; i++) {
        final f = File('${dir.path}/${tag}_$i.${asPng ? 'png' : 'jpg'}');
        await f.writeAsBytes(asPng ? png : jpg, flush: true);
        out.add(SourceImage(
          id: '$tag$i',
          path: f.path,
          name: 'IMG_${tag}_$i.${asPng ? 'PNG' : 'JPG'}',
          bytes: asPng ? png.length : jpg.length,
          width: asPng ? 1600 : 4000,
          height: asPng ? 1200 : 3000,
          format: asPng ? ImageFormat.png : ImageFormat.jpeg,
        ));
      }
      return out;
    }

    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    final failures = <String>[];
    void check(bool ok, String what) {
      debugPrint('${ok ? 'PASS' : 'FAIL'} $what');
      if (!ok) failures.add(what);
    }

    Future<List<JobResult>> run(ToolKind kind, Widget page, List<SourceImage> src,
        {Future<void> Function()? edit}) async {
      store.lastResults = null; // never judge a tool by the previous tool's files
      store.setPendingImages(src);
      nav.push(MaterialPageRoute(builder: (_) => page));
      await settle(t, 2500);
      if (edit != null) await edit();
      final action = ToolMeta.of(kind).action(src.length);
      await t.ensureVisible(find.text(action));
      await t.tap(find.text(action));
      for (var i = 0; i < 900 && find.byType(ResultScreen).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await settle(t, 2000);
      check(find.byType(ResultScreen).evaluate().isNotEmpty, '${kind.name}: result screen shown');
      await binding.takeScreenshot('e2e-${kind.name}');
      // The headline must name this tool; only size tools may say "saved".
      final saved = find.textContaining(lang == 'zh' ? '省下' : 'saved.');
      if (!isSizeTool(kind)) {
        check(saved.evaluate().isEmpty, '${kind.name}: no "saved" headline');
        check(find.text(doneHeadline(kind, src.length)).evaluate().isNotEmpty, '${kind.name}: headline says what it did');
      }
      final res = List<JobResult>.of(store.lastResults ?? const []);
      check(res.length == src.length && res.every((r) => r.ok), '${kind.name}: ${res.where((r) => r.ok).length}/${src.length} ok');
      final suffix = ToolMeta.of(kind).suffix;
      check(res.every((r) => r.outputPath?.contains(suffix) ?? false), '${kind.name}: outputs come from this tool (*$suffix*)');
      nav.popUntil((r) => r.isFirst);
      await settle(t, 1200);
      return res;
    }

    img.Image? decode(JobResult r) => img.decodeImage(File(r.outputPath!).readAsBytesSync());

    // Compress: smaller files.
    var res = await run(ToolKind.compress, CompressScreen(store: store), await files('cmp'));
    for (final r in res.where((r) => r.ok)) {
      check(r.outputBytes! < r.source.bytes, 'compress: ${r.source.bytes} -> ${r.outputBytes} bytes');
    }

    // Resize: other pixel dimensions.
    res = await run(ToolKind.resize, ResizeScreen(store: store), await files('rsz'));
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d != null && (d.width != 4000 || d.height != 3000), 'resize: 4000x3000 -> ${d?.width}x${d?.height}');
    }

    // Convert: PNG in, JPEG out.
    res = await run(ToolKind.convert, ConvertScreen(store: store), await files('cnv', asPng: true));
    for (final r in res.where((r) => r.ok)) {
      final b = File(r.outputPath!).readAsBytesSync();
      check(b.length > 3 && b[0] == 0xFF && b[1] == 0xD8, 'convert: output is JPEG (${r.outputPath!.split('.').last})');
    }

    // Crop: pick 1:1, the output must be square and smaller than the source.
    res = await run(ToolKind.crop, CropScreen(store: store), await files('crp'), edit: () async {
      final square = find.text('1:1');
      await t.ensureVisible(square.first);
      await t.tap(square.first);
      await settle(t, 800);
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      check(d != null && d.width == d.height && d.width < 4000, 'crop 1:1: -> ${d?.width}x${d?.height}');
    }

    // Metadata: no GPS, no camera make.
    res = await run(ToolKind.metadata, MetadataScreen(store: store), await files('meta'));
    for (final r in res.where((r) => r.ok)) {
      final ex = img.decodeJpgExif(File(r.outputPath!).readAsBytesSync());
      final gps = ex?.gpsIfd.isEmpty ?? true;
      final make = ex?.imageIfd['Make'] == null;
      check(gps && make, 'metadata: gps removed=$gps make removed=$make');
    }

    // Watermark: pixels changed somewhere.
    res = await run(ToolKind.watermark, WatermarkScreen(store: store), await files('wm'), edit: () async {
      await t.enterText(find.byType(TextField).first, '© 2026 PicWorks test');
      await settle(t, 800);
    });
    for (final r in res.where((r) => r.ok)) {
      final d = decode(r);
      var diff = 0.0;
      if (d != null && d.width == big.width && d.height == big.height) {
        for (var y = 0; y < d.height; y += 16) {
          for (var x = 0; x < d.width; x += 16) {
            final a = d.getPixel(x, y), b = big.getPixel(x, y);
            diff += (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();
          }
        }
        diff /= (d.width / 16) * (d.height / 16);
      }
      check(diff > 1.0, 'watermark: mean pixel change ${diff.toStringAsFixed(2)} (size ${d?.width}x${d?.height})');
    }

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
