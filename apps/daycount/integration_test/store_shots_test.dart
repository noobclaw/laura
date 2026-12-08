// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Demo days, then home / detail / editor.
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
    store.unlockPro();
    final now = DateTime.now();
    DateTime inDays(int d) => DateTime(now.year, now.month, now.day).add(Duration(days: d));
    final zh = lang == 'zh';
    final first = zh ? '去冰岛看极光' : 'Iceland trip';
    store.add(title: first, date: inDays(23), emoji: '✈️', colorValue: 0xFF3E9CE7, pinned: true,
        note: zh ? '雷克雅未克 · 四晚' : 'Reykjavík · four nights');
    store.add(title: zh ? '妈妈的生日' : "Mom's birthday", date: inDays(9), emoji: '🎂', colorValue: 0xFFE06FAE, yearlyRepeat: true);
    store.add(title: zh ? '结婚纪念日' : 'Our anniversary', date: inDays(-365 * 3 + 41), emoji: '💍', colorValue: 0xFFE7625F, yearlyRepeat: true);
    store.add(title: zh ? '考研' : 'Bar exam', date: inDays(58), emoji: '📚', colorValue: 0xFF7C6FE0);
    store.add(title: zh ? '戒糖第' : 'Sugar-free since', date: inDays(-47), emoji: '🌱', colorValue: 0xFF4CAF82);
    store.add(title: zh ? '春节回家' : 'Home for the holidays', date: inDays(17), emoji: '🏡', colorValue: 0xFFEF8E3E);
    await settle(t, 2000);
    await binding.takeScreenshot('01-home');

    await t.tap(find.text(zh ? '妈妈的生日' : "Mom's birthday").first);
    await settle(t, 2500);
    await binding.takeScreenshot('02-detail');
    await t.pageBack();
    await settle(t);

    await t.tap(find.text(tr(zh: '添加日子', en: 'Add a day')));
    await settle(t);
    await t.enterText(find.byType(TextField).first, zh ? '第一次马拉松' : 'First marathon');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await settle(t);
    await binding.takeScreenshot('03-edit');
  });
}
