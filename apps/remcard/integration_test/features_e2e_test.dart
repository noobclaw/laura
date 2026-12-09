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
// UI strings below go through the app's own tr(), so every SHOT_LANG value
// (en, zh, zht, ja, ko, de, fr, es, pt, it) finds the text the app shows.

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
        final reveal = find.text(tr(zh: '显示答案', en: 'Reveal answer', zht: '顯示答案', ja: '答えを見る', ko: '답 보기', de: 'Antwort zeigen', fr: 'Voir la réponse', es: 'Mostrar respuesta', pt: 'Mostrar resposta', it: 'Mostra risposta'));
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
    check(find.text(tr(zh: '用示例牌组试一轮', en: 'Try a sample deck', zht: '用範例牌組試一輪', ja: 'サンプルで試す', ko: '샘플 덱으로 해 보기', de: 'Beispielstapel testen', fr: 'Essayer un paquet d’exemple', es: 'Probar un mazo de ejemplo', pt: 'Testar um baralho de exemplo', it: 'Prova un mazzo di esempio')).evaluate().isNotEmpty &&
            find.text(tr(zh: '新建牌组', en: 'New deck', zht: '新增牌組', ja: '新しいデッキ', ko: '새 덱', de: 'Neuer Stapel', fr: 'Nouveau paquet', es: 'Nuevo mazo', pt: 'Novo baralho', it: 'Nuovo mazzo')).evaluate().isNotEmpty &&
            find.text(tr(zh: '导入', en: 'Import', zht: '匯入', ja: '読み込む', ko: '가져오기', de: 'Importieren', fr: 'Importer', es: 'Importar', pt: 'Importar', it: 'Importa')).evaluate().isNotEmpty,
        'R01 empty home offers sample / new deck / import');
    await binding.takeScreenshot('e2e-01-empty-home');

    // ================================================================ R02
    await tapText(tr(zh: '用示例牌组试一轮', en: 'Try a sample deck', zht: '用範例牌組試一輪', ja: 'サンプルで試す', ko: '샘플 덱으로 해 보기', de: 'Beispielstapel testen', fr: 'Essayer un paquet d’exemple', es: 'Probar un mazo de ejemplo', pt: 'Testar um baralho de exemplo', it: 'Prova un mazzo di esempio'));
    final sampleName = tr(zh: '示例 · 世界首都', en: 'Sample · World capitals', zht: '範例 · 世界首都', ja: 'サンプル · 世界の首都', ko: '샘플 · 세계의 수도', de: 'Beispiel · Hauptstädte', fr: 'Exemple · Capitales du monde', es: 'Ejemplo · Capitales del mundo', pt: 'Exemplo · Capitais do mundo', it: 'Esempio · Capitali del mondo');
    check(store.decks.length == 1 && store.decks.first.name == sampleName && store.decks.first.cards.length == 8,
        'R02 sample deck "$sampleName" with ${store.decks.isEmpty ? 0 : store.decks.first.cards.length} cards');
    check(store.decks.isNotEmpty && store.decks.first.dueCount(today()) == 8, 'R02 all 8 sample cards due today');
    check(find.text(tr(zh: '复习 8 张卡片', en: 'Review 8 cards', zht: '複習 8 張卡片', ja: '8枚を復習', ko: '카드 8장 복습', de: '8 Karten lernen', fr: 'Réviser 8 cartes', es: 'Repasar 8 tarjetas', pt: 'Revisar 8 cartões', it: 'Ripassa 8 carte')).evaluate().isNotEmpty, 'R02 home button "Review 8 cards"');
    await binding.takeScreenshot('e2e-02-home-sample');

    // ================================================================ R03
    await tapText(tr(zh: '新建牌组', en: 'Add a deck', zht: '新增牌組', ja: 'デッキを追加', ko: '덱 추가', de: 'Stapel hinzufügen', fr: 'Ajouter un paquet', es: 'Añadir mazo', pt: 'Adicionar baralho', it: 'Aggiungi mazzo'));
    await tapText(tr(zh: '创建牌组', en: 'Create deck', zht: '建立牌組', ja: 'デッキを作成', ko: '덱 만들기', de: 'Stapel erstellen', fr: 'Créer le paquet', es: 'Crear mazo', pt: 'Criar baralho', it: 'Crea mazzo'), last: true);
    check(find.text(tr(zh: '给牌组起个名字', en: 'Add a name for the deck', zht: '幫牌組取個名字', ja: 'デッキ名を入力してください', ko: '덱 이름을 입력하세요', de: 'Gib dem Stapel einen Namen', fr: 'Donnez un nom au paquet', es: 'Ponle un nombre al mazo', pt: 'Dê um nome ao baralho', it: 'Dai un nome al mazzo')).evaluate().isNotEmpty, 'R03 empty deck name refused');
    await type(tr(zh: '牌组名称', en: 'Deck name', zht: '牌組名稱', ja: 'デッキ名', ko: '덱 이름', de: 'Name des Stapels', fr: 'Nom du paquet', es: 'Nombre del mazo', pt: 'Nome do baralho', it: 'Nome del mazzo'), sampleName.toUpperCase());
    await tapText(tr(zh: '创建牌组', en: 'Create deck', zht: '建立牌組', ja: 'デッキを作成', ko: '덱 만들기', de: 'Stapel erstellen', fr: 'Créer le paquet', es: 'Crear mazo', pt: 'Criar baralho', it: 'Crea mazzo'), last: true);
    check(find.text(tr(zh: '已经有同名牌组了', en: 'A deck with this name already exists', zht: '已經有同名的牌組了', ja: '同じ名前のデッキがあります', ko: '같은 이름의 덱이 이미 있습니다', de: 'Ein Stapel mit diesem Namen existiert schon', fr: 'Un paquet porte déjà ce nom', es: 'Ya existe un mazo con ese nombre', pt: 'Já existe um baralho com esse nome', it: 'Esiste già un mazzo con questo nome')).evaluate().isNotEmpty, 'R03 duplicate name refused (case-insensitive)');
    await binding.takeScreenshot('e2e-03-deck-name-error');
    final bio = tr(zh: '生物', en: 'Biology', zht: '生物', ja: '生物学', ko: '생물학', de: 'Biologie', fr: 'Biologie', es: 'Biología', pt: 'Biologia', it: 'Biologia');
    await type(tr(zh: '牌组名称', en: 'Deck name', zht: '牌組名稱', ja: 'デッキ名', ko: '덱 이름', de: 'Name des Stapels', fr: 'Nom du paquet', es: 'Nombre del mazo', pt: 'Nome do baralho', it: 'Nome del mazzo'), bio);
    await tapText(tr(zh: '创建牌组', en: 'Create deck', zht: '建立牌組', ja: 'デッキを作成', ko: '덱 만들기', de: 'Stapel erstellen', fr: 'Créer le paquet', es: 'Crear mazo', pt: 'Criar baralho', it: 'Crea mazzo'), last: true);
    check(store.decks.length == 2 && store.decks.last.name == bio, 'R03 deck "$bio" created');

    // ================================================================ R04
    await tapText(tr(zh: '新建牌组', en: 'Add a deck', zht: '新增牌組', ja: 'デッキを追加', ko: '덱 추가', de: 'Stapel hinzufügen', fr: 'Ajouter un paquet', es: 'Añadir mazo', pt: 'Adicionar baralho', it: 'Aggiungi mazzo'));
    check(paywallOpen(), 'R04 3rd deck on the free tier opens the paywall');
    check(store.decks.length == 2, 'R04 no 3rd deck was created');
    await binding.takeScreenshot('e2e-04-paywall');
    // R21: paywall content.
    check(find.text('Remcard Pro').evaluate().isNotEmpty && find.text(tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro')).evaluate().isNotEmpty,
        'R21 paywall title and Unlock Pro');
    check(find.textContaining(RegExp(r'[\$¥€£]\s?\d')).evaluate().isNotEmpty, 'R21 paywall shows a price');
    check(find.text(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti')).evaluate().isNotEmpty, 'R21 paywall has Restore purchases');
    await tapText(tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Términos de uso', pt: 'Termos de uso', it: 'Termini d’uso'));
    check(find.textContaining('stdeula').evaluate().isNotEmpty, 'R21 Terms page shows the EULA');
    await back();
    await tapText(tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'));
    check(find.byType(SelectableText).evaluate().isNotEmpty, 'R21 paywall privacy page opens');
    await back();
    await closePaywall();

    // ================================================================ R05
    await tapText(bio);
    check(find.textContaining(tr(zh: '这个牌组还是空的', en: 'This deck is empty', zht: '這個牌組還是空的', ja: 'このデッキは空です', ko: '빈 덱입니다', de: 'Dieser Stapel ist leer', fr: 'Ce paquet est vide', es: 'Este mazo está vacío', pt: 'Este baralho está vazio', it: 'Questo mazzo è vuoto')).evaluate().isNotEmpty, 'R05 empty deck explains what to do');
    await tapText(tr(zh: '加卡片', en: 'Add card', zht: '新增卡片', ja: 'カードを追加', ko: '카드 추가', de: 'Karte hinzufügen', fr: 'Ajouter une carte', es: 'Añadir tarjeta', pt: 'Adicionar cartão', it: 'Aggiungi carta'));
    await tapText(tr(zh: '保存卡片', en: 'Save card', zht: '儲存卡片', ja: 'カードを保存', ko: '카드 저장', de: 'Karte speichern', fr: 'Enregistrer la carte', es: 'Guardar tarjeta', pt: 'Salvar cartão', it: 'Salva carta'));
    check(find.text(tr(zh: '这一面不能为空', en: 'This side can’t be empty', zht: '這一面不能空白', ja: 'この面は空にできません', ko: '이 면은 비워 둘 수 없습니다', de: 'Diese Seite darf nicht leer sein', fr: 'Cette face ne peut pas être vide', es: 'Esta cara no puede estar vacía', pt: 'Este lado não pode ficar vazio', it: 'Questo lato non può essere vuoto')).evaluate().length == 2, 'R05 empty front and back refused');
    final cardsIn = [
      (tr(zh: '线粒体', en: 'Mitochondrion', zht: '粒線體', ja: 'ミトコンドリア', ko: '미토콘드리아', de: 'Mitochondrium', fr: 'Mitochondrie', es: 'Mitocondria', pt: 'Mitocôndria', it: 'Mitocondrio'), tr(zh: '细胞的能量工厂', en: 'Powerhouse of the cell', zht: '細胞的能量工廠', ja: '細胞のエネルギー工場', ko: '세포의 발전소', de: 'Kraftwerk der Zelle', fr: 'Centrale énergétique de la cellule', es: 'Central energética de la célula', pt: 'Usina de energia da célula', it: 'Centrale energetica della cellula')),
      (tr(zh: '核糖体', en: 'Ribosome', zht: '核糖體', ja: 'リボソーム', ko: '리보솜', de: 'Ribosom', fr: 'Ribosome', es: 'Ribosoma', pt: 'Ribossomo', it: 'Ribosoma'), tr(zh: '合成蛋白质', en: 'Builds proteins', zht: '合成蛋白質', ja: 'タンパク質を合成', ko: '단백질 합성', de: 'Baut Proteine', fr: 'Fabrique les protéines', es: 'Fabrica proteínas', pt: 'Produz proteínas', it: 'Produce proteine')),
      (tr(zh: '细胞核', en: 'Nucleus', zht: '細胞核', ja: '細胞核', ko: '세포핵', de: 'Zellkern', fr: 'Noyau', es: 'Núcleo', pt: 'Núcleo', it: 'Nucleo'), tr(zh: '储存 DNA', en: 'Holds the DNA', zht: '儲存 DNA', ja: 'DNA を保持', ko: 'DNA 보관', de: 'Enthält die DNA', fr: 'Contient l’ADN', es: 'Guarda el ADN', pt: 'Guarda o DNA', it: 'Contiene il DNA')),
    ];
    for (final (f, b) in cardsIn) {
      await type(tr(zh: '正面', en: 'Front', zht: '正面', ja: '表', ko: '앞면', de: 'Vorderseite', fr: 'Recto', es: 'Anverso', pt: 'Frente', it: 'Fronte'), f);
      await type(tr(zh: '背面', en: 'Back', zht: '背面', ja: '裏', ko: '뒷면', de: 'Rückseite', fr: 'Verso', es: 'Reverso', pt: 'Verso', it: 'Retro'), b);
      await tapText(tr(zh: '保存卡片', en: 'Save card', zht: '儲存卡片', ja: 'カードを保存', ko: '카드 저장', de: 'Karte speichern', fr: 'Enregistrer la carte', es: 'Guardar tarjeta', pt: 'Salvar cartão', it: 'Salva carta'));
      await settle(t, 400);
    }
    final editors = find.byType(TextField);
    check(editors.evaluate().length >= 2 && t.widget<TextField>(editors.at(0)).controller!.text.isEmpty,
        'R05 editor stays open and empty for the next card');
    check(find.textContaining(tr(zh: '已保存在本机 · 这次加了 3 张', en: 'Saved on this device · 3 added', zht: '已儲存在本機 · 這次新增了 3 張', ja: 'この端末に保存 · 今回 3枚追加', ko: '이 기기에 저장됨 · 이번에 3장 추가', de: 'Auf diesem Gerät gespeichert · 3 neu', fr: 'Enregistré sur l’appareil · 3 ajoutée(s)', es: 'Guardado en este dispositivo · 3 añadidas', pt: 'Salvo neste aparelho · 3 adicionado(s)', it: 'Salvato sul dispositivo · 3 aggiunte')).evaluate().isNotEmpty,
        'R05 editor confirms "Saved on this device · 3 added"');
    await binding.takeScreenshot('e2e-05-card-editor');
    await back();
    final bioDeck = deckNamed(bio);
    check(bioDeck.cards.length == 3 && bioDeck.cards.every((c) => c.isNew && c.dueDay == today()),
        'R05 3 new cards due today: ${bioDeck.cards.map((c) => c.front).join(', ')}');
    check(find.text(tr(zh: '今天 3 张到期', en: '3 due today', zht: '今天 3 張到期', ja: '今日 3枚', ko: '오늘 3장', de: 'Heute 3 fällig', fr: '3 à revoir aujourd’hui', es: '3 para hoy', pt: '3 para hoje', it: '3 da ripassare oggi')).evaluate().isNotEmpty, 'R05 deck badge "3 due today"');

    // ================================================================ R06
    final ribo = bioDeck.cards[1];
    final riboDue = ribo.dueDay;
    await tapText(cardsIn[1].$1);
    check(find.text(tr(zh: '编辑卡片', en: 'Edit card', zht: '編輯卡片', ja: 'カードを編集', ko: '카드 편집', de: 'Karte bearbeiten', fr: 'Modifier la carte', es: 'Editar tarjeta', pt: 'Editar cartão', it: 'Modifica carta')).evaluate().isNotEmpty, 'R06 tapping a card opens the editor');
    final newBack = tr(zh: '由氨基酸合成蛋白质', en: 'Builds proteins from amino acids', zht: '由胺基酸合成蛋白質', ja: 'アミノ酸からタンパク質を合成', ko: '아미노산으로 단백질 합성', de: 'Baut Proteine aus Aminosäuren', fr: 'Fabrique les protéines à partir d’acides aminés', es: 'Fabrica proteínas a partir de aminoácidos', pt: 'Produz proteínas a partir de aminoácidos', it: 'Produce proteine dagli amminoacidi');
    await type(tr(zh: '背面', en: 'Back', zht: '背面', ja: '裏', ko: '뒷면', de: 'Rückseite', fr: 'Verso', es: 'Reverso', pt: 'Verso', it: 'Retro'), newBack);
    await tapText(tr(zh: '保存卡片', en: 'Save card', zht: '儲存卡片', ja: 'カードを保存', ko: '카드 저장', de: 'Karte speichern', fr: 'Enregistrer la carte', es: 'Guardar tarjeta', pt: 'Salvar cartão', it: 'Salva carta'));
    check(ribo.back == newBack && ribo.dueDay == riboDue && ribo.isNew, 'R06 back text changed, schedule unchanged');
    check(find.text(newBack).evaluate().isNotEmpty, 'R06 deck list shows the new text');

    // ================================================================ R07
    final nucleus = bioDeck.cards[2];
    await t.tap(find.byTooltip(tr(zh: '卡片操作', en: 'Card actions', zht: '卡片操作', ja: 'カードの操作', ko: '카드 작업', de: 'Kartenaktionen', fr: 'Actions sur la carte', es: 'Acciones de la tarjeta', pt: 'Ações do cartão', it: 'Azioni sulla carta')).at(2));
    await settle(t, 800);
    await tapText(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Apagar', it: 'Elimina'), last: true);
    check(!bioDeck.cards.contains(nucleus), 'R07 card deleted');
    check(await waitFor(t, find.text(tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Widerrufen', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla')), seconds: 3), 'R07 Undo offered');
    await binding.takeScreenshot('e2e-07-undo');
    await t.tap(find.text(tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Widerrufen', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla')));
    await settle(t, 800);
    check(bioDeck.cards.length == 3 && bioDeck.cards.indexOf(nucleus) == 2, 'R07 Undo puts the card back in place');
    await t.tap(find.byTooltip(tr(zh: '卡片操作', en: 'Card actions', zht: '卡片操作', ja: 'カードの操作', ko: '카드 작업', de: 'Kartenaktionen', fr: 'Actions sur la carte', es: 'Acciones de la tarjeta', pt: 'Ações do cartão', it: 'Azioni sulla carta')).at(2));
    await settle(t, 800);
    await tapText(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Apagar', it: 'Elimina'), last: true);
    await settle(t, 6000);
    check(bioDeck.cards.length == 2, 'R07 deleted for good without Undo');
    check(find.byType(SnackBar).evaluate().isEmpty, 'R07 the Undo toast goes away on its own');
    clearToasts();
    await settle(t, 500);

    // ================================================================ R08
    await tapText(tr(zh: '搜索卡片', en: 'Search cards', zht: '搜尋卡片', ja: 'カードを検索', ko: '카드 검색', de: 'Karten suchen', fr: 'Rechercher des cartes', es: 'Buscar tarjetas', pt: 'Buscar cartões', it: 'Cerca carte'));
    // A word that only the second card's back contains, in the run's language.
    await t.enterText(find.byType(TextField).first, tr(zh: '蛋白', en: 'protein', zht: '蛋白', ja: 'タンパク', ko: '단백질', de: 'Protein', fr: 'protéine', es: 'proteína', pt: 'proteína', it: 'protein'));
    await settle(t, 600);
    check(find.text(cardsIn[1].$1).evaluate().isNotEmpty && find.text(cardsIn[0].$1).evaluate().isEmpty,
        'R08 search on the back finds only "${cardsIn[1].$1}"');
    await t.enterText(find.byType(TextField).first, 'zzz');
    await settle(t, 600);
    check(find.text(tr(zh: '没有匹配「zzz」的卡片。', en: 'No cards match “zzz”.', zht: '沒有符合「zzz」的卡片。', ja: '「zzz」に一致するカードはありません。', ko: '‘zzz’와(과) 일치하는 카드가 없습니다.', de: 'Keine Karten zu „zzz“.', fr: 'Aucune carte ne correspond à « zzz ».', es: 'Ninguna tarjeta coincide con «zzz».', pt: 'Nenhum cartão corresponde a “zzz”.', it: 'Nessuna carta corrisponde a «zzz».')).evaluate().isNotEmpty, 'R08 no-match message');
    await tapText(tr(zh: '关闭', en: 'Close', zht: '關閉', ja: '閉じる', ko: '닫기', de: 'Schließen', fr: 'Fermer', es: 'Cerrar', pt: 'Fechar', it: 'Chiudi'));

    // ================================================================ R09
    await tapText(tr(zh: '开始复习', en: 'Start review', zht: '開始複習', ja: '復習を始める', ko: '복습 시작', de: 'Lernen starten', fr: 'Commencer la révision', es: 'Empezar repaso', pt: 'Começar revisão', it: 'Inizia ripasso'));
    final mito = bioDeck.cards[0];
    check(find.text(mito.front).evaluate().isNotEmpty && find.text(tr(zh: '轻点卡片看答案', en: 'Tap the card to reveal', zht: '輕點卡片看答案', ja: 'タップで答えを表示', ko: '카드를 탭해 답 보기', de: 'Tippe auf die Karte für die Antwort', fr: 'Touchez la carte pour voir la réponse', es: 'Toca la tarjeta para ver la respuesta', pt: 'Toque no cartão para ver a resposta', it: 'Tocca la carta per la risposta')).evaluate().isNotEmpty,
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
    check(find.text(tr(zh: '本轮再来', en: 'this session', zht: '本輪再來', ja: 'このセッションで', ko: '이번 세션', de: 'gleich nochmal', fr: 'cette session', es: 'esta sesión', pt: 'nesta sessão', it: 'in questa sessione')).evaluate().isNotEmpty, 'R09 Again button says "this session"');
    await binding.takeScreenshot('e2e-09-answer');
    await tapText(ratingLabel(Rating.again));
    // Second card: reveal with the button, grade Good.
    final riboCard = bioDeck.cards[1];
    check(find.text(riboCard.front).evaluate().isNotEmpty, 'R09 next card is "${riboCard.front}"');
    await tapText(tr(zh: '显示答案', en: 'Reveal answer', zht: '顯示答案', ja: '答えを見る', ko: '답 보기', de: 'Antwort zeigen', fr: 'Voir la réponse', es: 'Mostrar respuesta', pt: 'Mostrar resposta', it: 'Mostra risposta'));
    final riboGood = riboCard.previewInterval(Rating.good, d0, store.scheduler);
    await tapText(ratingLabel(Rating.good));
    check(riboCard.dueDay - d0 == riboGood && riboCard.lastReviewDay == d0, 'R09 Good assigned exactly the shown ${intervalLabel(riboGood)}');
    // The lapsed card comes back this session.
    check(find.text(tr(zh: '再试一次', en: 'One more try', zht: '再試一次', ja: 'もう一回', ko: '한 번 더', de: 'Noch ein Versuch', fr: 'Encore une fois', es: 'Otro intento', pt: 'Mais uma tentativa', it: 'Un altro tentativo')).evaluate().isNotEmpty && find.text(mito.front).evaluate().isNotEmpty,
        'R09 "Again" card comes back: "One more try"');
    await binding.takeScreenshot('e2e-09-again');
    await tapText(tr(zh: '显示答案', en: 'Reveal answer', zht: '顯示答案', ja: '答えを見る', ko: '답 보기', de: 'Antwort zeigen', fr: 'Voir la réponse', es: 'Mostrar respuesta', pt: 'Mostrar resposta', it: 'Mostra risposta'));
    final mitoRelearn = mito.previewRelearnInterval(Rating.good, d0, store.scheduler);
    await tapText(ratingLabel(Rating.good));
    check(mito.dueDay - d0 == mitoRelearn && mitoRelearn >= 1 && mitoRelearn <= 3,
        'R09 relearned card due in ${intervalLabel(mitoRelearn)} (expect within days)');

    // ================================================================ R10
    check(find.text(tr(zh: '复习完成', en: 'Review complete', zht: '複習完成', ja: '復習完了', ko: '복습 완료', de: 'Lernrunde fertig', fr: 'Révision terminée', es: 'Repaso completado', pt: 'Revisão concluída', it: 'Ripasso completato')).evaluate().isNotEmpty, 'R10 summary screen');
    Finder statRow(String k) => find.ancestor(of: find.text(k), matching: find.byType(Row)).first;
    String statValue(String k) {
      final texts = find.descendant(of: statRow(k), matching: find.byType(Text)).evaluate().map((e) => (e.widget as Text).data ?? '').toList();
      return texts.isEmpty ? '' : texts.last;
    }
    final tomorrowCount = store.decks.fold<int>(0, (s, d) => s + d.cards.where((c) => c.dueDay == d0 + 1).length);
    check(statValue(tr(zh: '复习卡片', en: 'Cards reviewed', zht: '複習卡片', ja: '復習したカード', ko: '복습한 카드', de: 'Gelernte Karten', fr: 'Cartes révisées', es: 'Tarjetas repasadas', pt: 'Cartões revisados', it: 'Carte ripassate')) == '2', 'R10 cards reviewed = ${statValue(tr(zh: '复习卡片', en: 'Cards reviewed', zht: '複習卡片', ja: '復習したカード', ko: '복습한 카드', de: 'Gelernte Karten', fr: 'Cartes révisées', es: 'Tarjetas repasadas', pt: 'Cartões revisados', it: 'Carte ripassate'))} (expect 2)');
    check(statValue(tr(zh: '答错后重学', en: 'Relearned after a miss', zht: '答錯後重學', ja: '間違えて再学習', ko: '틀려서 다시 학습', de: 'Nach Fehler neu gelernt', fr: 'Réapprises après erreur', es: 'Reaprendidas tras fallar', pt: 'Reaprendidos após erro', it: 'Riapprese dopo un errore')) == tr(zh: '1 张', en: '1 card', zht: '1 張', ja: '1枚', ko: '1장', de: '1 Karte', fr: '1 carte', es: '1 tarjeta', pt: '1 cartão', it: '1 carta'), 'R10 relearned = ${statValue(tr(zh: '答错后重学', en: 'Relearned after a miss', zht: '答錯後重學', ja: '間違えて再学習', ko: '틀려서 다시 학습', de: 'Nach Fehler neu gelernt', fr: 'Réapprises après erreur', es: 'Reaprendidas tras fallar', pt: 'Reaprendidos após erro', it: 'Riapprese dopo un errore'))} (expect 1)');
    check(statValue(tr(zh: '明天到期', en: 'Due tomorrow', zht: '明天到期', ja: '明日の復習', ko: '내일 복습', de: 'Morgen fällig', fr: 'À revoir demain', es: 'Para mañana', pt: 'Para amanhã', it: 'Da ripassare domani')) == tr(zh: '$tomorrowCount 张', en: '$tomorrowCount ${tomorrowCount == 1 ? 'card' : 'cards'}', zht: '$tomorrowCount 張', ja: '$tomorrowCount枚', ko: '$tomorrowCount장', de: '$tomorrowCount ${tomorrowCount == 1 ? 'Karte' : 'Karten'}', fr: '$tomorrowCount ${tomorrowCount <= 1 ? 'carte' : 'cartes'}', es: '$tomorrowCount ${tomorrowCount == 1 ? 'tarjeta' : 'tarjetas'}', pt: '$tomorrowCount ${tomorrowCount == 1 ? 'cartão' : 'cartões'}', it: '$tomorrowCount ${tomorrowCount == 1 ? 'carta' : 'carte'}'),
        'R10 due tomorrow = ${statValue(tr(zh: '明天到期', en: 'Due tomorrow', zht: '明天到期', ja: '明日の復習', ko: '내일 복습', de: 'Morgen fällig', fr: 'À revoir demain', es: 'Para mañana', pt: 'Para amanhã', it: 'Da ripassare domani'))} (independent count $tomorrowCount)');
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
    await tapText(tr(zh: '回到牌组', en: 'Back to decks', zht: '回到牌組', ja: 'デッキに戻る', ko: '덱으로 돌아가기', de: 'Zurück zu den Stapeln', fr: 'Retour aux paquets', es: 'Volver a los mazos', pt: 'Voltar aos baralhos', it: 'Torna ai mazzi'));
    check(find.text(tr(zh: '今天没有到期', en: 'Nothing due today', zht: '今天沒有到期', ja: '今日の復習はありません', ko: '오늘 복습할 카드 없음', de: 'Heute nichts fällig', fr: 'Rien à revoir aujourd’hui', es: 'Nada pendiente hoy', pt: 'Nada para hoje', it: 'Niente da ripassare oggi')).evaluate().isNotEmpty, 'R10 deck now says "Nothing due today"');
    check(find.text(tr(zh: '明天', en: 'Tomorrow', zht: '明天', ja: '明日', ko: '내일', de: 'Morgen', fr: 'Demain', es: 'Mañana', pt: 'Amanhã', it: 'Domani')).evaluate().isNotEmpty || mitoRelearn != 1, 'R10 the relearned card shows "Tomorrow"');
    await binding.takeScreenshot('e2e-10-deck-after');
    await back();

    // ================================================================ R11
    check(find.text(tr(zh: '复习 8 张卡片', en: 'Review 8 cards', zht: '複習 8 張卡片', ja: '8枚を復習', ko: '카드 8장 복습', de: '8 Karten lernen', fr: 'Réviser 8 cartes', es: 'Repasar 8 tarjetas', pt: 'Revisar 8 cartões', it: 'Ripassa 8 carte')).evaluate().isNotEmpty, 'R11 home still has the 8 sample cards due');
    await tapText(tr(zh: '复习 8 张卡片', en: 'Review 8 cards', zht: '複習 8 張卡片', ja: '8枚を復習', ko: '카드 8장 복습', de: '8 Karten lernen', fr: 'Réviser 8 cartes', es: 'Repasar 8 tarjetas', pt: 'Revisar 8 cartões', it: 'Ripassa 8 carte'));
    final graded = await finishSession(Rating.good);
    check(graded == 8, 'R11 review across decks graded $graded cards (expect 8)');
    check(find.text(tr(zh: '复习完成', en: 'Review complete', zht: '複習完成', ja: '復習完了', ko: '복습 완료', de: 'Lernrunde fertig', fr: 'Révision terminée', es: 'Repaso completado', pt: 'Revisão concluída', it: 'Ripasso completato')).evaluate().isNotEmpty, 'R11 summary after the home review');
    await tapText(tr(zh: '回到牌组', en: 'Back to decks', zht: '回到牌組', ja: 'デッキに戻る', ko: '덱으로 돌아가기', de: 'Zurück zu den Stapeln', fr: 'Retour aux paquets', es: 'Volver a los mazos', pt: 'Voltar aos baralhos', it: 'Torna ai mazzi'));
    check(find.text(tr(zh: '今天都复习完了', en: 'All caught up today', zht: '今天都複習完了', ja: '今日の復習は完了', ko: '오늘 복습 끝', de: 'Für heute alles erledigt', fr: 'Tout est révisé pour aujourd’hui', es: 'Todo repasado por hoy', pt: 'Tudo revisado por hoje', it: 'Tutto ripassato per oggi')).evaluate().isNotEmpty, 'R11 home says "All caught up today"');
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
    check(find.text(tr(zh: '复习 $dueNext 张卡片', en: 'Review $dueNext ${dueNext == 1 ? 'card' : 'cards'}', zht: '複習 $dueNext 張卡片', ja: '$dueNext枚を復習', ko: '카드 $dueNext장 복습', de: '$dueNext ${dueNext == 1 ? 'Karte' : 'Karten'} lernen', fr: 'Réviser $dueNext ${dueNext <= 1 ? 'carte' : 'cartes'}', es: 'Repasar $dueNext ${dueNext == 1 ? 'tarjeta' : 'tarjetas'}', pt: 'Revisar $dueNext ${dueNext == 1 ? 'cartão' : 'cartões'}', it: 'Ripassa $dueNext ${dueNext == 1 ? 'carta' : 'carte'}')).evaluate().isNotEmpty,
        'R12 home offers "Review $dueNext"');
    await binding.takeScreenshot('e2e-12-next-day');

    // ================================================================ R13
    await t.tap(find.byTooltip(tr(zh: '更多', en: 'More', zht: '更多', ja: 'その他', ko: '더 보기', de: 'Mehr', fr: 'Plus', es: 'Más', pt: 'Mais', it: 'Altro')).first);
    await settle(t, 800);
    await tapText(tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'), last: true);
    await binding.takeScreenshot('e2e-21-settings');
    final slider = find.byType(Slider);
    await t.ensureVisible(slider);
    await t.drag(slider, const Offset(-600, 0));
    await settle(t, 1000);
    check((store.desiredRetention - 0.80).abs() < 0.001 && find.text('80%').evaluate().isNotEmpty,
        'R13 target retention slider at ${(store.desiredRetention * 100).round()}%');
    await back();
    await tapText(bio);
    await tapText(tr(zh: '加卡片', en: 'Add card', zht: '新增卡片', ja: 'カードを追加', ko: '카드 추가', de: 'Karte hinzufügen', fr: 'Ajouter une carte', es: 'Añadir tarjeta', pt: 'Adicionar cartão', it: 'Aggiungi carta'));
    await type(tr(zh: '正面', en: 'Front', zht: '正面', ja: '表', ko: '앞면', de: 'Vorderseite', fr: 'Recto', es: 'Anverso', pt: 'Frente', it: 'Fronte'), tr(zh: '高尔基体', en: 'Golgi apparatus', zht: '高基氏體', ja: 'ゴルジ体', ko: '골지체', de: 'Golgi-Apparat', fr: 'Appareil de Golgi', es: 'Aparato de Golgi', pt: 'Complexo de Golgi', it: 'Apparato di Golgi'));
    await type(tr(zh: '背面', en: 'Back', zht: '背面', ja: '裏', ko: '뒷면', de: 'Rückseite', fr: 'Verso', es: 'Reverso', pt: 'Verso', it: 'Retro'), tr(zh: '加工和包装蛋白质', en: 'Packages proteins', zht: '加工與包裝蛋白質', ja: 'タンパク質を加工・梱包', ko: '단백질 가공·포장', de: 'Verpackt Proteine', fr: 'Emballe les protéines', es: 'Empaqueta proteínas', pt: 'Embala proteínas', it: 'Impacchetta le proteine'));
    await tapText(tr(zh: '保存卡片', en: 'Save card', zht: '儲存卡片', ja: 'カードを保存', ko: '카드 저장', de: 'Karte speichern', fr: 'Enregistrer la carte', es: 'Guardar tarjeta', pt: 'Salvar cartão', it: 'Salva carta'));
    await back();
    final golgi = bioDeck.cards.last;
    final good80 = golgi.previewInterval(Rating.good, today(), store.scheduler);
    final good80Exp = _ivl(_s0[Rating.good]!, 0.80);
    check((good80 - good80Exp).abs() <= good80Exp * 0.15 + 0.5 && good80 > goodShown,
        'R13 at 80 % a new card\'s Good = $good80 d (independent ${good80Exp.toStringAsFixed(2)}; was $goodShown d at 90 %)');
    await tapText(tr(zh: '开始复习', en: 'Start review', zht: '開始複習', ja: '復習を始める', ko: '복습 시작', de: 'Lernen starten', fr: 'Commencer la révision', es: 'Empezar repaso', pt: 'Começar revisão', it: 'Inizia ripasso'));
    // Due cards of this deck: the relearned one (if due) plus the new card.
    for (var i = 0; i < 4 && find.text(golgi.front).evaluate().isEmpty; i++) {
      await tapText(tr(zh: '显示答案', en: 'Reveal answer', zht: '顯示答案', ja: '答えを見る', ko: '답 보기', de: 'Antwort zeigen', fr: 'Voir la réponse', es: 'Mostrar respuesta', pt: 'Mostrar resposta', it: 'Mostra risposta'));
      await tapText(ratingLabel(Rating.good));
    }
    await tapText(tr(zh: '显示答案', en: 'Reveal answer', zht: '顯示答案', ja: '答えを見る', ko: '답 보기', de: 'Antwort zeigen', fr: 'Voir la réponse', es: 'Mostrar respuesta', pt: 'Mostrar resposta', it: 'Mostra risposta'));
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
    check(find.textContaining(tr(zh: '3 张可导入 · 跳过 1 行', en: '3 cards ready · 1 skipped', zht: '3 張可匯入 · 略過 1 列', ja: '3枚を読み込めます · 1行スキップ', ko: '3장 준비됨 · 1줄 건너뜀', de: '3 Karten bereit · 1 übersprungen', fr: '3 cartes prêtes · lignes ignorées : 1', es: '3 tarjetas listas · filas omitidas: 1', pt: '3 cartões prontos · linhas ignoradas: 1', it: '3 carte pronte · righe saltate: 1')).evaluate().isNotEmpty, 'R14 preview: 3 ready, 1 skipped');
    check(find.text('gracias, amigo').evaluate().isNotEmpty, 'R14 quoted comma kept inside the field');
    check(find.text(tr(zh: '合并到', en: 'Merge into', zht: '合併到', ja: '統合先', ko: '합칠 덱', de: 'Zusammenführen in', fr: 'Fusionner dans', es: 'Combinar en', pt: 'Juntar em', it: 'Unisci in')).evaluate().isNotEmpty, 'R14 at the free limit the import offers a merge');
    await binding.takeScreenshot('e2e-14-import-preview');
    await tapText(bio, last: true);
    final bioBefore = bioDeck.cards.length;
    await tapText(tr(zh: '导入到「$bio」', en: 'Import into $bio', zht: '匯入到「$bio」', ja: '「$bio」に読み込む', ko: '‘$bio’에 가져오기', de: 'In „$bio“ importieren', fr: 'Importer dans « $bio »', es: 'Importar en «$bio»', pt: 'Importar para “$bio”', it: 'Importa in «$bio»'));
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
    await tapText(tr(zh: '用 Pro 新建牌组', en: 'Create new deck with Pro', zht: '用 Pro 建立新牌組', ja: 'Pro で新しいデッキを作成', ko: 'Pro로 새 덱 만들기', de: 'Neuen Stapel mit Pro anlegen', fr: 'Créer un paquet avec Pro', es: 'Crear mazo nuevo con Pro', pt: 'Criar baralho novo com o Pro', it: 'Crea un nuovo mazzo con Pro'));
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
    check(find.textContaining(tr(zh: '没有读到任何卡片', en: 'No cards were found', zht: '沒有讀到任何卡片', ja: 'カードが見つかりません', ko: '카드를 찾지 못했습니다', de: 'Keine Karten gefunden', fr: 'Aucune carte trouvée', es: 'No se encontraron tarjetas', pt: 'Nenhum cartão encontrado', it: 'Nessuna carta trovata')).evaluate().isNotEmpty, 'R15 a file without two columns says why');
    await binding.takeScreenshot('e2e-15-import-error');
    nav().pop();
    await settle(t, 800);
    final fake = File('${dir.path}/broken.apkg');
    await fake.writeAsBytes(List<int>.generate(4096, (i) => (i * 37) % 251));
    nav().push(MaterialPageRoute(builder: (_) => ImportScreen(store: store, pick: () => parseImportFile(fake.path, 'broken.apkg'))));
    await settle(t, 1500);
    await tapText('Anki .apkg');
    await settle(t, 2000);
    check(find.textContaining(tr(zh: '不是一个有效的 Anki 牌组包', en: 'not a valid Anki deck package', zht: '不是有效的 Anki 牌組包', ja: '有効な Anki デッキパッケージ', ko: '올바른 Anki 덱 패키지', de: 'kein gültiges Anki-Stapelpaket', fr: 'pas un paquet Anki valide', es: 'un paquete de mazo de Anki válido', pt: 'um pacote de baralho Anki válido', it: 'un pacchetto di mazzo Anki valido')).evaluate().isNotEmpty, 'R15 a broken .apkg says so');
    nav().pop();
    await settle(t, 800);

    // ================================================================ R21 (free part)
    await t.tap(find.byTooltip(tr(zh: '更多', en: 'More', zht: '更多', ja: 'その他', ko: '더 보기', de: 'Mehr', fr: 'Plus', es: 'Más', pt: 'Mais', it: 'Altro')).first);
    await settle(t, 800);
    await tapText(tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'), last: true);
    await tapText(tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro について', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'));
    check(paywallOpen(), 'R21 Settings "Explore Pro" opens the paywall');
    await closePaywall();
    await tapText(tr(zh: '间隔重复原理', en: 'How spaced repetition works', zht: '間隔重複的原理', ja: '間隔反復のしくみ', ko: '간격 반복의 원리', de: 'So funktioniert verteiltes Lernen', fr: 'Comment marche la répétition espacée', es: 'Cómo funciona la repetición espaciada', pt: 'Como funciona a repetição espaçada', it: 'Come funziona la ripetizione dilazionata'));
    check(find.textContaining('FSRS').evaluate().isNotEmpty, 'R21 "How spaced repetition works" explains FSRS');
    await back();
    await tapText(tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'));
    check(find.byType(SelectableText).evaluate().isNotEmpty, 'R21 privacy policy opens');
    await back();
    await tapText(tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Info'));
    check(find.byType(SelectableText).evaluate().isNotEmpty, 'R21 About opens');
    await back();
    clearToasts();
    await settle(t, 500);
    await tapText(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'));
    check(await waitFor(t, find.byType(SnackBar), seconds: 8), 'R21 Restore purchases gives visible feedback');
    await settle(t, 6500);
    await binding.takeScreenshot('e2e-21-restore');
    clearToasts();

    // ================================================================ R16
    // Synthetic unlock: PurchaseService.onUnlocked calls exactly this.
    store.unlockPro();
    await settle(t, 1000);
    check(find.textContaining(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '잠금 해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato')).evaluate().isNotEmpty, 'R16 Settings Pro card says unlocked');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1000);
    await tapText(tr(zh: '新建牌组', en: 'Add a deck', zht: '新增牌組', ja: 'デッキを追加', ko: '덱 추가', de: 'Stapel hinzufügen', fr: 'Ajouter un paquet', es: 'Añadir mazo', pt: 'Adicionar baralho', it: 'Aggiungi mazzo'));
    check(!paywallOpen(), 'R16 Pro: a 3rd deck is allowed');
    final spanish = tr(zh: '西班牙语', en: 'Spanish', zht: '西班牙文', ja: 'スペイン語', ko: '스페인어', de: 'Spanisch', fr: 'Espagnol', es: 'Castellano', pt: 'Espanhol', it: 'Spagnolo');
    await type(tr(zh: '牌组名称', en: 'Deck name', zht: '牌組名稱', ja: 'デッキ名', ko: '덱 이름', de: 'Name des Stapels', fr: 'Nom du paquet', es: 'Nombre del mazo', pt: 'Nome do baralho', it: 'Nome del mazzo'), spanish);
    await tapText(tr(zh: '创建牌组', en: 'Create deck', zht: '建立牌組', ja: 'デッキを作成', ko: '덱 만들기', de: 'Stapel erstellen', fr: 'Créer le paquet', es: 'Crear mazo', pt: 'Criar baralho', it: 'Crea mazzo'), last: true);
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
      check(find.textContaining(tr(zh: '3 张可导入', en: '3 cards ready', zht: '3 張可匯入', ja: '3枚を読み込めます', ko: '3장 준비됨', de: '3 Karten bereit', fr: '3 cartes prêtes', es: '3 tarjetas listas', pt: '3 cartões prontos', it: '3 carte pronte')).evaluate().isNotEmpty && find.textContaining('Anki').evaluate().isNotEmpty,
          'R17 .apkg preview: 3 cards, Anki');
      final nameField = find.widgetWithText(TextField, tr(zh: '牌组名称', en: 'Deck name', zht: '牌組名稱', ja: 'デッキ名', ko: '덱 이름', de: 'Name des Stapels', fr: 'Nom du paquet', es: 'Nombre del mazo', pt: 'Nome do baralho', it: 'Nome del mazzo'));
      check(nameField.evaluate().isNotEmpty && t.widget<TextField>(nameField.first).controller!.text == 'Kana',
          'R17 deck name taken from the collection ("Kana")');
      await binding.takeScreenshot('e2e-17-apkg-preview');
      await tapText(tr(zh: '导入 3 张卡片', en: 'Import 3 cards', zht: '匯入 3 張卡片', ja: 'カード3枚を読み込む', ko: '카드 3장 가져오기', de: '3 Karten importieren', fr: 'Importer 3 cartes', es: 'Importar 3 tarjetas', pt: 'Importar 3 cartões', it: 'Importa 3 carte'));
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
    await tapText(tr(zh: '管理牌组', en: 'Manage decks', zht: '管理牌組', ja: 'デッキを管理', ko: '덱 관리', de: 'Stapel verwalten', fr: 'Gérer les paquets', es: 'Gestionar mazos', pt: 'Gerenciar baralhos', it: 'Gestisci mazzi'), last: true);
    final lastDeck = find.text('Extra deck 10');
    await t.ensureVisible(lastDeck);
    await settle(t, 500);
    check(lastDeck.evaluate().isNotEmpty && t.getRect(lastDeck).bottom < t.getSize(find.byType(MaterialApp)).height,
        'R18 the manage sheet scrolls to the last of ${store.decks.length} decks');
    await binding.takeScreenshot('e2e-18-manage');
    final row = find.ancestor(of: lastDeck, matching: find.byType(Row)).first;
    await t.tap(find.descendant(of: row, matching: find.byIcon(Icons.edit_outlined)));
    await settle(t, 1000);
    await type(tr(zh: '牌组名称', en: 'Deck name', zht: '牌組名稱', ja: 'デッキ名', ko: '덱 이름', de: 'Name des Stapels', fr: 'Nom du paquet', es: 'Nombre del mazo', pt: 'Nome do baralho', it: 'Nome del mazzo'), 'Extra deck ten');
    await tapText(tr(zh: '保存', en: 'Save', zht: '儲存', ja: '保存', ko: '저장', de: 'Speichern', fr: 'Enregistrer', es: 'Guardar', pt: 'Salvar', it: 'Salva'), last: true);
    check(store.decks.any((d) => d.name == 'Extra deck ten') && !store.decks.any((d) => d.name == 'Extra deck 10'), 'R18 rename from the manage sheet');
    final row2 = find.ancestor(of: find.text('Extra deck ten'), matching: find.byType(Row)).first;
    await t.ensureVisible(row2);
    await t.tap(find.descendant(of: row2, matching: find.byIcon(Icons.delete_outline)));
    await settle(t, 1000);
    check(find.text(tr(zh: '删除 0 张卡片', en: 'Delete 0 cards', zht: '刪除 0 張卡片', ja: 'カード0枚を削除', ko: '카드 0장 삭제', de: '0 Karten löschen', fr: 'Supprimer 0 cartes', es: 'Eliminar 0 tarjetas', pt: 'Apagar 0 cartões', it: 'Elimina 0 carte')).evaluate().isNotEmpty, 'R18 delete confirms with the card count');
    await tapText(tr(zh: '删除 0 张卡片', en: 'Delete 0 cards', zht: '刪除 0 張卡片', ja: 'カード0枚を削除', ko: '카드 0장 삭제', de: '0 Karten löschen', fr: 'Supprimer 0 cartes', es: 'Eliminar 0 tarjetas', pt: 'Apagar 0 cartões', it: 'Elimina 0 carte'));
    check(!store.decks.any((d) => d.name == 'Extra deck ten'), 'R18 deck deleted');
    nav().popUntil((r) => r.isFirst);
    await settle(t, 1000);
    for (final d in store.decks.where((d) => d.name.startsWith('Extra deck')).toList()) {
      store.deleteDeck(d);
    }
    await settle(t, 800);

    // ================================================================ R19
    await tapText(spanish);
    await tapText(tr(zh: '重命名牌组', en: 'Rename deck', zht: '重新命名牌組', ja: 'デッキ名を変更', ko: '덱 이름 변경', de: 'Stapel umbenennen', fr: 'Renommer le paquet', es: 'Renombrar mazo', pt: 'Renomear baralho', it: 'Rinomina mazzo'));
    final espanol = tr(zh: '西语', en: 'Español', zht: '西語', ja: 'Español', ko: 'Español', de: 'Español', fr: 'Español', es: 'Español', pt: 'Español', it: 'Español');
    await type(tr(zh: '牌组名称', en: 'Deck name', zht: '牌組名稱', ja: 'デッキ名', ko: '덱 이름', de: 'Name des Stapels', fr: 'Nom du paquet', es: 'Nombre del mazo', pt: 'Nome do baralho', it: 'Nome del mazzo'), espanol);
    await tapText(tr(zh: '保存', en: 'Save', zht: '儲存', ja: '保存', ko: '저장', de: 'Speichern', fr: 'Enregistrer', es: 'Guardar', pt: 'Salvar', it: 'Salva'), last: true);
    check(store.decks.any((d) => d.name == espanol) && find.text(espanol).evaluate().isNotEmpty, 'R19 deck renamed to "$espanol"');
    await tapText(tr(zh: '删除牌组', en: 'Delete deck', zht: '刪除牌組', ja: 'デッキを削除', ko: '덱 삭제', de: 'Stapel löschen', fr: 'Supprimer le paquet', es: 'Eliminar mazo', pt: 'Apagar baralho', it: 'Elimina mazzo'));
    await tapText(tr(zh: '删除 0 张卡片', en: 'Delete 0 cards', zht: '刪除 0 張卡片', ja: 'カード0枚を削除', ko: '카드 0장 삭제', de: '0 Karten löschen', fr: 'Supprimer 0 cartes', es: 'Eliminar 0 tarjetas', pt: 'Apagar 0 cartões', it: 'Elimina 0 carte'));
    check(!store.decks.any((d) => d.name == espanol), 'R19 deck deleted');
    check(find.text(tr(zh: '今天的复习', en: 'Today’s review', zht: '今天的複習', ja: '今日の復習', ko: '오늘의 복습', de: 'Heute lernen', fr: 'Révision du jour', es: 'Repaso de hoy', pt: 'Revisão de hoje', it: 'Ripasso di oggi')).evaluate().isNotEmpty, 'R19 deleting the open deck returns home');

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
      await tapText(tr(zh: '开始复习', en: 'Start review', zht: '開始複習', ja: '復習を始める', ko: '복습 시작', de: 'Lernen starten', fr: 'Commencer la révision', es: 'Empezar repaso', pt: 'Começar revisão', it: 'Inizia ripasso'));
      await tapText(tr(zh: '显示答案', en: 'Reveal answer', zht: '顯示答案', ja: '答えを見る', ko: '답 보기', de: 'Antwort zeigen', fr: 'Voir la réponse', es: 'Mostrar respuesta', pt: 'Mostrar resposta', it: 'Mostra risposta'));
      await binding.takeScreenshot('e2e-22-dark-review');
      await finishSession(Rating.easy);
      await binding.takeScreenshot('e2e-22-dark-done');
      nav().popUntil((r) => r.isFirst);
      await settle(t, 1000);
    }
    binding.platformDispatcher.clearPlatformBrightnessTestValue();
    await settle(t, 1000);

    // ================================================================ R23
    await t.tap(find.byTooltip(tr(zh: '更多', en: 'More', zht: '更多', ja: 'その他', ko: '더 보기', de: 'Mehr', fr: 'Plus', es: 'Más', pt: 'Mais', it: 'Altro')).first);
    await settle(t, 800);
    await tapText(tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'), last: true);
    await tapText(tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'));
    // Switch to the "other" language (English, or Simplified Chinese when
    // the run is in English), check the home changed, then switch back to
    // the run's own language by its native label.
    final other = lang == 'en' ? 'zh' : 'en';
    final oz = other == 'zh';
    await tapText(AppLanguage.label(other), last: true);
    await settle(t, 2000);
    check(find.text(oz ? '今天的复习' : 'Today’s review').evaluate().isNotEmpty, 'R23 the whole app switched language at once');
    await binding.takeScreenshot('e2e-23-language');
    await t.tap(find.byTooltip(oz ? '更多' : 'More').first);
    await settle(t, 800);
    await tapText(oz ? '设置' : 'Settings', last: true);
    await tapText(oz ? '语言' : 'Language');
    await tapText(AppLanguage.label(lang), last: true);
    await settle(t, 2000);
    check(find.text(tr(zh: '今天的复习', en: 'Today’s review', zht: '今天的複習', ja: '今日の復習', ko: '오늘의 복습', de: 'Heute lernen', fr: 'Révision du jour', es: 'Repaso de hoy', pt: 'Revisão de hoje', it: 'Ripasso di oggi')).evaluate().isNotEmpty, 'R23 and back');

    debugPrint('E2E SUMMARY: ${failures.isEmpty ? 'ALL PASS' : 'FAILED ${failures.length}: ${failures.join(' | ')}'}');
    expect(failures, isEmpty);
  });
}
