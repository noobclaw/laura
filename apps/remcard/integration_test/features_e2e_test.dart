// G8e feature acceptance for Remcard: every user-facing feature, driven
// through the UI on the simulator, then checked against the real outcome
// (cards and schedules in the store, the JSON file re-read from disk, FSRS
// intervals against an independent calculation, the wording on screen).
// Run by store-shots.yml with target=features_e2e_test.dart; one PASS/FAIL
// line per check, then "E2E SUMMARY:".
//
// FEATURES (from PLAN.md, store/listing.md, store-aso/spec.json and the UI)
//  R01 Empty home offers: sample deck, new deck, import.
//  R02 "Try a sample deck" creates an 8-card deck, all due; home says so.
//  R03 New deck: empty name and duplicate name are refused with a reason.
//  R04 Free tier: a 3rd deck opens the paywall (never a purchase).
//  R05 Add cards: empty sides refused; Save keeps the editor open for the
//      next card and confirms inline; cards are new and due today.
//  R06 Edit a card: text changes, schedule unchanged.
//  R07 Delete a card, Undo puts it back in place.
//  R08 Search cards (front or back); no-match message.
//  R09 Review: tap the card or "Reveal answer"; the four buttons show the
//      next interval; Hard/Good/Easy match an independent FSRS-5 calculation
//      and the tap assigns exactly the interval shown; "Again" brings the
//      card back this session ("One more try").
//  R10 Review complete: reviewed / relearned / due-tomorrow numbers equal an
//      independent count; the share image is 1080×1350 and not blank.
//  R11 Home review over all decks; afterwards "All caught up today".
//  R12 Cards come back on their due day (synthetic day change).
//  R13 Target retention 80 % lengthens the Good interval as FSRS says, and
//      persists.
//  R14 Import CSV: preview counts, skipped rows, merge into an existing deck
//      at the free limit; "Create new deck with Pro" opens the paywall.
//  R15 Import errors are visible and say what to do (no cards / not .apkg).
//  R16 Pro (unlocked synthetically: no StoreKit sandbox on CI): a 3rd deck
//      is allowed; Settings says unlocked.
//  R17 Import Anki .apkg: deck name from the collection, HTML stripped,
//      cloze note turned into a fill-the-blank card.
//  R18 Manage decks: long lists scroll; rename; delete confirms the count.
//  R19 Deck screen: rename deck, delete deck (back to home).
//  R20 Everything persists: a fresh store read from disk has the same decks,
//      cards and schedules.
//  R21 Settings: Explore Pro, privacy policy, how SRS works, About, Restore
//      purchases feedback; paywall price, Terms and Privacy.
//  R22 Dark mode: home, review and summary render (screenshots).
//  R23 Language switch in Settings changes the whole app at once and back.
//
// NOT DRIVABLE HERE (said in the audit report): the system document picker
// (the import is fed the same file through ImportScreen.pick), the share
// sheet, the StoreKit purchase sheet, the system review prompt, "Rate this
// app", a real midnight rollover.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:remcard/core/l10n.dart';
import 'package:remcard/main.dart' as app;
import 'package:remcard/tool/import_flow.dart';
import 'package:remcard/tool/models.dart';
import 'package:remcard/tool/store.dart';
import 'package:remcard/tool/ui/import_screen.dart';
import 'package:remcard/tool/ui/paywall_screen.dart';
import 'package:remcard/tool/ui/review_screen.dart';
import 'package:remcard/tool/ui/share_image.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');
final bool zh = lang == 'zh';
String tx(String zhText, String enText) => zh ? zhText : enText;

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<bool> waitFor(WidgetTester t, Finder f, {int seconds = 10}) async {
  for (var i = 0; i < seconds * 10; i++) {
    if (f.evaluate().isNotEmpty) return true;
    await t.pump(const Duration(milliseconds: 100));
  }
  return f.evaluate().isNotEmpty;
}

/// FSRS-5 first-review stability (default weights w0..w3) and the interval
/// at a target retention: I = S / F · (r^(1/decay) − 1), decay −0.5,
/// F = 19/81. Written here from the published formula, not from fsrs.dart.
const _s0 = {Rating.again: 0.40255, Rating.hard: 1.18385, Rating.good: 3.173, Rating.easy: 15.69105};
double _ivl(double s, double r) => s / (19 / 81) * (math.pow(r, -2) - 1);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Remcard: every feature does what it says', timeout: const Timeout(Duration(minutes: 30)), (t) async {
    await AppLanguage.set(lang);
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }
    final dir = await getTemporaryDirectory();
    final failures = <String>[];
    void check(bool ok, String what) {
      debugPrint('${ok ? 'PASS' : 'FAIL'} $what');
      if (!ok) failures.add(what);
    }

    NavigatorState nav() => t.state<NavigatorState>(find.byType(Navigator).first);
    int today() => epochDayOf(DateTime.now());
    Deck deckNamed(String n) => store.decks.firstWhere((d) => d.name == n);

    Future<void> tapText(String s, {bool last = false}) async {
      final f = last ? find.text(s).last : find.text(s).first;
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await settle(t, 800);
    }

    Future<void> type(String label, String value) async {
      final f = find.widgetWithText(TextField, label);
      await t.enterText(f.first, value);
      await settle(t, 300);
    }

    Future<void> back() async {
      await t.tap(find.byIcon(Icons.chevron_left).last);
      await settle(t, 900);
    }

    bool paywallOpen() => find.byType(PaywallScreen).evaluate().isNotEmpty;
    Future<void> closePaywall() async {
      if (!paywallOpen()) return;
      await t.tap(find.descendant(of: find.byType(PaywallScreen), matching: find.byIcon(Icons.close)).first);
      await settle(t, 1000);
    }

    void clearToasts() => t.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first).clearSnackBars();

    /// Reveal-and-grade until the session ends, always with [r].
    Future<int> finishSession(Rating r) async {
      var n = 0;
      for (var i = 0; i < 200; i++) {
        final grade = find.text(ratingLabel(r));
        final reveal = find.text(tx('显示答案', 'Reveal answer'));
        if (grade.evaluate().isNotEmpty) {
          await t.tap(grade.first);
          n++;
        } else if (reveal.evaluate().isNotEmpty) {
          await t.tap(reveal);
        } else {
          break;
        }
        await settle(t, 300);
      }
      await settle(t, 800);
      return n;
    }

    // ================================================================ R01
    check(store.decks.isEmpty, 'R01 fresh install has no decks');
    check(find.text(tx('用示例牌组试一轮', 'Try a sample deck')).evaluate().isNotEmpty &&
            find.text(tx('新建牌组', 'New deck')).evaluate().isNotEmpty &&
            find.text(tx('导入', 'Import')).evaluate().isNotEmpty,
        'R01 empty home offers sample / new deck / import');
    await binding.takeScreenshot('e2e-01-empty-home');

    // ================================================================ R02
    await tapText(tx('用示例牌组试一轮', 'Try a sample deck'));
    final sampleName = tx('示例 · 世界首都', 'Sample · World capitals');
    check(store.decks.length == 1 && store.decks.first.name == sampleName && store.decks.first.cards.length == 8,
        'R02 sample deck "$sampleName" with ${store.decks.isEmpty ? 0 : store.decks.first.cards.length} cards');
    check(store.decks.isNotEmpty && store.decks.first.dueCount(today()) == 8, 'R02 all 8 sample cards due today');
    check(find.text(tx('复习 8 张卡片', 'Review 8 cards')).evaluate().isNotEmpty, 'R02 home button "Review 8 cards"');
    await binding.takeScreenshot('e2e-02-home-sample');

    // ================================================================ R03
    await tapText(tx('新建牌组', 'Add a deck'));
    await tapText(tx('创建牌组', 'Create deck'), last: true);
    check(find.text(tx('给牌组起个名字', 'Add a name for the deck')).evaluate().isNotEmpty, 'R03 empty deck name refused');
    await type(tx('牌组名称', 'Deck name'), sampleName.toUpperCase());
    await tapText(tx('创建牌组', 'Create deck'), last: true);
    check(find.text(tx('已经有同名牌组了', 'A deck with this name already exists')).evaluate().isNotEmpty, 'R03 duplicate name refused (case-insensitive)');
    await binding.takeScreenshot('e2e-03-deck-name-error');
    final bio = tx('生物', 'Biology');
    await type(tx('牌组名称', 'Deck name'), bio);
    await tapText(tx('创建牌组', 'Create deck'), last: true);
    check(store.decks.length == 2 && store.decks.last.name == bio, 'R03 deck "$bio" created');

    // ================================================================ R04
    await tapText(tx('新建牌组', 'Add a deck'));
    check(paywallOpen(), 'R04 3rd deck on the free tier opens the paywall');
    check(store.decks.length == 2, 'R04 no 3rd deck was created');
    await binding.takeScreenshot('e2e-04-paywall');
    // R21: paywall content.
    check(find.text('Remcard Pro').evaluate().isNotEmpty && find.text(tx('解锁 Pro', 'Unlock Pro')).evaluate().isNotEmpty,
        'R21 paywall title and Unlock Pro');
    check(find.textContaining(RegExp(r'[\$¥€£]\s?\d')).evaluate().isNotEmpty, 'R21 paywall shows a price');
    check(find.text(tx('恢复购买', 'Restore purchases')).evaluate().isNotEmpty, 'R21 paywall has Restore purchases');
    await tapText(tx('使用条款', 'Terms of use'));
    check(find.textContaining('stdeula').evaluate().isNotEmpty, 'R21 Terms page shows the EULA');
    await back();
    await tapText(tx('隐私政策', 'Privacy policy'));
    check(find.byType(SelectableText).evaluate().isNotEmpty, 'R21 paywall privacy page opens');
    await back();
    await closePaywall();

    // ================================================================ R05
    await tapText(bio);
    check(find.textContaining(tx('这个牌组还是空的', 'This deck is empty')).evaluate().isNotEmpty, 'R05 empty deck explains what to do');
    await tapText(tx('加卡片', 'Add card'));
    await tapText(tx('保存卡片', 'Save card'));
    check(find.text(tx('这一面不能为空', 'This side can’t be empty')).evaluate().length == 2, 'R05 empty front and back refused');
    final cardsIn = [
      (tx('线粒体', 'Mitochondrion'), tx('细胞的能量工厂', 'Powerhouse of the cell')),
      (tx('核糖体', 'Ribosome'), tx('合成蛋白质', 'Builds proteins')),
      (tx('细胞核', 'Nucleus'), tx('储存 DNA', 'Holds the DNA')),
    ];
    for (final (f, b) in cardsIn) {
      await type(tx('正面', 'Front'), f);
      await type(tx('背面', 'Back'), b);
      await tapText(tx('保存卡片', 'Save card'));
      await settle(t, 400);
    }
    final editors = find.byType(TextField);
    check(editors.evaluate().length >= 2 && t.widget<TextField>(editors.at(0)).controller!.text.isEmpty,
        'R05 editor stays open and empty for the next card');
    check(find.textContaining(tx('已保存在本机 · 这次加了 3 张', 'Saved on this device · 3 added')).evaluate().isNotEmpty,
        'R05 editor confirms "Saved on this device · 3 added"');
    await binding.takeScreenshot('e2e-05-card-editor');
    await back();
    final bioDeck = deckNamed(bio);
    check(bioDeck.cards.length == 3 && bioDeck.cards.every((c) => c.isNew && c.dueDay == today()),
        'R05 3 new cards due today: ${bioDeck.cards.map((c) => c.front).join(', ')}');
    check(find.text(tx('今天 3 张到期', '3 due today')).evaluate().isNotEmpty, 'R05 deck badge "3 due today"');

    // ================================================================ R06
    final ribo = bioDeck.cards[1];
    final riboDue = ribo.dueDay;
    await tapText(cardsIn[1].$1);
    check(find.text(tx('编辑卡片', 'Edit card')).evaluate().isNotEmpty, 'R06 tapping a card opens the editor');
    final newBack = tx('由氨基酸合成蛋白质', 'Builds proteins from amino acids');
    await type(tx('背面', 'Back'), newBack);
    await tapText(tx('保存卡片', 'Save card'));
    check(ribo.back == newBack && ribo.dueDay == riboDue && ribo.isNew, 'R06 back text changed, schedule unchanged');
    check(find.text(newBack).evaluate().isNotEmpty, 'R06 deck list shows the new text');

    // ================================================================ R07
    final nucleus = bioDeck.cards[2];
    await t.tap(find.byTooltip(tx('卡片操作', 'Card actions')).at(2));
    await settle(t, 800);
    await tapText(tx('删除', 'Delete'), last: true);
    check(!bioDeck.cards.contains(nucleus), 'R07 card deleted');
    check(await waitFor(t, find.text(tx('撤销', 'Undo')), seconds: 3), 'R07 Undo offered');
    await binding.takeScreenshot('e2e-07-undo');
    await t.tap(find.text(tx('撤销', 'Undo')));
    await settle(t, 800);
    check(bioDeck.cards.length == 3 && bioDeck.cards.indexOf(nucleus) == 2, 'R07 Undo puts the card back in place');
    await t.tap(find.byTooltip(tx('卡片操作', 'Card actions')).at(2));
    await settle(t, 800);
    await tapText(tx('删除', 'Delete'), last: true);
    await settle(t, 6000);
    check(bioDeck.cards.length == 2, 'R07 deleted for good without Undo');
    check(find.byType(SnackBar).evaluate().isEmpty, 'R07 the Undo toast goes away on its own');
    clearToasts();
    await settle(t, 500);

    // ================================================================ R08
    await tapText(tx('搜索卡片', 'Search cards'));
    await t.enterText(find.byType(TextField).first, zh ? '蛋白' : 'protein');
    await settle(t, 600);
    check(find.text(cardsIn[1].$1).evaluate().isNotEmpty && find.text(cardsIn[0].$1).evaluate().isEmpty,
        'R08 search on the back finds only "${cardsIn[1].$1}"');
    await t.enterText(find.byType(TextField).first, 'zzz');
    await settle(t, 600);
    check(find.text(tx('没有匹配「zzz」的卡片。', 'No cards match “zzz”.')).evaluate().isNotEmpty, 'R08 no-match message');
    await tapText(tx('关闭', 'Close'));

    // ================================================================ R09
    await tapText(tx('开始复习', 'Start review'));
    final mito = bioDeck.cards[0];
    check(find.text(mito.front).evaluate().isNotEmpty && find.text(tx('轻点卡片看答案', 'Tap the card to reveal')).evaluate().isNotEmpty,
        'R09 first card shows its front only');
    await binding.takeScreenshot('e2e-09-question');
    await t.tap(find.text(mito.front));
    await settle(t, 800);
    check(find.text(mito.back).evaluate().isNotEmpty, 'R09 tapping the card reveals the answer');
    final d0 = today();
    final hardExp = _ivl(_s0[Rating.hard]!, 0.9).round();
    final goodExp = _ivl(_s0[Rating.good]!, 0.9);
    final easyExp = _ivl(_s0[Rating.easy]!, 0.9);
    final goodShown = mito.previewInterval(Rating.good, d0, store.scheduler);
    final easyShown = mito.previewInterval(Rating.easy, d0, store.scheduler);
    final hardShown = mito.previewInterval(Rating.hard, d0, store.scheduler);
    check(hardShown == hardExp, 'R09 Hard on a new card = $hardShown d (independent ${_ivl(_s0[Rating.hard]!, 0.9).toStringAsFixed(2)})');
    check((goodShown - goodExp).abs() <= goodExp * 0.15 + 0.5, 'R09 Good = $goodShown d (independent ${goodExp.toStringAsFixed(2)} ± fuzz)');
    check((easyShown - easyExp).abs() <= easyExp * 0.10 + 0.5, 'R09 Easy = $easyShown d (independent ${easyExp.toStringAsFixed(2)} ± fuzz)');
    for (final (r, d) in [(Rating.hard, hardShown), (Rating.good, goodShown), (Rating.easy, easyShown)]) {
      check(find.text(intervalLabel(d)).evaluate().isNotEmpty, 'R09 ${r.name} button shows "${intervalLabel(d)}"');
    }
    check(find.text(tx('本轮再来', 'this session')).evaluate().isNotEmpty, 'R09 Again button says "this session"');
    await binding.takeScreenshot('e2e-09-answer');
    await tapText(ratingLabel(Rating.again));
    // Second card: reveal with the button, grade Good.
    final riboCard = bioDeck.cards[1];
    check(find.text(riboCard.front).evaluate().isNotEmpty, 'R09 next card is "${riboCard.front}"');
    await tapText(tx('显示答案', 'Reveal answer'));
    final riboGood = riboCard.previewInterval(Rating.good, d0, store.scheduler);
    await tapText(ratingLabel(Rating.good));
    check(riboCard.dueDay - d0 == riboGood && riboCard.lastReviewDay == d0, 'R09 Good assigned exactly the shown ${intervalLabel(riboGood)}');
    // The lapsed card comes back this session.
    check(find.text(tx('再试一次', 'One more try')).evaluate().isNotEmpty && find.text(mito.front).evaluate().isNotEmpty,
        'R09 "Again" card comes back: "One more try"');
    await binding.takeScreenshot('e2e-09-again');
    await tapText(tx('显示答案', 'Reveal answer'));
    final mitoRelearn = mito.previewRelearnInterval(Rating.good, d0, store.scheduler);
    await tapText(ratingLabel(Rating.good));
    check(mito.dueDay - d0 == mitoRelearn && mitoRelearn >= 1 && mitoRelearn <= 3,
        'R09 relearned card due in ${intervalLabel(mitoRelearn)} (expect within days)');

    // ================================================================ R10
    check(find.text(tx('复习完成', 'Review complete')).evaluate().isNotEmpty, 'R10 summary screen');
    Finder statRow(String k) => find.ancestor(of: find.text(k), matching: find.byType(Row)).first;
    String statValue(String k) {
      final texts = find.descendant(of: statRow(k), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').toList();
      return texts.isEmpty ? '' : texts.last;
    }
    final tomorrowCount = store.decks.fold<int>(0, (s, d) => s + d.cards.where((c) => c.dueDay == d0 + 1).length);
    check(statValue(tx('复习卡片', 'Cards reviewed')) == '2', 'R10 cards reviewed = ${statValue(tx('复习卡片', 'Cards reviewed'))} (expect 2)');
    check(statValue(tx('答错后重学', 'Relearned after a miss')) == tx('1 张', '1 card'), 'R10 relearned = ${statValue(tx('答错后重学', 'Relearned after a miss'))} (expect 1)');
    check(statValue(tx('明天到期', 'Due tomorrow')) == tx('$tomorrowCount 张', '$tomorrowCount ${tomorrowCount == 1 ? 'card' : 'cards'}'),
        'R10 due tomorrow = ${statValue(tx('明天到期', 'Due tomorrow'))} (independent count $tomorrowCount)');
    await binding.takeScreenshot('e2e-10-done');
    {
      // The image the Share buttons hand to the share sheet.
      final f = await renderSessionImage(reviewed: 2, spent: const Duration(minutes: 1, seconds: 5), when: DateTime.now());
      final codec = await ui.instantiateImageCodec(await f.readAsBytes());
      final frame = await codec.getNextFrame();
      final im = frame.image;
      final raw = (await im.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final first = raw.getUint32(0);
      var differs = 0;
      for (var i = 0; i < raw.lengthInBytes; i += 4 * 997) {
        if (raw.getUint32(i) != first) differs++;
      }
      check(im.width == 1080 && im.height == 1350 && differs > 20, 'R10 share image ${im.width}x${im.height}, not blank ($differs samples differ)');
    }
    await tapText(tx('回到牌组', 'Back to decks'));
    check(find.text(tx('今天没有到期', 'Nothing due today')).evaluate().isNotEmpty, 'R10 deck now says "Nothing due today"');
    check(find.text(tx('明天', 'Tomorrow')).evaluate().isNotEmpty || mitoRelearn != 1, 'R10 the relearned card shows "Tomorrow"');
    await binding.takeScreenshot('e2e-10-deck-after');
    await back();

    // ================================================================ R11
    check(find.text(tx('复习 8 张卡片', 'Review 8 cards')).evaluate().isNotEmpty, 'R11 home still has the 8 sample cards due');
    await tapText(tx('复习 8 张卡片', 'Review 8 cards'));
    final graded = await finishSession(Rating.good);
    check(graded == 8, 'R11 review across decks graded $graded cards (expect 8)');
    check(find.text(tx('复习完成', 'Review complete')).evaluate().isNotEmpty, 'R11 summary after the home review');
    await tapText(tx('回到牌组', 'Back to decks'));
    check(find.text(tx('今天都复习完了', 'All caught up today')).evaluate().isNotEmpty, 'R11 home says "All caught up today"');
    check(store.decks.every((d) => d.dueCount(today()) == 0), 'R11 nothing due in the store');
    await binding.takeScreenshot('e2e-11-caught-up');

    // ================================================================ R12
    // Synthetic day change: move every schedule one day into the past, which
    // is what the calendar does overnight.
    for (final d in store.decks) {
      for (final c in d.cards) {
        c.dueDay -= 1;
        if (c.lastReviewDay != null) c.lastReviewDay = c.lastReviewDay! - 1;
      }
    }
    store.renameDeck(store.decks.first, store.decks.first.name); // save + notify
    await settle(t, 1200);
    final dueNext = store.decks.fold<int>(0, (s, d) => s + d.dueCount(today()));
    check(dueNext == tomorrowCount && dueNext >= 1, 'R12 next day: $dueNext due (the $tomorrowCount that were due tomorrow)');
    check(find.text(tx('复习 $dueNext 张卡片', 'Review $dueNext ${dueNext == 1 ? 'card' : 'cards'}')).evaluate().isNotEmpty,
        'R12 home offers "Review $dueNext"');
    await binding.takeScreenshot('e2e-12-next-day');

    // ================================================================ R13
    await t.tap(find.byTooltip(tx('更多', 'More')).first);
    await settle(t, 800);
    await tapText(tx('设置', 'Settings'), last: true);
    await binding.takeScreenshot('e2e-21-settings');
    final slider = find.byType(Slider);
    await t.ensureVisible(slider);
    await t.drag(slider, const Offset(-600, 0));
    await settle(t, 1000);
    check((store.desiredRetention - 0.80).abs() < 0.001 && find.text('80%').evaluate().isNotEmpty,
        'R13 target retention slider at ${(store.desiredRetention * 100).round()}%');
    await back();
    await tapText(bio);
    await tapText(tx('加卡片', 'Add card'));
    await type(tx('正面', 'Front'), tx('高尔基体', 'Golgi apparatus'));
    await type(tx('背面', 'Back'), tx('加工和包装蛋白质', 'Packages proteins'));
    await tapText(tx('保存卡片', 'Save card'));
    await back();
    final golgi = bioDeck.cards.last;
    final good80 = golgi.previewInterval(Rating.good, today(), store.scheduler);
    final good80Exp = _ivl(_s0[Rating.good]!, 0.80);
    check((good80 - good80Exp).abs() <= good80Exp * 0.15 + 0.5 && good80 > goodShown,
        'R13 at 80 % a new card\'s Good = $good80 d (independent ${good80Exp.toStringAsFixed(2)}; was $goodShown d at 90 %)');
    await tapText(tx('开始复习', 'Start review'));
    // Due cards of this deck: the relearned one (if due) plus the new card.
    for (var i = 0; i < 4 && find.text(golgi.front).evaluate().isEmpty; i++) {
      await tapText(tx('显示答案', 'Reveal answer'));
      await tapText(ratingLabel(Rating.good));
    }
    await tapText(tx('显示答案', 'Reveal answer'));
    check(find.text(intervalLabel(good80)).evaluate().isNotEmpty, 'R13 Good button shows ${intervalLabel(good80)} at 80 %');
    await binding.takeScreenshot('e2e-13-retention-80');
    await tapText(ratingLabel(Rating.good));
    check(golgi.dueDay - today() == good80, 'R13 Good assigned ${intervalLabel(good80)}');
    await finishSession(Rating.good);
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1500);
    {
      final reread = RemcardStore();
      await reread.load();
      check((reread.desiredRetention - 0.80).abs() < 0.001, 'R13 80 % persists across a restart');
    }
    store.setDesiredRetention(0.9);
    await settle(t, 600);

    // ================================================================ R14
    // Free and at the 2-deck limit: a CSV import merges into a chosen deck.
    final csv = File('${dir.path}/Spanish basics.csv');
    await csv.writeAsString('hola,hello\nadiós,goodbye\n"gracias, amigo","thanks, friend"\n,missing front\n');
    nav().push(MaterialPageRoute(builder: (_) => ImportScreen(store: store, pick: () => parseImportFile(csv.path, 'Spanish basics.csv'))));
    await settle(t, 1500);
    await tapText('CSV / TSV');
    await settle(t, 1500);
    check(find.textContaining(tx('3 张可导入 · 跳过 1 行', '3 cards ready · 1 skipped')).evaluate().isNotEmpty, 'R14 preview: 3 ready, 1 skipped');
    check(find.text('gracias, amigo').evaluate().isNotEmpty, 'R14 quoted comma kept inside the field');
    check(find.text(tx('合并到', 'Merge into')).evaluate().isNotEmpty, 'R14 at the free limit the import offers a merge');
    await binding.takeScreenshot('e2e-14-import-preview');
    await tapText(bio, last: true);
    final bioBefore = bioDeck.cards.length;
    await tapText(tx('导入到「$bio」', 'Import into $bio'));
    check(bioDeck.cards.length == bioBefore + 3 && bioDeck.cards.any((c) => c.front == 'adiós' && c.back == 'goodbye'),
        'R14 3 cards merged into "$bio" (${bioDeck.cards.length})');
    check(store.decks.length == 2, 'R14 no 3rd deck on the free tier');
    check(find.text(bio).evaluate().isNotEmpty && find.text('hola').evaluate().isNotEmpty, 'R14 lands on the deck with the imported cards');
    await binding.takeScreenshot('e2e-14-imported');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1000);
    nav().push(MaterialPageRoute(builder: (_) => ImportScreen(store: store, pick: () => parseImportFile(csv.path, 'Spanish basics.csv'))));
    await settle(t, 1500);
    await tapText('CSV / TSV');
    await settle(t, 1500);
    await tapText(tx('用 Pro 新建牌组', 'Create new deck with Pro'));
    check(paywallOpen(), 'R14 "Create new deck with Pro" opens the paywall');
    await closePaywall();
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1000);

    // ================================================================ R15
    final bad = File('${dir.path}/notes.txt');
    await bad.writeAsString('just one column\nanother line\n');
    nav().push(MaterialPageRoute(builder: (_) => ImportScreen(store: store, pick: () => parseImportFile(bad.path, 'notes.txt'))));
    await settle(t, 1500);
    await tapText('CSV / TSV');
    await settle(t, 1500);
    check(find.textContaining(tx('没有读到任何卡片', 'No cards were found')).evaluate().isNotEmpty, 'R15 a file without two columns says why');
    await binding.takeScreenshot('e2e-15-import-error');
    nav().pop();
    await settle(t, 800);
    final fake = File('${dir.path}/broken.apkg');
    await fake.writeAsBytes(List<int>.generate(4096, (i) => (i * 37) % 251));
    nav().push(MaterialPageRoute(builder: (_) => ImportScreen(store: store, pick: () => parseImportFile(fake.path, 'broken.apkg'))));
    await settle(t, 1500);
    await tapText('Anki .apkg');
    await settle(t, 2000);
    check(find.textContaining(tx('不是一个有效的 Anki 牌组包', 'not a valid Anki deck package')).evaluate().isNotEmpty, 'R15 a broken .apkg says so');
    nav().pop();
    await settle(t, 800);

    // ================================================================ R21 (free part)
    await t.tap(find.byTooltip(tx('更多', 'More')).first);
    await settle(t, 800);
    await tapText(tx('设置', 'Settings'), last: true);
    await tapText(tx('了解 Pro', 'Explore Pro'));
    check(paywallOpen(), 'R21 Settings "Explore Pro" opens the paywall');
    await closePaywall();
    await tapText(tx('间隔重复原理', 'How spaced repetition works'));
    check(find.textContaining('FSRS').evaluate().isNotEmpty, 'R21 "How spaced repetition works" explains FSRS');
    await back();
    await tapText(tx('隐私政策', 'Privacy policy'));
    check(find.byType(SelectableText).evaluate().isNotEmpty, 'R21 privacy policy opens');
    await back();
    await tapText(tx('关于', 'About'));
    check(find.byType(SelectableText).evaluate().isNotEmpty, 'R21 About opens');
    await back();
    clearToasts();
    await settle(t, 500);
    await tapText(tx('恢复购买', 'Restore purchases'));
    check(await waitFor(t, find.byType(SnackBar), seconds: 8), 'R21 Restore purchases gives visible feedback');
    await settle(t, 6500);
    await binding.takeScreenshot('e2e-21-restore');
    clearToasts();

    // ================================================================ R16
    // Synthetic unlock: PurchaseService.onUnlocked calls exactly this.
    store.unlockPro();
    await settle(t, 1000);
    check(find.textContaining(tx('已解锁', 'Unlocked')).evaluate().isNotEmpty, 'R16 Settings Pro card says unlocked');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1000);
    await tapText(tx('新建牌组', 'Add a deck'));
    check(!paywallOpen(), 'R16 Pro: a 3rd deck is allowed');
    final spanish = tx('西班牙语', 'Spanish');
    await type(tx('牌组名称', 'Deck name'), spanish);
    await tapText(tx('创建牌组', 'Create deck'), last: true);
    check(store.decks.length == 3 && store.decks.last.name == spanish, 'R16 3rd deck "$spanish" created');

    // ================================================================ R17
    {
      final dbPath = '${dir.path}/collection.anki2';
      final dbFile = File(dbPath);
      if (dbFile.existsSync()) dbFile.deleteSync();
      final db = sqlite3.open(dbPath);
      db.execute('CREATE TABLE notes (id INTEGER PRIMARY KEY, flds TEXT)');
      db.execute('CREATE TABLE col (id INTEGER PRIMARY KEY, decks TEXT)');
      db.execute('INSERT INTO col (decks) VALUES (?)', [
        jsonEncode({
          '1': {'name': 'Default'},
          '1700000000': {'name': 'Japanese::Kana'},
        })
      ]);
      for (final f in [
        ['<b>あ</b>', 'a'],
        ['か', 'ka&nbsp;(sound)'],
        ['{{c1::Tokyo}} is the capital of Japan', ''],
      ]) {
        db.execute('INSERT INTO notes (flds) VALUES (?)', [f.join('\x1f')]);
      }
      db.dispose();
      final bytes = await dbFile.readAsBytes();
      final archive = Archive()..addFile(ArchiveFile.bytes('collection.anki2', bytes));
      final zip = ZipEncoder().encode(archive);
      final apkg = File('${dir.path}/kana_deck.apkg');
      await apkg.writeAsBytes(zip);
      nav().push(MaterialPageRoute(builder: (_) => ImportScreen(store: store, pick: () => parseImportFile(apkg.path, 'kana_deck.apkg'))));
      await settle(t, 1500);
      await tapText('Anki .apkg');
      await settle(t, 2500);
      check(find.textContaining(tx('3 张可导入', '3 cards ready')).evaluate().isNotEmpty && find.textContaining('Anki').evaluate().isNotEmpty,
          'R17 .apkg preview: 3 cards, Anki');
      final nameField = find.widgetWithText(TextField, tx('牌组名称', 'Deck name'));
      check(nameField.evaluate().isNotEmpty && t.widget<TextField>(nameField.first).controller!.text == 'Kana',
          'R17 deck name taken from the collection ("Kana")');
      await binding.takeScreenshot('e2e-17-apkg-preview');
      await tapText(tx('导入 3 张卡片', 'Import 3 cards'));
      final kana = store.decks.where((d) => d.name == 'Kana').toList();
      check(kana.length == 1 && kana.first.cards.length == 3, 'R17 deck "Kana" with 3 cards');
      if (kana.isNotEmpty) {
        final cs = kana.first.cards;
        check(cs.any((c) => c.front == 'あ' && c.back == 'a'), 'R17 HTML stripped from the front');
        check(cs.any((c) => c.front.contains('[') && c.front.contains('is the capital of Japan') && c.back.contains('Tokyo')),
            'R17 cloze note: "${cs.last.front}" / "${cs.last.back}"');
      }
      nav().popUntil((r) => r.isFirst);
      await settle(t, 1000);
    }

    // ================================================================ R18
    for (var i = 1; i <= 10; i++) {
      store.addDeck('Extra deck $i'); // synthetic: many decks for the scroll check
    }
    await settle(t, 800);
    clearToasts(); // the "Imported 3 cards" toast floats over the home links for 4 s
    await settle(t, 600);
    await tapText(tx('管理牌组', 'Manage decks'), last: true);
    final lastDeck = find.text('Extra deck 10');
    await t.ensureVisible(lastDeck);
    await settle(t, 500);
    check(lastDeck.evaluate().isNotEmpty && t.getRect(lastDeck).bottom < t.getSize(find.byType(MaterialApp)).height,
        'R18 the manage sheet scrolls to the last of ${store.decks.length} decks');
    await binding.takeScreenshot('e2e-18-manage');
    final row = find.ancestor(of: lastDeck, matching: find.byType(Row)).first;
    await t.tap(find.descendant(of: row, matching: find.byIcon(Icons.edit_outlined)));
    await settle(t, 1000);
    await type(tx('牌组名称', 'Deck name'), 'Extra deck ten');
    await tapText(tx('保存', 'Save'), last: true);
    check(store.decks.any((d) => d.name == 'Extra deck ten') && !store.decks.any((d) => d.name == 'Extra deck 10'), 'R18 rename from the manage sheet');
    final row2 = find.ancestor(of: find.text('Extra deck ten'), matching: find.byType(Row)).first;
    await t.ensureVisible(row2);
    await t.tap(find.descendant(of: row2, matching: find.byIcon(Icons.delete_outline)));
    await settle(t, 1000);
    check(find.text(tx('删除 0 张卡片', 'Delete 0 cards')).evaluate().isNotEmpty, 'R18 delete confirms with the card count');
    await tapText(tx('删除 0 张卡片', 'Delete 0 cards'));
    check(!store.decks.any((d) => d.name == 'Extra deck ten'), 'R18 deck deleted');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1000);
    for (final d in store.decks.where((d) => d.name.startsWith('Extra deck')).toList()) {
      store.deleteDeck(d);
    }
    await settle(t, 800);

    // ================================================================ R19
    await tapText(spanish);
    await tapText(tx('重命名牌组', 'Rename deck'));
    final espanol = tx('西语', 'Español');
    await type(tx('牌组名称', 'Deck name'), espanol);
    await tapText(tx('保存', 'Save'), last: true);
    check(store.decks.any((d) => d.name == espanol) && find.text(espanol).evaluate().isNotEmpty, 'R19 deck renamed to "$espanol"');
    await tapText(tx('删除牌组', 'Delete deck'));
    await tapText(tx('删除 0 张卡片', 'Delete 0 cards'));
    check(!store.decks.any((d) => d.name == espanol), 'R19 deck deleted');
    check(find.text(tx('今天的复习', 'Today’s review')).evaluate().isNotEmpty, 'R19 deleting the open deck returns home');

    // ================================================================ R20
    await settle(t, 1500);
    {
      final reread = RemcardStore();
      await reread.load();
      var same = reread.decks.length == store.decks.length && reread.pro == store.pro;
      for (var i = 0; same && i < store.decks.length; i++) {
        final a = store.decks[i], b = reread.decks[i];
        same = a.name == b.name && a.cards.length == b.cards.length;
        for (var j = 0; same && j < a.cards.length; j++) {
          final x = a.cards[j], y = b.cards[j];
          same = x.front == y.front && x.back == y.back && x.dueDay == y.dueDay && (x.stability - y.stability).abs() < 1e-9 &&
              x.lastReviewDay == y.lastReviewDay;
        }
      }
      check(same, 'R20 a fresh store read from disk has the same ${reread.decks.length} decks, cards and schedules');
    }

    // ================================================================ R22
    binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await settle(t, 1500);
    await binding.takeScreenshot('e2e-22-dark-home');
    const kanaName = 'Kana';
    if (find.text(kanaName).evaluate().isNotEmpty) {
      await tapText(kanaName);
      await tapText(tx('开始复习', 'Start review'));
      await tapText(tx('显示答案', 'Reveal answer'));
      await binding.takeScreenshot('e2e-22-dark-review');
      await finishSession(Rating.easy);
      await binding.takeScreenshot('e2e-22-dark-done');
      nav().popUntil((r) => r.isFirst);
      await settle(t, 1000);
    }
    binding.platformDispatcher.clearPlatformBrightnessTestValue();
    await settle(t, 1000);

    // ================================================================ R23
    await t.tap(find.byTooltip(tx('更多', 'More')).first);
    await settle(t, 800);
    await tapText(tx('设置', 'Settings'), last: true);
    await tapText(tx('语言', 'Language'));
    await tapText(zh ? 'English' : '中文', last: true);
    await settle(t, 2000);
    check(find.text(zh ? 'Today’s review' : '今天的复习').evaluate().isNotEmpty, 'R23 the whole app switched language at once');
    await binding.takeScreenshot('e2e-23-language');
    await t.tap(find.byTooltip(zh ? 'More' : '更多').first);
    await settle(t, 800);
    await tapText(zh ? 'Settings' : '设置', last: true);
    await tapText(zh ? 'Language' : '语言');
    await tapText(zh ? '中文' : 'English', last: true);
    await settle(t, 2000);
    check(find.text(tx('今天的复习', 'Today’s review')).evaluate().isNotEmpty, 'R23 and back');

    debugPrint('E2E SUMMARY: ${failures.isEmpty ? 'ALL PASS' : 'FAILED ${failures.length}: ${failures.join(' | ')}'}');
    expect(failures, isEmpty);
  });
}
