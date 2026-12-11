// App Store screenshots (see scripts/store_shots/driver.dart and
// .github/workflows/store-shots.yml). Demo notes, then home and a note.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:echo_jot/core/l10n.dart';
import 'package:echo_jot/main.dart' as app;
import 'package:echo_jot/tool/dictation_engine.dart';
import 'package:echo_jot/tool/dictation_language.dart';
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
    // Non-English: the simulator has no offline speech pack for most languages, so the shots use
    // the bundled Whisper engine (what a user without the pack would pick).
    if (lang != 'en') await DictationEnginePref.set(DictationEngine.whisper);
    app.main();
    await settle(t, 3000);
    NoteStore? store;
    for (var i = 0; i < 60 && store == null; i++) {
      store = app.tool.storeOrNull;
      await settle(t, 200);
    }
    // A run per language on the same simulator: start from an empty list.
    for (final n in [...store!.notes]) {
      await store.remove(n);
    }
    final now = DateTime.now();
    // Demo notes in the screenshot language: (text, seconds, hours ago).
    const texts = <String, List<String>>{
      'en': [
        'Leave a page for Friday’s review. Start with the garden entrance. Explain how visitors find it before talking about materials and drainage. The afternoon light comes through the west windows. Let’s keep the reading benches there, and move the shelves back from the glass.',
        'An ending for the river chapter. The final chapter should return to the river. Leave a little space for the reader to find their own ending.',
        'Things to bring this weekend. Take the photo album for Mum, and the little reading lamp from the study.',
        'A note on habits. They come from environment, not willpower. Keep the book on the pillow and charge the phone in the kitchen.',
      ],
      'zh': [
        '给周五的评审留一页。从花园入口讲起，先说访客怎么找到它，再谈材料和排水。下午的光从西窗进来，阅读长椅就放在那里。',
        '河那一章的结尾。最后一章应该回到河边，给读者留一点空间，让他们自己找到结局。',
        '周末要带的东西。给妈妈的相册，还有书房那盏小台灯。',
        '读书笔记。习惯靠的不是意志力，是环境。想多读书，就把书放在枕头边，把手机放到客厅充电。',
      ],
      'zht': [
        '給週五的評審留一頁。從花園入口講起，先說訪客怎麼找到它，再談材料和排水。下午的光從西窗進來，閱讀長椅就放在那裡。',
        '河那一章的結尾。最後一章應該回到河邊，給讀者留一點空間，讓他們自己找到結局。',
        '週末要帶的東西。給媽媽的相簿，還有書房那盞小檯燈。',
        '讀書筆記。習慣靠的不是意志力，是環境。想多讀書，就把書放在枕頭邊，把手機放到客廳充電。',
      ],
      'ja': [
        '金曜のレビューに 1 ページ残す。庭の入口から話を始めて、素材や排水の前に、来た人がどう見つけるかを説明する。午後の光は西の窓から入るので、読書用のベンチはそこに置いたままにしよう。',
        '川の章の結び。最後の章は川に戻るべきだ。読者が自分で結末を見つけられるよう、少し余白を残す。',
        '週末に持っていくもの。母に渡すアルバムと、書斎の小さな読書灯。',
        '習慣についてのメモ。習慣は意志ではなく環境から生まれる。本は枕元に置き、スマホは台所で充電する。',
      ],
      'ko': [
        '금요일 리뷰를 위해 한 페이지 남기기. 정원 입구부터 시작해서, 재료와 배수 얘기 전에 방문객이 어떻게 찾아오는지 설명하자. 오후 햇빛이 서쪽 창으로 들어오니 독서 벤치는 그대로 두자.',
        '강 이야기의 마지막. 마지막 장은 강으로 돌아가야 한다. 독자가 스스로 결말을 찾을 수 있게 여백을 조금 남기자.',
        '주말에 챙길 것. 엄마께 드릴 사진첩, 서재의 작은 독서등.',
        '습관에 대한 메모. 습관은 의지가 아니라 환경에서 나온다. 책은 베개 옆에 두고, 휴대폰은 부엌에서 충전하자.',
      ],
      'de': [
        'Eine Seite für die Besprechung am Freitag. Mit dem Gartentor anfangen. Erst erklären, wie Besucher es finden, dann Material und Entwässerung. Das Nachmittagslicht kommt durch die Westfenster, also bleiben die Lesebänke dort.',
        'Ein Schluss für das Flusskapitel. Das letzte Kapitel sollte zum Fluss zurückkehren und dem Leser etwas Raum für sein eigenes Ende lassen.',
        'Fürs Wochenende einpacken. Das Fotoalbum für Mama und die kleine Leselampe aus dem Arbeitszimmer.',
        'Notiz zu Gewohnheiten. Sie entstehen aus der Umgebung, nicht aus Willenskraft. Das Buch aufs Kopfkissen legen und das Handy in der Küche laden.',
      ],
      'fr': [
        'Une page pour la revue de vendredi. Commencer par l’entrée du jardin. Expliquer comment les visiteurs la trouvent avant de parler des matériaux et du drainage. La lumière de l’après-midi entre par les fenêtres ouest : on garde les bancs de lecture à cet endroit.',
        'Une fin pour le chapitre de la rivière. Le dernier chapitre doit revenir à la rivière et laisser au lecteur un peu d’espace pour trouver sa propre fin.',
        'À emporter ce week-end. L’album photo pour maman et la petite lampe de lecture du bureau.',
        'Une note sur les habitudes. Elles viennent de l’environnement, pas de la volonté. Laisser le livre sur l’oreiller et charger le téléphone dans la cuisine.',
      ],
      'es': [
        'Una página para la revisión del viernes. Empezar por la entrada del jardín. Explicar cómo lo encuentran los visitantes antes de hablar de materiales y drenaje. La luz de la tarde entra por las ventanas del oeste, así que los bancos de lectura se quedan ahí.',
        'Un final para el capítulo del río. El último capítulo debería volver al río y dejar al lector un poco de espacio para encontrar su propio final.',
        'Cosas para llevar este fin de semana. El álbum de fotos para mamá y la lamparita de lectura del estudio.',
        'Una nota sobre los hábitos. Nacen del entorno, no de la fuerza de voluntad. Deja el libro en la almohada y carga el móvil en la cocina.',
      ],
      'pt': [
        'Uma página para a revisão de sexta. Começar pela entrada do jardim. Explicar como os visitantes a encontram antes de falar de materiais e drenagem. A luz da tarde entra pelas janelas do oeste, então os bancos de leitura ficam ali.',
        'Um final para o capítulo do rio. O último capítulo deve voltar ao rio e deixar um pouco de espaço para o leitor encontrar o próprio final.',
        'Coisas para levar no fim de semana. O álbum de fotos para a mãe e a luminária de leitura do escritório.',
        'Uma nota sobre hábitos. Eles vêm do ambiente, não da força de vontade. Deixe o livro no travesseiro e carregue o celular na cozinha.',
      ],
      'it': [
        'Una pagina per la revisione di venerdì. Partire dall’ingresso del giardino. Spiegare come lo trovano i visitatori prima di parlare di materiali e drenaggio. La luce del pomeriggio entra dalle finestre a ovest, quindi le panche per leggere restano lì.',
        'Un finale per il capitolo del fiume. L’ultimo capitolo dovrebbe tornare al fiume e lasciare al lettore un po’ di spazio per trovare il proprio finale.',
        'Cose da portare nel fine settimana. L’album di foto per la mamma e la piccola lampada da lettura dello studio.',
        'Una nota sulle abitudini. Nascono dall’ambiente, non dalla forza di volontà. Lascia il libro sul cuscino e ricarica il telefono in cucina.',
      ],
    };
    final demo = texts[lang] ?? texts['en']!;
    final notes = [(demo[0], 134, 1), (demo[1], 48, 26), (demo[2], 66, 28), (demo[3], 41, 75)];
    for (final n in notes.reversed) {
      await store.add(Note(
        id: 'demo-${n.$3}',
        createdAt: now.subtract(Duration(hours: n.$3)),
        durationMs: n.$2 * 1000,
        text: n.$1,
        language: DictationLanguage.forAppLanguage(lang) ?? 'en-US',
      ));
    }
    await settle(t, 2000);
    await binding.takeScreenshot('01-home');

    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    await t.tap(find.textContaining(demo[0].substring(0, 6)).first);
    await settle(t, 2000);
    await binding.takeScreenshot('03-note');
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.keyboard_arrow_down).first);
    await settle(t);
    await binding.takeScreenshot('04-engine');
    nav.pop();
    await settle(t);

    await t.tap(find.byIcon(Icons.settings_outlined));
    await settle(t);
    await binding.takeScreenshot('06-settings');

    await t.tap(find.text(tr(zh: '离线听写是怎么做到的', en: 'How offline dictation works', zht: '離線聽寫是怎麼做到的', ja: 'オフライン音声入力のしくみ', ko: '오프라인 받아쓰기는 어떻게 될까요', de: 'So funktioniert das Offline-Diktat', fr: 'Comment marche la dictée hors ligne', es: 'Cómo funciona el dictado sin conexión', pt: 'Como funciona o ditado offline', it: 'Come funziona la dettatura offline')));
    await settle(t);
    await binding.takeScreenshot('08-how');
    nav.pop();
    await settle(t);
    nav.pop();
    await settle(t);

    // Pro was unlocked for the demo; show the paywall directly.
    await t.tap(find.byIcon(Icons.settings_outlined));
    await settle(t);
    nav.push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
    await settle(t);
    await binding.takeScreenshot('07-paywall');
  });
}
