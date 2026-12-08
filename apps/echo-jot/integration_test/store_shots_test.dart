// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Demo notes, then home and a note.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:echo_jot/core/l10n.dart';
import 'package:echo_jot/main.dart' as app;
import 'package:echo_jot/tool/note.dart';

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
    NoteStore? store;
    for (var i = 0; i < 60 && store == null; i++) {
      store = app.tool.storeOrNull;
      await settle(t, 200);
    }
    await store!.unlockPro();
    final zh = lang == 'zh';
    final now = DateTime.now();
    final notes = zh
        ? [
            ('周会要点：新版本下周三提测，安卓那边还差两个崩溃要修。小王负责回归测试，周五前把测试报告发群里。另外记得订下个月去深圳的机票。', 54, 2),
            ('灵感：做一个只给爬山的人用的天气小工具，只看山顶风速和体感温度，不要那么多花哨的东西。', 21, 26),
            ('超市清单：鸡蛋、牛奶、全麦面包、两斤西红柿、洗衣液，还有给猫买的冻干。', 12, 50),
            ('读书笔记：习惯不是靠意志力，而是靠环境。想多读书，就把书放在枕头边，把手机放到客厅充电。', 33, 75),
          ]
        : [
            ('Standup notes: the new build goes to QA next Wednesday. Two Android crashes still open. Priya owns the regression pass and posts the report by Friday. Also book flights to Denver for the offsite.', 58, 2),
            ('Idea for the podcast intro — start with the sound of the train, then the question nobody in town wants to answer.', 19, 27),
            ('Grocery run: eggs, oat milk, sourdough, two pounds of tomatoes, detergent, and the freeze-dried treats for the cat.', 13, 49),
            ('Book note: habits come from environment, not willpower. Keep the book on the pillow, charge the phone in the kitchen.', 31, 74),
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

    await t.tap(find.textContaining(zh ? '周会要点' : 'Standup notes').first);
    await settle(t, 2000);
    await binding.takeScreenshot('02-note');
  });
}
