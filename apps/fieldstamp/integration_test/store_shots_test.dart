// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). The simulator has no camera, so the
// photos are public-domain U.S. Army Corps of Engineers site photos from
// Wikimedia Commons (works of the U.S. federal government), stamped with the
// app's own watermark code exactly as a capture would be.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:fieldstamp/core/l10n.dart';
import 'package:fieldstamp/main.dart' as app;
import 'package:fieldstamp/tool/models.dart';
import 'package:fieldstamp/tool/watermark.dart';
import 'package:fieldstamp/tool/ui/paywall_screen.dart';
import 'package:fieldstamp/tool/ui/stamp_band.dart';

import 'l10n_expect.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');

/// UI text in the shot language (en/zh written here, the rest from the
/// app's translation table).
String tx(String en, String zhText) => switch (lang) {
      'en' => en,
      'zh' => zhText,
      _ => kTr[en]?[lang] ?? en,
    };

/// Demo project and note, written for each store language.
const demo = {
  'en': ('Levee repair · Reach 3', 'Cutoff wall spot check. No visible cracking.'),
  'zh': ('河堤加固 · 三标段', '防渗墙质量抽检，未见裂缝。'),
  'zht': ('河堤加固 · 第三標段', '截水牆抽檢，未見裂縫。'),
  'ja': ('堤防補強 · 第3工区', '止水壁の抜き取り検査。ひび割れなし。'),
  'ko': ('제방 보강 · 3공구', '차수벽 표본 점검. 균열 없음.'),
  'de': ('Deichsanierung · Abschnitt 3', 'Stichprobe Dichtwand. Keine Risse sichtbar.'),
  'fr': ('Réfection de digue · Tronçon 3', 'Contrôle du mur parafouille. Aucune fissure visible.'),
  'es': ('Reparación del dique · Tramo 3', 'Revisión del muro pantalla. Sin grietas visibles.'),
  'pt': ('Reforço do dique · Trecho 3', 'Inspeção da parede de vedação. Sem fissuras visíveis.'),
  'it': ('Rinforzo argine · Lotto 3', 'Controllo del diaframma. Nessuna crepa visibile.'),
};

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
    // Attach the app once through the test binding so the capture boundary
    // remains above the navigator for every screen.
    final screen = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: screen,
      child: const app.FieldStampApp(),
    ));
    await settle(t, 3000);

    // Read the Flutter layer directly. Native UIWindow screenshots can be
    // entirely white on a headless iOS simulator even after widgets render.
    final screenshots = <Map<String, Object?>>[];
    binding.reportData = {'screenshots': screenshots};
    Future<void> capture(String name) async {
      await t.pump();
      final context = screen.currentContext;
      if (context == null || !context.mounted) return;
      final boundary = context.findRenderObject()! as RenderRepaintBoundary;
      final ratio = View.of(context).devicePixelRatio;
      final bytes = await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: ratio);
        try {
          return (await image.toByteData(format: ui.ImageByteFormat.png))!
              .buffer.asUint8List();
        } finally {
          image.dispose();
        }
      });
      expect(bytes, isNotNull, reason: 'Failed to capture $name');
      expect(bytes!.length, greaterThan(80000), reason: 'Blank or incomplete capture: $name');
      screenshots.add({'screenshotName': name, 'bytes': bytes});
    }
    final store = app.tool.store;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }
    final (projectName, noteText) = demo[lang] ?? demo['en']!;
    final project = store.addProject(projectName);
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
        store.updateNote(p, noteText);
      }
      n++;
    }
    expect(n, photos.length, reason: 'Download all four site photos');
    await settle(t, 1500);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    // No camera on the simulator: the viewfinder can only show its
    // no-camera state, so the set starts with the stamped photo instead.
    await settle(t, 2000);

    // The newest photo (thumbnail beside the shutter) → the stamped photo.
    await t.tap(find.bySemanticsLabel(RegExp(RegExp.escape(tx('Open the latest photo', '查看刚拍的照片')))));
    await settle(t, 2500);
    await capture('02-photo-burned');
    nav.pop();
    await settle(t);

    await t.tap(find.textContaining(tx('Gallery ·', '相册 ·')));
    await settle(t, 2500);
    await capture('03-gallery');

    await t.tap(find.text(tx('Select', '选择')));
    await settle(t);
    final tiles = find.byType(GestureDetector);
    await t.tap(find.textContaining(':').at(0));
    await t.tap(find.textContaining(':').at(1));
    await settle(t);
    await capture('04-select-export');
    expect(tiles, findsWidgets);
    await t.tap(find.text(tx('Cancel', '取消')));
    await settle(t);

    await t.tap(find.textContaining(':').first);
    await settle(t, 2500);
    await capture('05-photo');
    nav.pop();
    await settle(t);
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.settings_outlined));
    await settle(t);
    await capture('08-settings');

    await t.tap(find.text(tx('Projects', '项目')));
    await settle(t);
    await capture('07-projects');
    nav.pop();
    await settle(t);

    nav.push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
    await settle(t);
    await capture('09-paywall');
  });
}
