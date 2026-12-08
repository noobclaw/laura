// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Spots are in UTC+0 (Lisbon, Cabo da
// Roca, Sintra) so the simulator's UTC clock shows the right local times.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:goldenscout/core/l10n.dart';
import 'package:goldenscout/main.dart' as app;
import 'package:goldenscout/tool/ui/paywall_screen.dart';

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
    final zh = lang == 'zh';
    final lisbon = store.addSaved(zh ? '里斯本 · 圣卢西亚观景台' : 'Lisbon · Miradouro', 38.7116, -9.1300)!;
    store.addSaved(zh ? '罗卡角 · 海崖' : 'Cabo da Roca cliffs', 38.7804, -9.4989);
    store.addSaved(zh ? '辛特拉 · 佩纳宫' : 'Sintra · Pena Palace', 38.7876, -9.3906);
    store.selectSaved(lisbon);
    await settle(t, 2500);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    await binding.takeScreenshot('01-today');

    await t.tap(find.bySemanticsLabel(RegExp(zh ? '太阳方位' : 'sun at')).first, warnIfMissed: false);
    await settle(t, 2000);
    await binding.takeScreenshot('02-compass');
    if (nav.canPop()) nav.pop();
    await settle(t);

    await t.tap(find.text(zh ? '规划' : 'Plan').last);
    await settle(t, 2000);
    await binding.takeScreenshot('03-plan');

    await t.tap(find.text(zh ? '机位' : 'Spots').last);
    await settle(t, 1500);
    await binding.takeScreenshot('04-spots');

    await t.tap(find.text(zh ? '今日' : 'Today').last);
    await settle(t, 1500);
    await t.tap(find.byIcon(Icons.ios_share).first);
    await settle(t, 2000);
    await binding.takeScreenshot('05-share-image');
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.more_horiz).first);
    await settle(t);
    await binding.takeScreenshot('06-settings');
    nav.pop();
    await settle(t);

    nav.push(MaterialPageRoute(builder: (_) => PaywallScreen(store: store)));
    await settle(t, 1500);
    await binding.takeScreenshot('07-paywall');
  });
}
