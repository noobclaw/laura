import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../dates.dart';
import '../import_deck.dart';
import '../models.dart';
import '../store.dart';
import 'deck_screen.dart';
import 'import_screen.dart';
import 'paywall_screen.dart';
import 'rc_tokens.dart';
import 'rc_widgets.dart';
import 'review_screen.dart';
import 'settings_screen.dart';

/// "Tuesday, 8 December" / "12月8日，星期二" — see dates.dart.
String rcDateLine(DateTime d) => longDateLine(d);

/// Mean FSRS retrievability of today's due cards that already have a memory
/// state. Null when every due card is new (nothing to predict yet).
double? predictedRecall(Iterable<Flashcard> due, RemcardStore store, int today) {
  final fsrs = store.scheduler;
  var sum = 0.0;
  var n = 0;
  for (final c in due) {
    if (c.isNew || c.lastReviewDay == null) continue;
    sum += fsrs.retrievability(c.stability, math.max(0, today - c.lastReviewDay!));
    n++;
  }
  return n == 0 ? null : sum / n;
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.store, this.dayChange});

  final RemcardStore store;
  final Listenable? dayChange;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      body: ListenableBuilder(
        listenable: dayChange == null ? store : Listenable.merge([store, dayChange!]),
        builder: (context, _) {
          if (!store.loaded) {
            return Center(child: CircularProgressIndicator(color: c.accent));
          }
          final now = DateTime.now();
          final today = epochDayOf(now);
          final due = [for (final d in store.decks) ...d.dueCards(today)];
          final recall = predictedRecall(due, store, today);
          return SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(store: store),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    children: [
                      Text(rcDateLine(now), style: RcText.small(c).copyWith(fontSize: 14)),
                      const SizedBox(height: 4),
                      Text(tr(zh: '今天的复习', en: 'Today’s review', zht: '今天的複習', ja: '今日の復習', ko: '오늘의 복습', de: 'Heute lernen', fr: 'Révision du jour', es: 'Repaso de hoy', pt: 'Revisão de hoje', it: 'Ripasso di oggi'), style: RcText.page(c)),
                      const SizedBox(height: 24),
                      Center(
                        child: DeckStack(
                          due: due.length,
                          recall: recall ?? store.desiredRetention,
                          recallIsTarget: recall == null,
                        ),
                      ),
                      const SizedBox(height: 28),
                      if (store.decks.isEmpty)
                        _EmptyDecks(store: store)
                      else ...[
                        Row(children: [
                          Expanded(child: Text(tr(zh: '我的牌组', en: 'Your decks', zht: '我的牌組', ja: 'デッキ', ko: '내 덱', de: 'Deine Stapel', fr: 'Vos paquets', es: 'Tus mazos', pt: 'Seus baralhos', it: 'I tuoi mazzi'), style: RcText.section(c))),
                          RcLink(
                            label: tr(zh: '导入', en: 'Import', zht: '匯入', ja: '読み込む', ko: '가져오기', de: 'Importieren', fr: 'Importer', es: 'Importar', pt: 'Importar', it: 'Importa'),
                            icon: Icons.file_download_outlined,
                            onPressed: () => openImport(context, store),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        for (final d in store.decks)
                          _DeckRow(
                            deck: d,
                            today: today,
                            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => DeckScreen(store: store, deck: d, dayChange: dayChange),
                            )),
                          ),
                        const SizedBox(height: 14),
                        Text(
                          tr(
                            zh: '${store.decks.length} 个牌组 · 所有卡片都在本机',
                            en: '${store.decks.length} ${store.decks.length == 1 ? 'deck' : 'decks'} · Everything stays on this device',
                            zht: '${store.decks.length} 個牌組 · 所有卡片都在本機',
                            ja: 'デッキ${store.decks.length}個 · すべてこの端末内',
                            ko: '덱 ${store.decks.length}개 · 모두 이 기기에 보관',
                            de: '${store.decks.length} Stapel · alles bleibt auf diesem Gerät',
                            fr: '${store.decks.length} ${store.decks.length <= 1 ? 'paquet' : 'paquets'} · tout reste sur cet appareil',
                            es: '${store.decks.length} ${store.decks.length == 1 ? 'mazo' : 'mazos'} · todo queda en este dispositivo',
                            pt: '${store.decks.length} ${store.decks.length == 1 ? 'baralho' : 'baralhos'} · tudo fica neste aparelho',
                            it: '${store.decks.length} ${store.decks.length == 1 ? 'mazzo' : 'mazzi'} · tutto resta su questo dispositivo',
                          ),
                          style: RcText.small(c),
                        ),
                      ],
                    ],
                  ),
                ),
                if (store.decks.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
                    child: RcButton(
                      icon: due.isEmpty ? Icons.check : Icons.arrow_forward,
                      label: due.isEmpty
                          ? tr(zh: '今天都复习完了', en: 'All caught up today', zht: '今天都複習完了', ja: '今日の復習は完了', ko: '오늘 복습 끝', de: 'Für heute alles erledigt', fr: 'Tout est révisé pour aujourd’hui', es: 'Todo repasado por hoy', pt: 'Tudo revisado por hoje', it: 'Tutto ripassato per oggi')
                          : tr(zh: '复习 ${due.length} 张卡片', en: 'Review ${due.length} ${due.length == 1 ? 'card' : 'cards'}', zht: '複習 ${due.length} 張卡片', ja: '${due.length}枚を復習', ko: '카드 ${due.length}장 복습', de: '${due.length} ${due.length == 1 ? 'Karte' : 'Karten'} lernen', fr: 'Réviser ${due.length} ${due.length <= 1 ? 'carte' : 'cartes'}', es: 'Repasar ${due.length} ${due.length == 1 ? 'tarjeta' : 'tarjetas'}', pt: 'Revisar ${due.length} ${due.length == 1 ? 'cartão' : 'cartões'}', it: 'Ripassa ${due.length} ${due.length == 1 ? 'carta' : 'carte'}'),
                      onPressed: due.isEmpty
                          ? null
                          : () => Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => ReviewScreen(
                                  store: store,
                                  decks: store.decks.where((d) => d.dueCount(today) > 0).toList(),
                                  title: tr(zh: '今天的复习', en: 'Today’s review', zht: '今天的複習', ja: '今日の復習', ko: '오늘의 복습', de: 'Heute lernen', fr: 'Révision du jour', es: 'Repaso de hoy', pt: 'Revisão de hoje', it: 'Ripasso di oggi'),
                                ),
                              )),
                    ),
                  ),
                if (store.decks.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        RcLink(
                          label: tr(zh: '新建牌组', en: 'Add a deck', zht: '新增牌組', ja: 'デッキを追加', ko: '덱 추가', de: 'Stapel hinzufügen', fr: 'Ajouter un paquet', es: 'Añadir mazo', pt: 'Adicionar baralho', it: 'Aggiungi mazzo'),
                          icon: Icons.add,
                          color: c.muted,
                          onPressed: () => addDeck(context, store),
                        ),
                        const SizedBox(width: 18),
                        RcLink(
                          label: tr(zh: '管理牌组', en: 'Manage decks', zht: '管理牌組', ja: 'デッキを管理', ko: '덱 관리', de: 'Stapel verwalten', fr: 'Gérer les paquets', es: 'Gestionar mazos', pt: 'Gerenciar baralhos', it: 'Gestisci mazzi'),
                          color: c.muted,
                          onPressed: () => manageDecks(context, store),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.store});

  final RemcardStore store;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 10, 0),
      child: Row(
        children: [
          Icon(Icons.filter_none, color: c.accent, size: 24),
          const SizedBox(width: 10),
          Expanded(child: Text(tr(zh: '记得', en: 'Remcard', zht: 'Remcard', ja: 'Remcard', ko: 'Remcard', de: 'Remcard', fr: 'Remcard', es: 'Remcard', pt: 'Remcard', it: 'Remcard'), style: nunito(24, FontWeight.w600, color: c.ink))),
          PopupMenuButton<String>(
            tooltip: tr(zh: '更多', en: 'More', zht: '更多', ja: 'その他', ko: '더 보기', de: 'Mehr', fr: 'Plus', es: 'Más', pt: 'Mais', it: 'Altro'),
            icon: Icon(Icons.more_horiz, color: c.muted),
            color: c.paper,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RcRadius.control)),
            onSelected: (v) {
              switch (v) {
                case 'settings':
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => RcSettingsScreen(store: store)));
                case 'manage':
                  manageDecks(context, store);
                case 'import':
                  openImport(context, store);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'settings', child: Text(tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'))),
              PopupMenuItem(value: 'manage', child: Text(tr(zh: '管理牌组', en: 'Manage decks', zht: '管理牌組', ja: 'デッキを管理', ko: '덱 관리', de: 'Stapel verwalten', fr: 'Gérer les paquets', es: 'Gestionar mazos', pt: 'Gerenciar baralhos', it: 'Gestisci mazzi'))),
              PopupMenuItem(value: 'import', child: Text(tr(zh: '导入牌组', en: 'Import a deck', zht: '匯入牌組', ja: 'デッキを読み込む', ko: '덱 가져오기', de: 'Stapel importieren', fr: 'Importer un paquet', es: 'Importar mazo', pt: 'Importar baralho', it: 'Importa mazzo'))),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeckRow extends StatelessWidget {
  const _DeckRow({required this.deck, required this.today, required this.onTap});

  final Deck deck;
  final int today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final due = deck.dueCount(today);
    return Semantics(
      button: true,
      label: '${deck.name}, ${tr(zh: '$due 张待复习', en: '$due due', zht: '$due 張待複習', ja: '復習 $due枚', ko: '복습 $due장', de: '$due fällig', fr: '$due à revoir', es: '$due pendientes', pt: '$due pendentes', it: '$due da ripassare')}',
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(
            children: [
              const DeckCover(),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(deck.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: RcText.item(c)),
                    const SizedBox(height: 6),
                    Text(
                      tr(zh: '$due 张待复习 · 共 ${deck.cards.length} 张',
                          en: '$due due · ${deck.cards.length} ${deck.cards.length == 1 ? 'card' : 'cards'}',
                          zht: '$due 張待複習 · 共 ${deck.cards.length} 張',
                          ja: '復習 $due枚 · 全${deck.cards.length}枚',
                          ko: '복습 $due장 · 총 ${deck.cards.length}장',
                          de: '$due fällig · ${deck.cards.length} ${deck.cards.length == 1 ? 'Karte' : 'Karten'}',
                          fr: '$due à revoir · ${deck.cards.length} ${deck.cards.length <= 1 ? 'carte' : 'cartes'}',
                          es: '$due pendientes · ${deck.cards.length} ${deck.cards.length == 1 ? 'tarjeta' : 'tarjetas'}',
                          pt: '$due pendentes · ${deck.cards.length} ${deck.cards.length == 1 ? 'cartão' : 'cartões'}',
                          it: '$due da ripassare · ${deck.cards.length} ${deck.cards.length == 1 ? 'carta' : 'carte'}'),
                      style: RcText.small(c).copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text('$due', style: nunito(28, FontWeight.w700, color: due > 0 ? c.ink : c.muted, tabular: true)),
              const SizedBox(width: 10),
              Icon(Icons.chevron_right, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small deck cover: paper tile with a soft offset copy behind it.
class DeckCover extends StatelessWidget {
  const DeckCover({super.key, this.size = 46});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return SizedBox(
      width: size + 3,
      height: size + 3,
      child: Stack(children: [
        Positioned(
          left: 3,
          top: 3,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(RcRadius.control)),
          ),
        ),
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: c.paper,
            borderRadius: BorderRadius.circular(RcRadius.control),
            border: Border.all(color: c.line),
          ),
          child: Icon(Icons.filter_none, size: size * .42, color: c.ink),
        ),
      ]),
    );
  }
}

/// The signature graphic: today's due cards as a physical stack. Layer
/// count = ceil(due / 4), at most eight; the front card prints the exact
/// count and a thin arc shows predicted recall (FSRS). Shrinks with the data.
class DeckStack extends StatelessWidget {
  const DeckStack({super.key, required this.due, required this.recall, this.recallIsTarget = false, this.width = 236});

  final int due;
  final double recall;
  final bool recallIsTarget;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final layers = due == 0 ? 0 : math.min(8, (due / 4).ceil());
    final cardW = width * .92;
    final cardH = cardW * .72;
    final ring = width * .33;
    return Semantics(
      label: tr(
        zh: '今天 $due 张待复习，预测记忆保持率 ${(recall * 100).round()}%',
        en: '$due cards due today, predicted recall ${(recall * 100).round()} percent',
        zht: '今天 $due 張待複習,預測記憶保持率 ${(recall * 100).round()}%',
        ja: '今日の復習 $due枚、予測想起率 ${(recall * 100).round()}パーセント',
        ko: '오늘 복습할 카드 $due장, 예상 기억률 ${(recall * 100).round()}퍼센트',
        de: 'Heute $due Karten fällig, erwartete Erinnerung ${(recall * 100).round()} Prozent',
        fr: '$due cartes à revoir aujourd’hui, rappel prévu ${(recall * 100).round()} pour cent',
        es: '$due tarjetas para hoy, recuerdo previsto ${(recall * 100).round()} por ciento',
        pt: '$due cartões para hoje, lembrança prevista de ${(recall * 100).round()} por cento',
        it: '$due carte da ripassare oggi, ricordo previsto ${(recall * 100).round()} per cento',
      ),
      child: Column(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: layers.toDouble()),
            duration: const Duration(milliseconds: 280),
            builder: (context, l, _) => SizedBox(
              width: width,
              height: cardH + 8 * 4.5 + ring * .25,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var i = l.ceil(); i >= 1; i--)
                    Positioned(
                      left: 2.0 + i * .6,
                      top: ring * .25 + i * 4.5,
                      child: Opacity(
                        opacity: (l - i + 1).clamp(0, 1).toDouble(),
                        child: Container(
                          width: cardW - i * 1.2,
                          height: cardH,
                          decoration: BoxDecoration(
                            color: c.paper,
                            borderRadius: BorderRadius.circular(RcRadius.sheet),
                            border: Border.all(color: c.line),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    top: ring * .25,
                    child: Container(
                      width: cardW,
                      height: cardH,
                      padding: EdgeInsets.fromLTRB(cardW * .13, cardH * .2, 16, 16),
                      decoration: BoxDecoration(
                        color: c.paper,
                        borderRadius: BorderRadius.circular(RcRadius.sheet),
                        border: Border.all(color: c.line),
                        boxShadow: [BoxShadow(color: c.ink.withValues(alpha: .06), offset: const Offset(0, 12), blurRadius: 30)],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            child: Text('$due', style: RcText.readout(c).copyWith(fontSize: width * .3)),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            due == 1 ? tr(zh: '张待复习', en: 'card due today', zht: '張待複習', ja: '枚の復習', ko: '장 복습 예정', de: 'Karte heute fällig', fr: 'carte à revoir', es: 'tarjeta para hoy', pt: 'cartão para hoje', it: 'carta da ripassare') : tr(zh: '张卡片待复习', en: 'cards due today', zht: '張卡片待複習', ja: '枚の復習', ko: '장 복습 예정', de: 'Karten heute fällig', fr: 'cartes à revoir', es: 'tarjetas para hoy', pt: 'cartões para hoje', it: 'carte da ripassare'),
                            style: sys(15, FontWeight.w400, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: _RecallRing(value: recall, size: ring),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            recallIsTarget
                ? tr(zh: '目标记忆保持率 · FSRS', en: 'Target recall · FSRS', zht: '目標記憶保持率 · FSRS', ja: '目標保持率 · FSRS', ko: '목표 기억률 · FSRS', de: 'Ziel-Behaltensrate · FSRS', fr: 'Rétention visée · FSRS', es: 'Retención objetivo · FSRS', pt: 'Retenção desejada · FSRS', it: 'Ritenzione obiettivo · FSRS')
                : tr(zh: '预测记忆保持率 · FSRS', en: 'Predicted recall · FSRS', zht: '預測記憶保持率 · FSRS', ja: '予測想起率 · FSRS', ko: '예상 기억률 · FSRS', de: 'Erwartete Erinnerung · FSRS', fr: 'Rappel prévu · FSRS', es: 'Recuerdo previsto · FSRS', pt: 'Lembrança prevista · FSRS', it: 'Ricordo previsto · FSRS'),
            style: RcText.small(c),
          ),
        ],
      ),
    );
  }
}

class _RecallRing extends StatelessWidget {
  const _RecallRing({required this.value, required this.size});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.clamp(0, 1).toDouble()),
      duration: const Duration(milliseconds: 280),
      builder: (context, v, _) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: c.bg, shape: BoxShape.circle),
        child: CustomPaint(
          painter: _ArcPainter(v, c.accent, c.line),
          child: Center(
            child: Text('${(v * 100).round()}%', style: nunito(size * .22, FontWeight.w700, color: c.ink, tabular: true)),
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.value, this.color, this.track);

  final double value;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(3, 3, size.width - 6, size.height - 6);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, p..color = track);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, p..color = color);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.value != value || old.color != color;
}

/// Working empty state: create, import, or try a small sample deck.
class _EmptyDecks extends StatelessWidget {
  const _EmptyDecks({required this.store});

  final RemcardStore store;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr(zh: '先放几张卡片进来', en: 'Start with a few cards', zht: '先放幾張卡片進來', ja: 'まずはカードを数枚', ko: '카드 몇 장으로 시작하세요', de: 'Fang mit ein paar Karten an', fr: 'Commencez par quelques cartes', es: 'Empieza con unas tarjetas', pt: 'Comece com alguns cartões', it: 'Inizia con qualche carta'), style: RcText.section(c)),
        const SizedBox(height: 6),
        Text(
          tr(zh: '新建一个牌组、导入 CSV / Anki 牌组，或者先用示例牌组试一轮。',
              en: 'Create a deck, import a CSV or Anki deck, or try one round with a sample deck.',
              zht: '新增一個牌組、匯入 CSV / Anki 牌組,或先用範例牌組試一輪。',
              ja: 'デッキを作るか、CSV や Anki のデッキを読み込むか、サンプルデッキで1回試してみましょう。',
              ko: '덱을 만들거나 CSV·Anki 덱을 가져오거나, 샘플 덱으로 한 번 해 보세요.',
              de: 'Erstelle einen Stapel, importiere eine CSV- oder Anki-Datei oder probier eine Runde mit einem Beispielstapel.',
              fr: 'Créez un paquet, importez un CSV ou un paquet Anki, ou essayez un tour avec un paquet d’exemple.',
              es: 'Crea un mazo, importa un CSV o un mazo de Anki, o prueba una ronda con un mazo de ejemplo.',
              pt: 'Crie um baralho, importe um CSV ou baralho do Anki, ou faça uma rodada com um baralho de exemplo.',
              it: 'Crea un mazzo, importa un CSV o un mazzo Anki, oppure prova un giro con un mazzo di esempio.'),
          style: RcText.body(c).copyWith(color: c.muted),
        ),
        const SizedBox(height: 18),
        RcButton(
          icon: Icons.play_arrow,
          label: tr(zh: '用示例牌组试一轮', en: 'Try a sample deck', zht: '用範例牌組試一輪', ja: 'サンプルで試す', ko: '샘플 덱으로 해 보기', de: 'Beispielstapel testen', fr: 'Essayer un paquet d’exemple', es: 'Probar un mazo de ejemplo', pt: 'Testar um baralho de exemplo', it: 'Prova un mazzo di esempio'),
          onPressed: () => store.importDeck(tr(zh: '示例 · 世界首都', en: 'Sample · World capitals', zht: '範例 · 世界首都', ja: 'サンプル · 世界の首都', ko: '샘플 · 세계의 수도', de: 'Beispiel · Hauptstädte', fr: 'Exemple · Capitales du monde', es: 'Ejemplo · Capitales del mundo', pt: 'Exemplo · Capitais do mundo', it: 'Esempio · Capitali del mondo'), sampleCards()),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: RcButton(secondary: true, icon: Icons.add, label: tr(zh: '新建牌组', en: 'New deck', zht: '新增牌組', ja: '新しいデッキ', ko: '새 덱', de: 'Neuer Stapel', fr: 'Nouveau paquet', es: 'Nuevo mazo', pt: 'Novo baralho', it: 'Nuovo mazzo'), onPressed: () => addDeck(context, store))),
          const SizedBox(width: 10),
          Expanded(child: RcButton(secondary: true, icon: Icons.file_download_outlined, label: tr(zh: '导入', en: 'Import', zht: '匯入', ja: '読み込む', ko: '가져오기', de: 'Importieren', fr: 'Importer', es: 'Importar', pt: 'Importar', it: 'Importa'), onPressed: () => openImport(context, store))),
        ]),
      ],
    );
  }
}

/// Opens the import screen, or the paywall when a new deck is not allowed
/// and there is no deck to merge into.
Future<void> openImport(BuildContext context, RemcardStore store) async {
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ImportScreen(store: store)));
}

/// Add-deck sheet with a name field and inline errors (empty / duplicate).
Future<void> addDeck(BuildContext context, RemcardStore store) async {
  if (store.atDeckLimit) {
    await showPaywall(context);
    return;
  }
  final name = await promptDeckName(context, store,
      title: tr(zh: '新建牌组', en: 'New deck', zht: '新增牌組', ja: '新しいデッキ', ko: '새 덱', de: 'Neuer Stapel', fr: 'Nouveau paquet', es: 'Nuevo mazo', pt: 'Novo baralho', it: 'Nuovo mazzo'), action: tr(zh: '创建牌组', en: 'Create deck', zht: '建立牌組', ja: 'デッキを作成', ko: '덱 만들기', de: 'Stapel erstellen', fr: 'Créer le paquet', es: 'Crear mazo', pt: 'Criar baralho', it: 'Crea mazzo'));
  if (name != null) store.addDeck(name);
}

Future<String?> promptDeckName(BuildContext context, RemcardStore store,
    {required String title, required String action, Deck? editing}) {
  final ctrl = TextEditingController(text: editing?.name ?? '');
  String? error;
  return rcSheet<String>(
    context,
    title: title,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void submit() {
          final n = ctrl.text.trim();
          if (n.isEmpty) {
            setState(() => error = tr(zh: '给牌组起个名字', en: 'Add a name for the deck', zht: '幫牌組取個名字', ja: 'デッキ名を入力してください', ko: '덱 이름을 입력하세요', de: 'Gib dem Stapel einen Namen', fr: 'Donnez un nom au paquet', es: 'Ponle un nombre al mazo', pt: 'Dê um nome ao baralho', it: 'Dai un nome al mazzo'));
            return;
          }
          final dup = store.decks.any((d) => d != editing && d.name.trim().toLowerCase() == n.toLowerCase());
          if (dup) {
            setState(() => error = tr(zh: '已经有同名牌组了', en: 'A deck with this name already exists', zht: '已經有同名的牌組了', ja: '同じ名前のデッキがあります', ko: '같은 이름의 덱이 이미 있습니다', de: 'Ein Stapel mit diesem Namen existiert schon', fr: 'Un paquet porte déjà ce nom', es: 'Ya existe un mazo con ese nombre', pt: 'Já existe um baralho com esse nome', it: 'Esiste già un mazzo con questo nome'));
            return;
          }
          Navigator.pop(ctx, n);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RcField(
              label: tr(zh: '牌组名称', en: 'Deck name', zht: '牌組名稱', ja: 'デッキ名', ko: '덱 이름', de: 'Name des Stapels', fr: 'Nom du paquet', es: 'Nombre del mazo', pt: 'Nome do baralho', it: 'Nome del mazzo'),
              controller: ctrl,
              autofocus: true,
              error: error,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => submit(),
            ),
            const SizedBox(height: 16),
            RcButton(label: action, onPressed: submit),
          ],
        );
      },
    ),
  );
}

/// Manage decks: rename or delete each deck (delete confirms with a count).
Future<void> manageDecks(BuildContext context, RemcardStore store) {
  return rcSheet<void>(
    context,
    title: tr(zh: '管理牌组', en: 'Manage decks', zht: '管理牌組', ja: 'デッキを管理', ko: '덱 관리', de: 'Stapel verwalten', fr: 'Gérer les paquets', es: 'Gestionar mazos', pt: 'Gerenciar baralhos', it: 'Gestisci mazzi'),
    builder: (ctx) => ListenableBuilder(
      listenable: store,
      builder: (ctx, _) {
        final c = RcColors.of(ctx);
        if (store.decks.isEmpty) {
          return Text(tr(zh: '还没有牌组。', en: 'No decks yet.', zht: '還沒有牌組。', ja: 'デッキはまだありません。', ko: '아직 덱이 없습니다.', de: 'Noch keine Stapel.', fr: 'Aucun paquet pour l’instant.', es: 'Aún no hay mazos.', pt: 'Ainda não há baralhos.', it: 'Ancora nessun mazzo.'), style: RcText.body(c));
        }
        return Column(
          children: [
            for (final d in store.decks)
              RcRow(
                title: d.name,
                subtitle: tr(zh: '${d.cards.length} 张卡片', en: '${d.cards.length} cards', zht: '${d.cards.length} 張卡片', ja: 'カード${d.cards.length}枚', ko: '카드 ${d.cards.length}장', de: '${d.cards.length} ${d.cards.length == 1 ? 'Karte' : 'Karten'}', fr: '${d.cards.length} ${d.cards.length <= 1 ? 'carte' : 'cartes'}', es: '${d.cards.length} ${d.cards.length == 1 ? 'tarjeta' : 'tarjetas'}', pt: '${d.cards.length} ${d.cards.length == 1 ? 'cartão' : 'cartões'}', it: '${d.cards.length} ${d.cards.length == 1 ? 'carta' : 'carte'}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: tr(zh: '重命名', en: 'Rename', zht: '重新命名', ja: '名前を変更', ko: '이름 변경', de: 'Umbenennen', fr: 'Renommer', es: 'Renombrar', pt: 'Renomear', it: 'Rinomina'),
                    icon: Icon(Icons.edit_outlined, color: c.ink),
                    onPressed: () async {
                      final n = await promptDeckName(ctx, store,
                          title: tr(zh: '重命名牌组', en: 'Rename deck', zht: '重新命名牌組', ja: 'デッキ名を変更', ko: '덱 이름 변경', de: 'Stapel umbenennen', fr: 'Renommer le paquet', es: 'Renombrar mazo', pt: 'Renomear baralho', it: 'Rinomina mazzo'), action: tr(zh: '保存', en: 'Save', zht: '儲存', ja: '保存', ko: '저장', de: 'Speichern', fr: 'Enregistrer', es: 'Guardar', pt: 'Salvar', it: 'Salva'), editing: d);
                      if (n != null) store.renameDeck(d, n);
                    },
                  ),
                  IconButton(
                    tooltip: tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Apagar', it: 'Elimina'),
                    icon: Icon(Icons.delete_outline, color: c.danger),
                    onPressed: () => confirmDeleteDeck(ctx, store, d),
                  ),
                ]),
              ),
          ],
        );
      },
    ),
  );
}

Future<bool> confirmDeleteDeck(BuildContext context, RemcardStore store, Deck deck) async {
  final c = RcColors.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr(zh: '删除「${deck.name}」？', en: 'Delete “${deck.name}”?', zht: '刪除「${deck.name}」?', ja: '「${deck.name}」を削除しますか?', ko: '‘${deck.name}’을(를) 삭제할까요?', de: '„${deck.name}“ löschen?', fr: 'Supprimer « ${deck.name} » ?', es: '¿Eliminar «${deck.name}»?', pt: 'Apagar “${deck.name}”?', it: 'Eliminare «${deck.name}»?')),
      content: Text(tr(
        zh: '牌组里的 ${deck.cards.length} 张卡片和复习记录都会删除，不能恢复。',
        en: 'This deletes its ${deck.cards.length} cards and their review history. This cannot be undone.',
        zht: '牌組裡的 ${deck.cards.length} 張卡片和複習紀錄都會刪除,無法復原。',
        ja: 'カード${deck.cards.length}枚と復習履歴が削除されます。元に戻せません。',
        ko: '카드 ${deck.cards.length}장과 복습 기록이 삭제되며 되돌릴 수 없습니다.',
        de: 'Damit werden die ${deck.cards.length} Karten und ihr Lernverlauf gelöscht. Das lässt sich nicht rückgängig machen.',
        fr: 'Ses ${deck.cards.length} cartes et leur historique de révision seront supprimés. Action irréversible.',
        es: 'Se eliminarán sus ${deck.cards.length} tarjetas y su historial de repaso. No se puede deshacer.',
        pt: 'Os ${deck.cards.length} cartões e o histórico de revisões serão apagados. Não dá para desfazer.',
        it: 'Verranno eliminate le sue ${deck.cards.length} carte e la cronologia dei ripassi. Non si può annullare.',
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(zh: '取消', en: 'Cancel', zht: '取消', ja: 'キャンセル', ko: '취소', de: 'Abbrechen', fr: 'Annuler', es: 'Cancelar', pt: 'Cancelar', it: 'Annulla'))),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: c.danger),
          child: Text(tr(zh: '删除 ${deck.cards.length} 张卡片', en: 'Delete ${deck.cards.length} cards', zht: '刪除 ${deck.cards.length} 張卡片', ja: 'カード${deck.cards.length}枚を削除', ko: '카드 ${deck.cards.length}장 삭제', de: '${deck.cards.length} Karten löschen', fr: 'Supprimer ${deck.cards.length} cartes', es: 'Eliminar ${deck.cards.length} tarjetas', pt: 'Apagar ${deck.cards.length} cartões', it: 'Elimina ${deck.cards.length} carte')),
        ),
      ],
    ),
  );
  if (ok == true) store.deleteDeck(deck);
  return ok == true;
}

/// A small sample deck so an empty app can be tried in one tap, written in
/// the app language.
List<ImportedCard> sampleCards() {
  final rows = _sampleCapitals[AppLanguage.effectiveCode] ?? _sampleCapitals['en']!;
  return [for (final (front, back) in rows) ImportedCard(front, back)];
}

const _sampleCapitals = <String, List<(String, String)>>{
  'en': [
    ('Capital of Australia', 'Canberra'), ('Capital of Canada', 'Ottawa'), ('Capital of Turkey', 'Ankara'),
    ('Capital of Brazil', 'Brasília'), ('Capital of New Zealand', 'Wellington'), ('Capital of Switzerland', 'Bern'),
    ('Capital of Morocco', 'Rabat'), ('Capital of Vietnam', 'Hanoi'),
  ],
  'zh': [
    ('澳大利亚的首都', '堪培拉'), ('加拿大的首都', '渥太华'), ('土耳其的首都', '安卡拉'), ('巴西的首都', '巴西利亚'),
    ('新西兰的首都', '惠灵顿'), ('瑞士的首都', '伯尔尼'), ('摩洛哥的首都', '拉巴特'), ('越南的首都', '河内'),
  ],
  'zht': [
    ('澳洲的首都', '坎培拉'), ('加拿大的首都', '渥太華'), ('土耳其的首都', '安卡拉'), ('巴西的首都', '巴西利亞'),
    ('紐西蘭的首都', '威靈頓'), ('瑞士的首都', '伯恩'), ('摩洛哥的首都', '拉巴特'), ('越南的首都', '河內'),
  ],
  'ja': [
    ('オーストラリアの首都', 'キャンベラ'), ('カナダの首都', 'オタワ'), ('トルコの首都', 'アンカラ'),
    ('ブラジルの首都', 'ブラジリア'), ('ニュージーランドの首都', 'ウェリントン'), ('スイスの首都', 'ベルン'),
    ('モロッコの首都', 'ラバト'), ('ベトナムの首都', 'ハノイ'),
  ],
  'ko': [
    ('호주의 수도', '캔버라'), ('캐나다의 수도', '오타와'), ('튀르키예의 수도', '앙카라'), ('브라질의 수도', '브라질리아'),
    ('뉴질랜드의 수도', '웰링턴'), ('스위스의 수도', '베른'), ('모로코의 수도', '라바트'), ('베트남의 수도', '하노이'),
  ],
  'de': [
    ('Hauptstadt von Australien', 'Canberra'), ('Hauptstadt von Kanada', 'Ottawa'), ('Hauptstadt der Türkei', 'Ankara'),
    ('Hauptstadt von Brasilien', 'Brasília'), ('Hauptstadt von Neuseeland', 'Wellington'),
    ('Hauptstadt der Schweiz', 'Bern'), ('Hauptstadt von Marokko', 'Rabat'), ('Hauptstadt von Vietnam', 'Hanoi'),
  ],
  'fr': [
    ("Capitale de l'Australie", 'Canberra'), ('Capitale du Canada', 'Ottawa'), ('Capitale de la Turquie', 'Ankara'),
    ('Capitale du Brésil', 'Brasília'), ('Capitale de la Nouvelle-Zélande', 'Wellington'),
    ('Capitale de la Suisse', 'Berne'), ('Capitale du Maroc', 'Rabat'), ('Capitale du Viêt Nam', 'Hanoï'),
  ],
  'es': [
    ('Capital de Australia', 'Canberra'), ('Capital de Canadá', 'Ottawa'), ('Capital de Turquía', 'Ankara'),
    ('Capital de Brasil', 'Brasilia'), ('Capital de Nueva Zelanda', 'Wellington'), ('Capital de Suiza', 'Berna'),
    ('Capital de Marruecos', 'Rabat'), ('Capital de Vietnam', 'Hanói'),
  ],
  'pt': [
    ('Capital da Austrália', 'Camberra'), ('Capital do Canadá', 'Ottawa'), ('Capital da Turquia', 'Ancara'),
    ('Capital do Brasil', 'Brasília'), ('Capital da Nova Zelândia', 'Wellington'), ('Capital da Suíça', 'Berna'),
    ('Capital do Marrocos', 'Rabat'), ('Capital do Vietnã', 'Hanói'),
  ],
  'it': [
    ("Capitale dell'Australia", 'Canberra'), ('Capitale del Canada', 'Ottawa'), ('Capitale della Turchia', 'Ankara'),
    ('Capitale del Brasile', 'Brasília'), ('Capitale della Nuova Zelanda', 'Wellington'),
    ('Capitale della Svizzera', 'Berna'), ('Capitale del Marocco', 'Rabat'), ('Capitale del Vietnam', 'Hanoi'),
  ],
};
