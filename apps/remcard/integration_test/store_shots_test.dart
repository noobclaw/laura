import 'package:flutter/material.dart';
// App Store screenshots: drives the real app on the iOS simulator with demo
// decks and asks the driver (scripts/store_shots/driver.dart) to capture the
// screen. Run by .github/workflows/store-shots.yml with SHOT_LANG=en|zh|zht|ja|ko|de|fr|es|pt|it.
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

    // Demo decks in the run's language: a vocabulary deck people in that
    // market actually study, a biology deck and a general-knowledge deck.
    final decks = _demoDecks[lang] ?? _demoDecks['en']!;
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
    await t.tap(find.byWidgetPredicate((w) => w is Text && _reviewButton.hasMatch(w.data ?? '')).last);
    await settle(t);
    await binding.takeScreenshot('02-question');
    await t.tap(find.text(tr(zh: '显示答案', en: 'Reveal answer', zht: '顯示答案', ja: '答えを見る', ko: '답 보기', de: 'Antwort zeigen', fr: 'Voir la réponse', es: 'Mostrar respuesta', pt: 'Mostrar resposta', it: 'Mostra risposta')));
    await settle(t);
    await binding.takeScreenshot('03-answer');

    // Finish the session with Good to reach the summary.
    // The answer is showing now: grade it, then reveal-and-grade the rest.
    for (var i = 0; i < 120; i++) {
      final good = find.text(tr(zh: '良好', en: 'Good', zht: '良好', ja: '正解', ko: '알맞음', de: 'Gut', fr: 'Correct', es: 'Bien', pt: 'Bom', it: 'Bene'));
      final reveal = find.text(tr(zh: '显示答案', en: 'Reveal answer', zht: '顯示答案', ja: '答えを見る', ko: '답 보기', de: 'Antwort zeigen', fr: 'Voir la réponse', es: 'Mostrar respuesta', pt: 'Mostrar resposta', it: 'Mostra risposta'));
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

/// The home "Review N cards" button in each language (see home_screen.dart).
final RegExp _reviewButton = RegExp(switch (lang) {
  'zh' => r'^复习 \d+ 张卡片$',
  'zht' => r'^複習 \d+ 張卡片$',
  'ja' => r'^\d+枚を復習$',
  'ko' => r'^카드 \d+장 복습$',
  'de' => r'^\d+ Karten? lernen$',
  'fr' => r'^Réviser \d+ cartes?$',
  'es' => r'^Repasar \d+ tarjetas?$',
  'pt' => r'^Revisar \d+ (cartão|cartões)$',
  'it' => r'^Ripassa \d+ cart[ae]$',
  _ => r'^Review \d+ cards?$',
});

const _demoDecks = <String, Map<String, List<(String, String)>>>{
  'en': {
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
  },
  'zh': {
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
  },
  'zht': {
    '日文 N3 單字': [
      ('諦める', 'あきらめる · 放棄'), ('偶然', 'ぐうぜん · 偶然'), ('相変わらず', 'あいかわらず · 依舊'),
      ('落ち着く', 'おちつく · 冷靜下來'), ('締め切り', 'しめきり · 截止日期'), ('勘違い', 'かんちがい · 誤會'),
      ('素直', 'すなお · 坦率'), ('懐かしい', 'なつかしい · 懷念的'), ('戸惑う', 'とまどう · 不知所措'),
      ('頼もしい', 'たのもしい · 可靠的'), ('曖昧', 'あいまい · 含糊'), ('工夫', 'くふう · 下功夫'),
    ],
    '多益必考單字': [
      ('abandon', 'v. 放棄;拋棄'), ('consequence', 'n. 結果;後果'), ('reluctant', 'adj. 不情願的'),
      ('sustain', 'v. 維持;支撐'), ('inevitable', 'adj. 不可避免的'), ('crucial', 'adj. 至關重要的'),
      ('approximately', 'adv. 大約'), ('enhance', 'v. 提升;增強'), ('acquire', 'v. 取得;習得'),
    ],
    '高中生物 · 細胞': [
      ('粒線體的功能', '有氧呼吸的主要場所,為細胞提供能量'), ('核糖體', '合成蛋白質的場所'),
      ('細胞膜的構造', '以磷脂雙層為基本骨架,蛋白質鑲嵌其中'), ('葉綠體', '光合作用的場所'),
      ('高基氏體', '對蛋白質進行加工、分類與包裝'),
    ],
  },
  'ja': {
    '英単語 · TOEIC 頻出': [
      ('abandon', '捨てる・断念する'), ('consequence', '結果・影響'), ('reluctant', '気が進まない'),
      ('sustain', '維持する・支える'), ('inevitable', '避けられない'), ('crucial', '極めて重要な'),
      ('approximately', 'およそ'), ('enhance', '高める・強化する'), ('acquire', '獲得する・習得する'),
      ('postpone', '延期する'), ('reimburse', '払い戻す'), ('itinerary', '旅程'),
    ],
    '生物基礎 · 細胞': [
      ('ミトコンドリアのはたらき', '呼吸で ATP をつくる。細胞のエネルギー供給源'), ('リボソーム', 'アミノ酸からタンパク質を合成する'),
      ('細胞膜のつくり', 'リン脂質二重層にタンパク質が埋め込まれている'), ('葉緑体', '光合成の場'),
      ('ゴルジ体', 'タンパク質を修飾・選別・梱包する'),
    ],
    '世界の首都': [
      ('オーストラリア', 'キャンベラ'), ('カナダ', 'オタワ'), ('トルコ', 'アンカラ'), ('ブラジル', 'ブラジリア'),
      ('ニュージーランド', 'ウェリントン'), ('スイス', 'ベルン'), ('モロッコ', 'ラバト'), ('ベトナム', 'ハノイ'),
    ],
  },
  'ko': {
    '토익 필수 영단어': [
      ('abandon', '버리다, 포기하다'), ('consequence', '결과, 영향'), ('reluctant', '꺼리는, 마지못한'),
      ('sustain', '유지하다, 지탱하다'), ('inevitable', '피할 수 없는'), ('crucial', '매우 중요한'),
      ('approximately', '대략'), ('enhance', '높이다, 강화하다'), ('acquire', '얻다, 습득하다'),
      ('postpone', '연기하다'), ('reimburse', '환급하다'), ('itinerary', '여행 일정'),
    ],
    '생명과학 · 세포': [
      ('미토콘드리아의 기능', '세포 호흡으로 ATP를 만든다 — 세포의 발전소'), ('리보솜', '아미노산으로 단백질을 합성한다'),
      ('세포막의 구조', '인지질 이중층에 단백질이 박혀 있다'), ('엽록체', '광합성이 일어나는 곳'),
      ('골지체', '단백질을 변형·분류·포장한다'),
    ],
    '세계의 수도': [
      ('호주', '캔버라'), ('캐나다', '오타와'), ('튀르키예', '앙카라'), ('브라질', '브라질리아'),
      ('뉴질랜드', '웰링턴'), ('스위스', '베른'), ('모로코', '라바트'), ('베트남', '하노이'),
    ],
  },
  'de': {
    'Englisch · Alltagsverben': [
      ('sich erinnern', 'to remember · I remember'), ('wählen', 'to choose · chose, chosen'),
      ('vergessen', 'to forget · forgot, forgotten'), ('aufwachen', 'to wake up · woke, woken'),
      ('versuchen', 'to try · tried'), ('ausleihen', 'to borrow'),
      ('verleihen', 'to lend · lent, lent'), ('warten', 'to wait'),
      ('erreichen', 'to achieve'), ('teilen', 'to share'),
      ('ankommen', 'to arrive'), ('verlassen', 'to leave · left, left'),
    ],
    'Biologie · Die Zelle': [
      ('Was macht das Mitochondrium?', 'Bildet ATP durch Zellatmung – das Kraftwerk der Zelle'),
      ('Ribosom', 'Baut Proteine aus Aminosäuren'), ('Zellmembran', 'Phospholipid-Doppelschicht mit eingelagerten Proteinen'),
      ('Chloroplast', 'Ort der Fotosynthese'), ('Golgi-Apparat', 'Verändert, sortiert und verpackt Proteine'),
    ],
    'Hauptstädte der Welt': [
      ('Australien', 'Canberra'), ('Kanada', 'Ottawa'), ('Türkei', 'Ankara'), ('Brasilien', 'Brasília'),
      ('Neuseeland', 'Wellington'), ('Schweiz', 'Bern'), ('Marokko', 'Rabat'), ('Vietnam', 'Hanoi'),
    ],
  },
  'fr': {
    'Anglais · Verbes courants': [
      ('se souvenir', 'to remember · I remember'), ('choisir', 'to choose · chose, chosen'),
      ('oublier', 'to forget · forgot, forgotten'), ('se réveiller', 'to wake up · woke, woken'),
      ('essayer', 'to try · tried'), ('emprunter', 'to borrow'),
      ('prêter', 'to lend · lent, lent'), ('attendre', 'to wait'),
      ('réussir', 'to achieve'), ('partager', 'to share'),
      ('arriver', 'to arrive'), ('partir', 'to leave · left, left'),
    ],
    'Biologie · La cellule': [
      ('Rôle de la mitochondrie ?', 'Produit l’ATP par la respiration cellulaire : la centrale de la cellule'),
      ('Ribosome', 'Fabrique les protéines à partir d’acides aminés'), ('Membrane plasmique', 'Bicouche de phospholipides avec des protéines'),
      ('Chloroplaste', 'Lieu de la photosynthèse'), ('Appareil de Golgi', 'Modifie, trie et emballe les protéines'),
    ],
    'Capitales du monde': [
      ('Australie', 'Canberra'), ('Canada', 'Ottawa'), ('Turquie', 'Ankara'), ('Brésil', 'Brasília'),
      ('Nouvelle-Zélande', 'Wellington'), ('Suisse', 'Berne'), ('Maroc', 'Rabat'), ('Viêt Nam', 'Hanoï'),
    ],
  },
  'es': {
    'Inglés · Verbos básicos': [
      ('recordar', 'to remember · I remember'), ('elegir', 'to choose · chose, chosen'),
      ('olvidar', 'to forget · forgot, forgotten'), ('despertarse', 'to wake up · woke, woken'),
      ('intentar', 'to try · tried'), ('pedir prestado', 'to borrow'),
      ('prestar', 'to lend · lent, lent'), ('esperar', 'to wait / to hope'),
      ('lograr', 'to achieve'), ('compartir', 'to share'),
      ('llegar', 'to arrive'), ('salir', 'to leave · left, left'),
    ],
    'Biología · La célula': [
      ('¿Qué hace la mitocondria?', 'Produce ATP por respiración celular: la central energética de la célula'),
      ('Ribosoma', 'Fabrica proteínas a partir de aminoácidos'), ('Membrana celular', 'Bicapa de fosfolípidos con proteínas incrustadas'),
      ('Cloroplasto', 'Lugar de la fotosíntesis'), ('Aparato de Golgi', 'Modifica, clasifica y empaqueta proteínas'),
    ],
    'Capitales del mundo': [
      ('Australia', 'Canberra'), ('Canadá', 'Ottawa'), ('Turquía', 'Ankara'), ('Brasil', 'Brasilia'),
      ('Nueva Zelanda', 'Wellington'), ('Suiza', 'Berna'), ('Marruecos', 'Rabat'), ('Vietnam', 'Hanói'),
    ],
  },
  'pt': {
    'Inglês · Verbos do dia a dia': [
      ('lembrar', 'to remember · I remember'), ('escolher', 'to choose · chose, chosen'),
      ('esquecer', 'to forget · forgot, forgotten'), ('acordar', 'to wake up · woke, woken'),
      ('tentar', 'to try · tried'), ('pegar emprestado', 'to borrow'),
      ('emprestar', 'to lend · lent, lent'), ('esperar', 'to wait / to hope'),
      ('conquistar', 'to achieve'), ('compartilhar', 'to share'),
      ('chegar', 'to arrive'), ('sair', 'to leave · left, left'),
    ],
    'Biologia · A célula': [
      ('O que faz a mitocôndria?', 'Produz ATP pela respiração celular: a usina de energia da célula'),
      ('Ribossomo', 'Produz proteínas a partir de aminoácidos'), ('Membrana plasmática', 'Bicamada de fosfolipídios com proteínas'),
      ('Cloroplasto', 'Local da fotossíntese'), ('Complexo de Golgi', 'Modifica, separa e embala proteínas'),
    ],
    'Capitais do mundo': [
      ('Austrália', 'Camberra'), ('Canadá', 'Ottawa'), ('Turquia', 'Ancara'), ('Brasil', 'Brasília'),
      ('Nova Zelândia', 'Wellington'), ('Suíça', 'Berna'), ('Marrocos', 'Rabat'), ('Vietnã', 'Hanói'),
    ],
  },
  'it': {
    'Inglese · Verbi quotidiani': [
      ('ricordare', 'to remember · I remember'), ('scegliere', 'to choose · chose, chosen'),
      ('dimenticare', 'to forget · forgot, forgotten'), ('svegliarsi', 'to wake up · woke, woken'),
      ('provare', 'to try · tried'), ('prendere in prestito', 'to borrow'),
      ('prestare', 'to lend · lent, lent'), ('aspettare', 'to wait'),
      ('raggiungere', 'to achieve'), ('condividere', 'to share'),
      ('arrivare', 'to arrive'), ('partire', 'to leave · left, left'),
    ],
    'Biologia · La cellula': [
      ('Cosa fa il mitocondrio?', 'Produce ATP con la respirazione cellulare: la centrale della cellula'),
      ('Ribosoma', 'Produce proteine dagli amminoacidi'), ('Membrana cellulare', 'Doppio strato fosfolipidico con proteine'),
      ('Cloroplasto', 'Sede della fotosintesi'), ('Apparato di Golgi', 'Modifica, smista e impacchetta le proteine'),
    ],
    'Capitali del mondo': [
      ('Australia', 'Canberra'), ('Canada', 'Ottawa'), ('Turchia', 'Ankara'), ('Brasile', 'Brasília'),
      ('Nuova Zelanda', 'Wellington'), ('Svizzera', 'Berna'), ('Marocco', 'Rabat'), ('Vietnam', 'Hanoi'),
    ],
  },
};
