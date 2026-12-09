// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Inputs are an illustrative demo photo
// (demo_photo.dart) written as camera-sized files; every result, size and
// saving shown is computed by the app itself during the run.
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
import 'package:picbox/tool/pro.dart';
import 'package:picbox/tool/ui/compress_screen.dart';
import 'package:picbox/tool/ui/crop_screen.dart';
import 'package:picbox/tool/ui/metadata_screen.dart';
import 'package:picbox/tool/ui/resize_screen.dart';
import 'package:picbox/tool/ui/result_screen.dart';
import 'package:picbox/tool/ui/settings_screen.dart';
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

  testWidgets('store shots', timeout: const Timeout(Duration(minutes: 6)), (t) async {
    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }

    // Four camera-sized demo files (the fourth shows the free batch limit).
    final dir = await getTemporaryDirectory();
    final base = img.decodeJpg(base64Decode(demoPhotoBase64))!;
    final big = img.copyResize(base, width: 4000, height: 3000, interpolation: img.Interpolation.cubic);
    // Camera-like EXIF (make, model, time, GPS) so the metadata tool has
    // something real to find and strip, as it would on a phone photo.
    big.exif.imageIfd['Make'] = img.IfdValueAscii('Apple');
    big.exif.imageIfd['Model'] = img.IfdValueAscii('iPhone 15');
    big.exif.imageIfd['Software'] = img.IfdValueAscii('17.5');
    big.exif.imageIfd['DateTime'] = img.IfdValueAscii('2026:08:14 18:42:07');
    big.exif.gpsIfd[0x0001] = img.IfdValueAscii('N');
    big.exif.gpsIfd[0x0002] = _rat3(46, 1, 33, 1, 1800, 100);
    big.exif.gpsIfd[0x0003] = img.IfdValueAscii('E');
    big.exif.gpsIfd[0x0004] = _rat3(8, 1, 1, 1, 4200, 100);
    final jpg = img.encodeJpg(big, quality: 96);
    final names = ['IMG_1024.HEIC', 'IMG_1025.JPG', 'IMG_1026.JPG', 'IMG_1027.JPG'];
    final images = <SourceImage>[];
    for (var i = 0; i < names.length; i++) {
      final f = File('${dir.path}/demo_$i.jpg');
      await f.writeAsBytes(jpg, flush: true);
      images.add(SourceImage(
        id: 'demo$i',
        path: f.path,
        name: names[i],
        bytes: jpg.length,
        width: 4000,
        height: 3000,
        format: ImageFormat.jpeg,
        originalFormat: i == 0 ? ImageFormat.heic : null,
      ));
    }
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    Future<void> open(Widget page, String shot, {int n = 4, int wait = 2500}) async {
      store.setPendingImages(images.take(n).toList());
      nav.push(MaterialPageRoute(builder: (_) => page));
      await settle(t, wait);
      debugPrint('STEP shot $shot'); await binding.takeScreenshot(shot);
    }

    await open(CompressScreen(store: store), '02-tool-compress');
    debugPrint('STEP compress start');
    // The app's own button label, so every SHOT_LANG value finds it.
    await t.tap(find.text(ToolMeta.of(ToolKind.compress).action(3)));
    for (var i = 0; i < 600 && find.byType(ResultScreen).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await settle(t, 2500);
    debugPrint('STEP result');
    await binding.takeScreenshot('05-result');
    await t.tap(find.text('IMG_1024.HEIC'));
    await settle(t, 2500);
    await binding.takeScreenshot('06-compare');
    nav.popUntil((r) => r.isFirst);
    await settle(t, 2000);
    await binding.takeScreenshot('01-home');

    await open(MetadataScreen(store: store), '03-tool-exif', wait: 4000);
    nav.pop();
    await settle(t);
    await open(WatermarkScreen(store: store), '04-tool-watermark', n: 3, wait: 3000);
    nav.pop();
    await settle(t);
    await open(ResizeScreen(store: store), '09-tool-resize-convert');
    nav.pop();
    await settle(t);
    await open(CropScreen(store: store), '10-tool-crop', n: 3, wait: 3000);
    nav.pop();
    await settle(t);

    nav.push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store)));
    await settle(t, 2000);
    await binding.takeScreenshot('07-settings');
    nav.push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const PaywallScreen()));
    await settle(t, 2000);
    await binding.takeScreenshot('08-paywall');
    nav.popUntil((r) => r.isFirst);
    await settle(t);
  });
}

img.IfdValueRational _rat3(int n1, int d1, int n2, int d2, int n3, int d3) {
  final b = ByteData(24);
  for (final (i, v) in [n1, d1, n2, d2, n3, d3].indexed) {
    b.setUint32(i * 4, v, Endian.little);
  }
  return img.IfdValueRational.data(img.InputBuffer(b.buffer.asUint8List()), 3);
}
