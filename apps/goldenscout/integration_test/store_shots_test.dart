// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Spots are in UTC+0 (Lisbon, Cabo da
// Roca, Sintra) so the simulator's UTC clock shows the right local times.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:goldenscout/core/l10n.dart';
import 'package:goldenscout/main.dart' as app;
import 'package:goldenscout/tool/ui/dial.dart';
import 'package:goldenscout/tool/ui/paywall_screen.dart';

import 'l10n_expect.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');

/// UI text in the shot language (en/zh written here, the rest from the
/// app's translation table).
String tx(String en, String zhText) => switch (lang) {
      'en' => en,
      'zh' => zhText,
      _ => kTr[en]?[lang] ?? en,
    };

/// Demo spots in each store language.
const spots = {
  'en': ('Lisbon · Miradouro', 'Cabo da Roca cliffs', 'Sintra · Pena Palace'),
  'zh': ('里斯本 · 圣卢西亚观景台', '罗卡角 · 海崖', '辛特拉 · 佩纳宫'),
  'zht': ('里斯本 · 聖露西亞觀景台', '羅卡角 · 海崖', '辛特拉 · 佩納宮'),
  'ja': ('リスボン · 展望台', 'ロカ岬の断崖', 'シントラ · ペーナ宮殿'),
  'ko': ('리스본 · 전망대', '호카곶 절벽', '신트라 · 페나 궁전'),
  'de': ('Lissabon · Miradouro', 'Klippen am Cabo da Roca', 'Sintra · Pena-Palast'),
  'fr': ('Lisbonne · Miradouro', 'Falaises du cap da Roca', 'Sintra · Palais de Pena'),
  'es': ('Lisboa · Miradouro', 'Acantilados del Cabo da Roca', 'Sintra · Palacio da Pena'),
  'pt': ('Lisboa · Miradouro', 'Falésias do Cabo da Roca', 'Sintra · Palácio da Pena'),
  'it': ('Lisbona · Miradouro', 'Scogliere di Cabo da Roca', 'Sintra · Palazzo della Pena'),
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
    final (a, b, c) = spots[lang] ?? spots['en']!;
    // Three saved spots need Pro (the free plan keeps one).
    store.unlockPro();
    final lisbon = store.addSaved(a, 38.7116, -9.1300)!;
    store.addSaved(b, 38.7804, -9.4989);
    store.addSaved(c, 38.7876, -9.3906);
    store.selectSaved(lisbon);
    await settle(t, 2500);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    await binding.takeScreenshot('01-today');

    await t.tap(find.byType(LightDial).first, warnIfMissed: false);
    await settle(t, 2000);
    await binding.takeScreenshot('02-compass');
    if (nav.canPop()) nav.pop();
    await settle(t);

    await t.tap(find.text(tx('Plan', '规划')).last);
    await settle(t, 2000);
    await binding.takeScreenshot('03-plan');

    await t.tap(find.text(tx('Spots', '机位')).last);
    await settle(t, 1500);
    await binding.takeScreenshot('04-spots');

    await t.tap(find.text(tx('Today', '今日')).last);
    await settle(t, 1500);
    await t.tap(find.byIcon(Icons.ios_share).first);
    await settle(t, 2000);
    await binding.takeScreenshot('05-share-image');
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.settings_outlined).first);
    await settle(t);
    await binding.takeScreenshot('06-settings');
    nav.pop();
    await settle(t);

    nav.push(MaterialPageRoute(builder: (_) => PaywallScreen(store: store)));
    await settle(t, 1500);
    await binding.takeScreenshot('07-paywall');
  });
}
