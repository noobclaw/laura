// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). The simulator has no camera, so the
// photos are public-domain U.S. Army Corps of Engineers site photos from
// Wikimedia Commons (works of the U.S. federal government), stamped with the
// app's own watermark code exactly as a capture would be.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fieldstamp/core/l10n.dart';
import 'package:fieldstamp/main.dart' as app;
import 'package:fieldstamp/tool/geo_format.dart';
import 'package:fieldstamp/tool/models.dart';
import 'package:fieldstamp/tool/watermark.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');

const photos = [
  'Quality_checking_River_Park_seepage_cutoff_wall_(14849468200).jpg',
  'Cal_Expo_levee_repair_makes_it_five_(15891295724).jpg',
  'American_River_levee_improvement_construction_(6344453683).jpg',
  'Quality_checking_River_Park_seepage_cutoff_wall_(15035759622).jpg',
];

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<Uint8List?> fetch(String name) async {
  try {
    final c = HttpClient()..userAgent = 'laura-store-shots/1.0 (screenshots; public-domain images)';
    final req = await c.getUrl(Uri.parse('https://commons.wikimedia.org/wiki/Special:FilePath/$name?width=1600'));
    final res = await req.close();
    if (res.statusCode != 200) return null;
    final b = BytesBuilder();
    await for (final chunk in res) {
      b.add(chunk);
    }
    return b.takeBytes();
  } catch (e) {
    debugPrint('fetch $name failed: $e');
    return null;
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store shots', (t) async {
    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }
    store.unlockPro();
    final zh = lang == 'zh';
    final project = store.addProject(zh ? '河堤加固 · 三标段' : 'Levee repair · Reach 3');
    final base = DateTime(2026, 11, 18, 9, 12);
    var n = 0;
    for (final name in await Future.wait(photos.map(fetch))) {
      if (name == null) continue;
      final r = StampReading(
        latitude: 38.5811 + n * 0.0013,
        longitude: -121.4369 - n * 0.0021,
        altitude: 9.4 + n,
        accuracy: 4,
        heading: 212.0 + n * 37,
        time: base.add(Duration(minutes: 17 * n)),
      );
      final stamped = await burnWatermark(
        name,
        WatermarkContent(lines: [
          formatLatLon(r.latitude, r.longitude, store.coordFormat),
          'Alt ${formatAltitude(r.altitude, store.altUnit)}   Bearing ${formatHeading(r.heading)}   ±4m',
          formatTimestamp(r.time),
          project.name,
        ]),
      );
      final p = await store.saveCapture(stamped, r, project.id);
      if (p != null && n == 0) {
        store.updateNote(p, zh ? '防渗墙质量抽检 · 已通过' : 'Cutoff wall spot check · passed');
      }
      n++;
    }
    await settle(t, 1500);

    await t.tap(find.byIcon(Icons.photo_library_outlined).last);
    await settle(t, 2500);
    await binding.takeScreenshot('01-gallery');

    await t.tap(find.byType(Image).first, warnIfMissed: false);
    await settle(t, 2500);
    await binding.takeScreenshot('02-photo');
  });
}
