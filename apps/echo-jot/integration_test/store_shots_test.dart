// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Demo notes, then home and a note.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:echo_jot/core/l10n.dart';
import 'package:echo_jot/main.dart' as app;
import 'package:echo_jot/tool/dictation_engine.dart';
import 'package:echo_jot/tool/note.dart';
import 'package:echo_jot/tool/ui/paywall_screen.dart';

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
    // zh: the simulator has no Chinese offline speech pack, so the shots use
    // the bundled Whisper engine (what a user without the pack would pick).
    if (lang == 'zh') await DictationEnginePref.set(DictationEngine.whisper);
    app.main();
    await settle(t, 3000);
    NoteStore? store;
    for (var i = 0; i < 60 && store == null; i++) {
      store = app.tool.storeOrNull;
      await settle(t, 200);
    }
    final zh = lang == 'zh';
    // A run per language on the same simulator: start from an empty list.
    for (final n in [...store!.notes]) {
      await store.remove(n);
    }
    final now = DateTime.now();
    final notes = zh
        ? [
            ('给周五的评审留一页。从花园入口讲起，先说访客怎么找到它，再谈材料和排水。下午的光从西窗进来，阅读长椅就放在那里。', 134, 1),
            ('河那一章的结尾。最后一章应该回到河边，给读者留一点空间，让他们自己找到结局。', 48, 26),
            ('周末要带的东西。给妈妈的相册，还有书房那盏小台灯。', 66, 28),
            ('读书笔记。习惯靠的不是意志力，是环境。想多读书，就把书放在枕头边，把手机放到客厅充电。', 41, 75),
          ]
        : [
            ('Leave a page for Friday’s review. Start with the garden entrance. Explain how visitors find it before talking about materials and drainage. The afternoon light comes through the west windows. Let’s keep the reading benches there, and move the shelves back from the glass.', 134, 1),
            ('An ending for the river chapter. The final chapter should return to the river. Leave a little space for the reader to find their own ending.', 48, 26),
            ('Things to bring this weekend. Take the photo album for Mum, and the little reading lamp from the study.', 66, 28),
            ('A note on habits. They come from environment, not willpower. Keep the book on the pillow and charge the phone in the kitchen.', 41, 75),
          ];
    for (final n in notes.reversed) {
      await store.add(Note(
        id: 'demo-${n.$3}',
        createdAt: now.subtract(Duration(hours: n.$3)),
        durationMs: n.$2 * 1000,
        text: n.$1,
        language: zh ? 'zh-CN' : 'en-US',
      ));
    }
    await settle(t, 2000);
    await binding.takeScreenshot('01-home');

    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    await t.tap(find.textContaining(zh ? '给周五的评审' : 'Leave a page').first);
    await settle(t, 2000);
    await binding.takeScreenshot('03-note');
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.keyboard_arrow_down).first);
    await settle(t);
    await binding.takeScreenshot('04-engine');
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.more_horiz));
    await settle(t);
    await binding.takeScreenshot('06-settings');

    await t.tap(find.text(zh ? '离线听写是怎么做到的' : 'How offline dictation works'));
    await settle(t);
    await binding.takeScreenshot('08-how');
    nav.pop();
    await settle(t);
    nav.pop();
    await settle(t);

    // Pro was unlocked for the demo; show the paywall directly.
    await t.tap(find.byIcon(Icons.more_horiz));
    await settle(t);
    nav.push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
    await settle(t);
    await binding.takeScreenshot('07-paywall');
  });
}
