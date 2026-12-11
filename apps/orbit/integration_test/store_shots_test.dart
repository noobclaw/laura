// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Site in Lisbon (UTC+0 in winter) so the
// simulator's UTC clock shows correct local pass times.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:orbit/core/l10n.dart';
import 'package:orbit/main.dart' as app;
import 'package:orbit/tool/models.dart';
import 'package:orbit/tool/ui/paywall_screen.dart';

import 'expect_l10n.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');

/// Button text in the running language (see expect_l10n.dart).
String l(String en, String zh) =>
    lang == 'en' ? en : lang == 'zh' ? zh : kExpect[en]?[lang] ?? en;

/// Demo site name, localised like a user would type it.
const _lisbon = {
  'en': 'Lisbon', 'zh': '里斯本', 'zht': '里斯本', 'ja': 'リスボン', 'ko': '리스본',
  'de': 'Lissabon', 'fr': 'Lisbonne', 'es': 'Lisboa', 'pt': 'Lisboa', 'it': 'Lisbona',
};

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
    await store.setSite(ObserverSite(
      latitude: 38.7223,
      longitude: -9.1393,
      altitudeKm: 0.05,
      name: _lisbon[lang] ?? 'Lisbon',
    ));
    await settle(t, 1000);
    for (var i = 0; i < 120 && store.searching; i++) {
      await settle(t, 500);
    }
    await settle(t, 2000);
    await binding.takeScreenshot('01-passes');

    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    final open = find.text(l('Open pass & pointing', '打开过境与指向'));
    if (open.evaluate().isNotEmpty) {
      await t.tap(open);
      await settle(t, 2500);
      await binding.takeScreenshot('02-pass');
      await t.tap(find.text(l('Point me to the pass', '带我对准它')));
      await settle(t, 2000);
      await binding.takeScreenshot('03-align');
      nav.pop();
      await settle(t);
      nav.pop();
      await settle(t);
    }

    await t.tap(find.text(l('Targets', '目标')).first);
    await settle(t, 2000);
    await binding.takeScreenshot('04-targets');
    await t.tap(find.text(l('Update data', '更新数据')));
    await settle(t);
    await binding.takeScreenshot('05-update-data');
    nav.pop();
    await settle(t);
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.keyboard_arrow_down).first);
    await settle(t);
    await binding.takeScreenshot('06-site');
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.settings_outlined).first);
    await settle(t);
    await binding.takeScreenshot('07-settings');
    nav.push(MaterialPageRoute(builder: (_) => PaywallScreen(store: store)));
    await settle(t, 1500);
    await binding.takeScreenshot('08-paywall');
  });
}
