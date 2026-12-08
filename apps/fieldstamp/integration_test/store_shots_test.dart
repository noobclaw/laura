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
import 'package:fieldstamp/tool/models.dart';
import 'package:fieldstamp/tool/watermark.dart';
import 'package:fieldstamp/tool/ui/paywall_screen.dart';
import 'package:fieldstamp/tool/ui/stamp_band.dart';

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
    final zh = lang == 'zh';
    final project = store.addProject(zh ? '河堤加固 · 三标段' : 'Levee repair · Reach 3');
    final base = DateTime.now().subtract(const Duration(hours: 3));
    var n = 0;
    for (final name in await Future.wait(photos.map(fetch))) {
      if (name == null) continue;
      final r = StampReading(
        latitude: 38.5811 + n * 0.0013,
        longitude: -121.4369 - n * 0.0021,
        altitude: 9.4 + n,
        accuracy: 4,
        heading: 212.0 + n * 7,
        time: base.add(Duration(minutes: 17 * n)),
      );
      final stamped = await burnWatermark(
        name,
        StampData.from(r, project: project.name, fmt: store.coordFormat, unit: store.altUnit, pro: false),
      );
      final p = await store.saveCapture(stamped, r, project.id);
      if (p != null && n == 0) {
        store.updateNote(p, zh ? '防渗墙质量抽检，未见裂缝。' : 'Cutoff wall spot check. No visible cracking.');
      }
      n++;
    }
    await settle(t, 1500);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    // No camera on the simulator: the viewfinder can only show its
    // no-camera state, so the set starts with the stamped photo instead.
    await settle(t, 2000);

    // The newest photo (thumbnail beside the shutter) → the stamped photo.
    await t.tap(find.bySemanticsLabel(RegExp(zh ? '查看刚拍的照片' : 'Open the latest photo')));
    await settle(t, 2500);
    await binding.takeScreenshot('02-photo-burned');
    nav.pop();
    await settle(t);

    await t.tap(find.textContaining(zh ? '相册' : 'Gallery'));
    await settle(t, 2500);
    await binding.takeScreenshot('03-gallery');

    await t.tap(find.text(zh ? '选择' : 'Select'));
    await settle(t);
    final tiles = find.byType(GestureDetector);
    await t.tap(find.textContaining(':').at(0));
    await t.tap(find.textContaining(':').at(1));
    await settle(t);
    await binding.takeScreenshot('04-select-export');
    expect(tiles, findsWidgets);
    await t.tap(find.text(zh ? '取消' : 'Cancel'));
    await settle(t);

    await t.tap(find.textContaining(':').first);
    await settle(t, 2500);
    await binding.takeScreenshot('05-photo');
    nav.pop();
    await settle(t);
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.more_horiz));
    await settle(t);
    await binding.takeScreenshot('08-settings');

    await t.tap(find.text(zh ? '项目' : 'Projects'));
    await settle(t);
    await binding.takeScreenshot('07-projects');
    nav.pop();
    await settle(t);

    nav.push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
    await settle(t);
    await binding.takeScreenshot('09-paywall');
  });
}
