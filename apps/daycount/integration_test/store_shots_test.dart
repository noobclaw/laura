// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). The same demo days as the 2026-12
// design (design/ui/*.png), then every screen of the paper-calendar redesign.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:daycount/core/l10n.dart';
import 'package:daycount/main.dart' as app;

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
    final now = DateTime.now();
    DateTime inDays(int d) => DateTime(now.year, now.month, now.day).add(Duration(days: d));
    final zh = lang == 'zh';
    // A run per language on the same simulator: start from an empty list.
    store.events.clear();
    final bday = inDays(35);
    final first = zh ? '冰岛之旅' : 'Iceland trip';
    store.add(title: first, date: inDays(23), emoji: '✈️', colorValue: 0xFFE7625F, pinned: true,
        note: zh ? '10:20 的航班，落地凯夫拉维克后取车。' : 'Flight at 10:20. Pick up the rental car after landing in Keflavík.');
    store.add(title: zh ? '设计考试' : 'Design exam', date: inDays(10), emoji: '🎓', colorValue: 0xFFBE9A32);
    store.add(title: zh ? '妈妈的生日' : 'Mum’s birthday', date: DateTime(bday.year - 30, bday.month, bday.day), emoji: '🎂', colorValue: 0xFF6E88A5, yearlyRepeat: true);
    store.add(title: zh ? '搬进新家' : 'Moved into our home', date: inDays(-47), emoji: '🏠', colorValue: 0xFF8A8173);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    await settle(t, 2000);
    await binding.takeScreenshot('01-home');

    await t.tap(find.textContaining(first, findRichText: true).first);
    await settle(t, 2000);
    await binding.takeScreenshot('02-detail');

    await t.tap(find.text(tr(zh: '编辑', en: 'Edit day')));
    await settle(t);
    await binding.takeScreenshot('03-edit');
    nav.pop();
    await settle(t);

    await t.tap(find.text(tr(zh: '分享这一天', en: 'Share this day')).last);
    await settle(t);
    await binding.takeScreenshot('05-share');
    nav.pop();
    await settle(t);
    nav.pop();
    await settle(t);

    await t.tap(find.text(tr(zh: '桌面小组件', en: 'Home-screen widgets')));
    await settle(t);
    await binding.takeScreenshot('04-widgets');
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.more_horiz));
    await settle(t);
    await binding.takeScreenshot('06-settings');

    await t.tap(find.text(tr(zh: '了解 Pro', en: 'Explore Pro')));
    await settle(t);
    await binding.takeScreenshot('07-paywall');
  });
}
