// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Site in Lisbon (UTC+0 in winter) so the
// simulator's UTC clock shows correct local pass times.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:orbit/core/l10n.dart';
import 'package:orbit/main.dart' as app;
import 'package:orbit/tool/models.dart';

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
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }
    await store.unlockPro();
    final zh = lang == 'zh';
    await store.setSite(ObserverSite(
      latitude: 38.7223,
      longitude: -9.1393,
      altitudeKm: 0.05,
      name: zh ? '里斯本' : 'Lisbon',
    ));
    await settle(t, 1000);
    for (var i = 0; i < 120 && store.searching; i++) {
      await settle(t, 500);
    }
    await settle(t, 2000);
    await binding.takeScreenshot('01-passes');

    final cards = find.byType(InkWell);
    if (cards.evaluate().isNotEmpty) {
      await t.tap(find.descendant(of: find.byType(Card), matching: find.byType(InkWell)).first);
      await settle(t, 2500);
      await binding.takeScreenshot('02-pass');
      await t.pageBack();
      await settle(t);
    }

    await t.tap(find.byIcon(Icons.satellite_alt_outlined).last);
    await settle(t, 2000);
    await binding.takeScreenshot('03-targets');
  });
}
