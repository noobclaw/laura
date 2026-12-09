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
    // Demo days in the screenshot language: (trip, trip note, exam, birthday, new home).
    const demo = <String, List<String>>{
      'en': ['Iceland trip', 'Flight at 10:20. Pick up the rental car after landing in Keflavík.', 'Design exam', 'Mum’s birthday', 'Moved into our home'],
      'zh': ['冰岛之旅', '10:20 的航班，落地凯夫拉维克后取车。', '设计考试', '妈妈的生日', '搬进新家'],
      'zht': ['冰島之旅', '10:20 的班機，降落凱夫拉維克後取車。', '設計考試', '媽媽的生日', '搬進新家'],
      'ja': ['アイスランド旅行', '10:20 の便。ケプラヴィークに着いたらレンタカーを受け取る。', 'デザインの試験', '母の誕生日', '新居に引っ越した日'],
      'ko': ['아이슬란드 여행', '10:20 비행기. 케플라비크에 내리면 렌터카 받기.', '디자인 시험', '엄마 생신', '새집으로 이사한 날'],
      'de': ['Island-Reise', 'Flug um 10:20. Nach der Landung in Keflavík den Mietwagen abholen.', 'Designprüfung', 'Mamas Geburtstag', 'Einzug ins neue Zuhause'],
      'fr': ['Voyage en Islande', 'Vol à 10 h 20. Récupérer la voiture de location à Keflavík.', 'Examen de design', 'Anniversaire de maman', 'Emménagement'],
      'es': ['Viaje a Islandia', 'Vuelo a las 10:20. Recoger el coche de alquiler al aterrizar en Keflavík.', 'Examen de diseño', 'Cumpleaños de mamá', 'Mudanza a casa nueva'],
      'pt': ['Viagem à Islândia', 'Voo às 10:20. Retirar o carro alugado ao pousar em Keflavík.', 'Prova de design', 'Aniversário da mãe', 'Mudança para a casa nova'],
      'it': ['Viaggio in Islanda', 'Volo alle 10:20. Ritirare l’auto a noleggio all’arrivo a Keflavík.', 'Esame di design', 'Compleanno della mamma', 'Trasloco nella casa nuova'],
    };
    final d = demo[lang] ?? demo['en']!;
    // A run per language on the same simulator: start from an empty list.
    store.events.clear();
    final bday = inDays(35);
    final first = d[0];
    store.add(title: first, date: inDays(23), emoji: '✈️', colorValue: 0xFFE7625F, pinned: true, note: d[1]);
    store.add(title: d[2], date: inDays(10), emoji: '🎓', colorValue: 0xFFBE9A32);
    store.add(title: d[3], date: DateTime(bday.year - 30, bday.month, bday.day), emoji: '🎂', colorValue: 0xFF6E88A5, yearlyRepeat: true);
    store.add(title: d[4], date: inDays(-47), emoji: '🏠', colorValue: 0xFF8A8173);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    await settle(t, 2000);
    await binding.takeScreenshot('01-home');

    await t.tap(find.textContaining(first, findRichText: true).first);
    await settle(t, 2000);
    await binding.takeScreenshot('02-detail');

    await t.tap(find.text(tr(zh: '编辑', en: 'Edit day', zht: '編輯', ja: '編集', ko: '편집', de: 'Bearbeiten', fr: 'Modifier', es: 'Editar', pt: 'Editar', it: 'Modifica')));
    await settle(t);
    await binding.takeScreenshot('03-edit');
    nav.pop();
    await settle(t);

    await t.tap(find.text(tr(zh: '分享这一天', en: 'Share this day', zht: '分享這一天', ja: 'この日を共有', ko: '이 날 공유하기', de: 'Diesen Tag teilen', fr: 'Partager ce jour', es: 'Compartir este día', pt: 'Compartilhar este dia', it: 'Condividi questo giorno')).last);
    await settle(t);
    await binding.takeScreenshot('05-share');
    nav.pop();
    await settle(t);
    nav.pop();
    await settle(t);

    await t.tap(find.text(tr(zh: '桌面小组件', en: 'Home-screen widgets', zht: '桌面小工具', ja: 'ホーム画面ウィジェット', ko: '홈 화면 위젯', de: 'Home-Bildschirm-Widgets', fr: 'Widgets d’écran d’accueil', es: 'Widgets de inicio', pt: 'Widgets da tela inicial', it: 'Widget della schermata Home')));
    await settle(t);
    await binding.takeScreenshot('04-widgets');
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.more_horiz));
    await settle(t);
    await binding.takeScreenshot('06-settings');

    await t.tap(find.text(tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro を見る', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro')));
    await settle(t);
    await binding.takeScreenshot('07-paywall');
  });
}
