// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). The input is an illustrative demo
// photo (demo_photo.dart); every restored result is made by the app's own
// engine on the simulator, and labelled with the engine that really ran.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photolift/core/l10n.dart';
import 'package:photolift/main.dart' as app;
import 'package:photolift/tool/lift_screen.dart';
import 'package:photolift/tool/media.dart';
import 'package:photolift/tool/models.dart';
import 'package:photolift/tool/pro.dart';
import 'package:photolift/tool/result_screen.dart';
import 'package:photolift/tool/ui/settings_screen.dart';

import 'demo_photo.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store shots', (t) async {
    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    final runner = app.tool.runner;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/lakeside-1988.jpg');
    await file.writeAsBytes(base64Decode(demoPhotoBase64), flush: true);
    final picked = PickedPhoto(path: file.path, width: 800, height: 600);

    // Two earlier restorations for the recent row, made by the real engine.
    for (var i = 0; i < 2; i++) {
      await runner.run(photo: picked, scale: 2, denoise: DenoiseLevel.light);
    }
    await settle(t, 500);

    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute(builder: (_) => LiftScreen(photo: picked, store: store, runner: runner)));
    await settle(t, 2500);
    await binding.takeScreenshot('02-setup');

    await t.tap(find.byIcon(Icons.arrow_forward));
    var shotProcessing = false;
    for (var i = 0; i < 600 && find.byType(ResultScreen).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 200));
      if (!shotProcessing && i == 15) {
        await binding.takeScreenshot('03-processing');
        shotProcessing = true;
      }
    }
    await settle(t, 2500);
    await binding.takeScreenshot('04-result');
    nav.popUntil((r) => r.isFirst);
    await settle(t, 2000);
    await binding.takeScreenshot('01-home');

    nav.push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store)));
    await settle(t, 2000);
    await binding.takeScreenshot('05-settings');
    nav.push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => PaywallScreen(store: store)));
    await settle(t, 2500);
    await binding.takeScreenshot('06-paywall');
    nav.pop();
    await settle(t);
    nav.pop();
    await settle(t);
  });
}
