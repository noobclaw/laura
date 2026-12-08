// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Spots are in UTC+0 (Lisbon, Cabo da
// Roca, Sintra) so the simulator's UTC clock shows the right local times.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:goldenscout/core/l10n.dart';
import 'package:goldenscout/main.dart' as app;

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
    store.unlockPro();
    final zh = lang == 'zh';
    final lisbon = store.addSaved(zh ? '里斯本 · 圣卢西亚观景台' : 'Lisbon · Miradouro', 38.7116, -9.1300)!;
    store.addSaved(zh ? '罗卡角 · 海崖' : 'Cabo da Roca cliffs', 38.7804, -9.4989);
    store.addSaved(zh ? '辛特拉 · 佩纳宫' : 'Sintra · Pena Palace', 38.7876, -9.3906);
    store.selectSaved(lisbon);
    await settle(t, 2500);
    await binding.takeScreenshot('01-today');

    await t.tap(find.byIcon(Icons.event_outlined).last);
    await settle(t, 2000);
    await binding.takeScreenshot('02-plan');

    await t.tap(find.byIcon(Icons.place_outlined).last);
    await settle(t, 2000);
    await binding.takeScreenshot('03-spots');
  });
}
