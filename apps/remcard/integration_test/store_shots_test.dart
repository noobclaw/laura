import 'package:flutter/material.dart';
// App Store screenshots: drives the real app on the iOS simulator with demo
// decks and asks the driver (scripts/store_shots/driver.dart) to capture the
// screen. Run by .github/workflows/store-shots.yml with SHOT_LANG=en|zh.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:remcard/core/l10n.dart';
import 'package:remcard/main.dart' as app;
import 'package:remcard/tool/import_deck.dart';
import 'package:remcard/tool/models.dart';
import 'package:remcard/tool/ui/paywall_screen.dart';
import 'package:remcard/tool/ui/settings_screen.dart';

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
    final decks = zh
        ? {
            '日语 N3 单词': [
              ('諦める', 'あきらめる · 放弃'), ('偶然', 'ぐうぜん · 偶然'), ('相変わらず', 'あいかわらず · 照旧'),
              ('落ち着く', 'おちつく · 冷静下来'), ('締め切り', 'しめきり · 截止日期'), ('勘違い', 'かんちがい · 误会'),
              ('素直', 'すなお · 坦率'), ('懐かしい', 'なつかしい · 怀念的'), ('戸惑う', 'とまどう · 不知所措'),
              ('頼もしい', 'たのもしい · 可靠的'), ('曖昧', 'あいまい · 含糊'), ('工夫', 'くふう · 下功夫'),
            ],
            '四级英语核心词': [
              ('abandon', 'v. 放弃；抛弃'), ('consequence', 'n. 结果；后果'), ('reluctant', 'adj. 不情愿的'),
              ('sustain', 'v. 维持；支撑'), ('inevitable', 'adj. 不可避免的'), ('crucial', 'adj. 至关重要的'),
              ('approximately', 'adv. 大约'), ('enhance', 'v. 提高；增强'), ('acquire', 'v. 获得；习得'),
            ],
            '高中生物 · 细胞': [
              ('线粒体的功能', '有氧呼吸的主要场所，为细胞提供能量'), ('核糖体', '合成蛋白质的场所'),
              ('细胞膜的结构', '磷脂双分子层为基本支架，蛋白质镶嵌其中'), ('叶绿体', '光合作用的场所'),
              ('高尔基体', '对蛋白质进行加工、分类和包装'),
            ],
          }
        : {
            'Spanish · Everyday verbs': [
              ('to remember', 'recordar · yo recuerdo'), ('to choose', 'elegir · yo elijo'),
              ('to forget', 'olvidar · yo olvido'), ('to wake up', 'despertarse · me despierto'),
              ('to try', 'intentar · yo intento'), ('to borrow', 'pedir prestado'),
              ('to lend', 'prestar · yo presto'), ('to wait / to hope', 'esperar · yo espero'),
              ('to achieve', 'lograr · yo logro'), ('to share', 'compartir · yo comparto'),
              ('to arrive', 'llegar · yo llego'), ('to leave', 'salir · yo salgo'),
            ],
            'Biology · The cell': [
              ('What does the mitochondrion do?', 'Produces ATP by aerobic respiration — the cell\'s power supply'),
              ('Ribosome', 'Builds proteins from amino acids'), ('Cell membrane', 'Phospholipid bilayer with embedded proteins'),
              ('Chloroplast', 'Site of photosynthesis'), ('Golgi apparatus', 'Modifies, sorts and packages proteins'),
            ],
            'World capitals': [
              ('Australia', 'Canberra'), ('Canada', 'Ottawa'), ('Turkey', 'Ankara'), ('Brazil', 'Brasília'),
              ('New Zealand', 'Wellington'), ('Switzerland', 'Bern'), ('Morocco', 'Rabat'), ('Vietnam', 'Hanoi'),
            ],
          };
    for (final e in decks.entries) {
      store.importDeck(e.key, [for (final c in e.value) ImportedCard(c.$1, c.$2)]);
    }
    // Some history so the due counts and intervals look like a deck in use.
    final third = store.decks[2];
    for (final c in third.cards.take(5)) {
      store.reviewCard(c, Rating.good);
    }
    final second = store.decks[1];
    for (final c in second.cards.take(3)) {
      store.reviewCard(c, Rating.easy);
    }
    await settle(t, 1500);
    await binding.takeScreenshot('01-decks');

    // Deck detail: the card list and the review button.
    await t.tap(find.text(decks.keys.first));
    await settle(t);
    await binding.takeScreenshot('04-deck');
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle(t);

    // Review from home: question, then the answer with the four grades.
    await t.tap(find.textContaining(zh ? '复习 ' : 'Review ').last);
    await settle(t);
    await binding.takeScreenshot('02-question');
    await t.tap(find.text(tr(zh: '显示答案', en: 'Reveal answer')));
    await settle(t);
    await binding.takeScreenshot('03-answer');

    // Finish the session with Good to reach the summary.
    // The answer is showing now: grade it, then reveal-and-grade the rest.
    for (var i = 0; i < 120; i++) {
      final good = find.text(tr(zh: '良好', en: 'Good'));
      final reveal = find.text(tr(zh: '显示答案', en: 'Reveal answer'));
      if (good.evaluate().isNotEmpty) {
        await t.tap(good.first);
      } else if (reveal.evaluate().isNotEmpty) {
        await t.tap(reveal);
      } else {
        break;
      }
      await t.pump(const Duration(milliseconds: 250));
    }
    await settle(t);
    await binding.takeScreenshot('05-done');

    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.popUntil((r) => r.isFirst);
    await settle(t);
    store.pro = false;
    nav.push(MaterialPageRoute(builder: (_) => RcSettingsScreen(store: store)));
    await settle(t, 2000);
    await binding.takeScreenshot('06-settings');
    nav.push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const PaywallScreen()));
    await settle(t, 2000);
    await binding.takeScreenshot('07-paywall');
    nav.popUntil((r) => r.isFirst);
    await settle(t);
  });
}
