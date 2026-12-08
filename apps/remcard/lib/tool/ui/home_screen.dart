import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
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

/// "Tuesday, 8 December" / "12月8日，星期二".
String rcDateLine(DateTime d) {
  const enDays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  const enMonths = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
    'September', 'October', 'November', 'December'];
  const zhDays = ['一', '二', '三', '四', '五', '六', '日'];
  return tr(
    zh: '${d.month}月${d.day}日，星期${zhDays[d.weekday - 1]}',
    en: '${enDays[d.weekday - 1]}, ${d.day} ${enMonths[d.month - 1]}',
  );
}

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
                      Text(tr(zh: '今天的复习', en: 'Today’s review'), style: RcText.page(c)),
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
                          Expanded(child: Text(tr(zh: '我的牌组', en: 'Your decks'), style: RcText.section(c))),
                          RcLink(
                            label: tr(zh: '导入', en: 'Import'),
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
                          ? tr(zh: '今天都复习完了', en: 'All caught up today')
                          : tr(zh: '复习 ${due.length} 张卡片', en: 'Review ${due.length} ${due.length == 1 ? 'card' : 'cards'}'),
                      onPressed: due.isEmpty
                          ? null
                          : () => Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => ReviewScreen(
                                  store: store,
                                  decks: store.decks.where((d) => d.dueCount(today) > 0).toList(),
                                  title: tr(zh: '今天的复习', en: 'Today’s review'),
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
                          label: tr(zh: '新建牌组', en: 'Add a deck'),
                          icon: Icons.add,
                          color: c.muted,
                          onPressed: () => addDeck(context, store),
                        ),
                        const SizedBox(width: 18),
                        RcLink(
                          label: tr(zh: '管理牌组', en: 'Manage decks'),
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
          Expanded(child: Text(tr(zh: '记得', en: 'Remcard'), style: nunito(24, FontWeight.w600, color: c.ink))),
          PopupMenuButton<String>(
            tooltip: tr(zh: '更多', en: 'More'),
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
              PopupMenuItem(value: 'settings', child: Text(tr(zh: '设置', en: 'Settings'))),
              PopupMenuItem(value: 'manage', child: Text(tr(zh: '管理牌组', en: 'Manage decks'))),
              PopupMenuItem(value: 'import', child: Text(tr(zh: '导入牌组', en: 'Import a deck'))),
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
      label: '${deck.name}, ${tr(zh: '$due 张待复习', en: '$due due')}',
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
                          en: '$due due · ${deck.cards.length} ${deck.cards.length == 1 ? 'card' : 'cards'}'),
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
                            due == 1 ? tr(zh: '张待复习', en: 'card due today') : tr(zh: '张卡片待复习', en: 'cards due today'),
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
                ? tr(zh: '目标记忆保持率 · FSRS', en: 'Target recall · FSRS')
                : tr(zh: '预测记忆保持率 · FSRS', en: 'Predicted recall · FSRS'),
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
        Text(tr(zh: '先放几张卡片进来', en: 'Start with a few cards'), style: RcText.section(c)),
        const SizedBox(height: 6),
        Text(
          tr(zh: '新建一个牌组、导入 CSV / Anki 牌组，或者先用示例牌组试一轮。',
              en: 'Create a deck, import a CSV or Anki deck, or try one round with a sample deck.'),
          style: RcText.body(c).copyWith(color: c.muted),
        ),
        const SizedBox(height: 18),
        RcButton(
          icon: Icons.play_arrow,
          label: tr(zh: '用示例牌组试一轮', en: 'Try a sample deck'),
          onPressed: () => store.importDeck(tr(zh: '示例 · 世界首都', en: 'Sample · World capitals'), sampleCards()),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: RcButton(secondary: true, icon: Icons.add, label: tr(zh: '新建牌组', en: 'New deck'), onPressed: () => addDeck(context, store))),
          const SizedBox(width: 10),
          Expanded(child: RcButton(secondary: true, icon: Icons.file_download_outlined, label: tr(zh: '导入', en: 'Import'), onPressed: () => openImport(context, store))),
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
      title: tr(zh: '新建牌组', en: 'New deck'), action: tr(zh: '创建牌组', en: 'Create deck'));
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
            setState(() => error = tr(zh: '给牌组起个名字', en: 'Add a name for the deck'));
            return;
          }
          final dup = store.decks.any((d) => d != editing && d.name.trim().toLowerCase() == n.toLowerCase());
          if (dup) {
            setState(() => error = tr(zh: '已经有同名牌组了', en: 'A deck with this name already exists'));
            return;
          }
          Navigator.pop(ctx, n);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RcField(
              label: tr(zh: '牌组名称', en: 'Deck name'),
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
    title: tr(zh: '管理牌组', en: 'Manage decks'),
    builder: (ctx) => ListenableBuilder(
      listenable: store,
      builder: (ctx, _) {
        final c = RcColors.of(ctx);
        if (store.decks.isEmpty) {
          return Text(tr(zh: '还没有牌组。', en: 'No decks yet.'), style: RcText.body(c));
        }
        return Column(
          children: [
            for (final d in store.decks)
              RcRow(
                title: d.name,
                subtitle: tr(zh: '${d.cards.length} 张卡片', en: '${d.cards.length} cards'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: tr(zh: '重命名', en: 'Rename'),
                    icon: Icon(Icons.edit_outlined, color: c.ink),
                    onPressed: () async {
                      final n = await promptDeckName(ctx, store,
                          title: tr(zh: '重命名牌组', en: 'Rename deck'), action: tr(zh: '保存', en: 'Save'), editing: d);
                      if (n != null) store.renameDeck(d, n);
                    },
                  ),
                  IconButton(
                    tooltip: tr(zh: '删除', en: 'Delete'),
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
      title: Text(tr(zh: '删除「${deck.name}」？', en: 'Delete “${deck.name}”?')),
      content: Text(tr(
        zh: '牌组里的 ${deck.cards.length} 张卡片和复习记录都会删除，不能恢复。',
        en: 'This deletes its ${deck.cards.length} cards and their review history. This cannot be undone.',
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(zh: '取消', en: 'Cancel'))),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: c.danger),
          child: Text(tr(zh: '删除 ${deck.cards.length} 张卡片', en: 'Delete ${deck.cards.length} cards')),
        ),
      ],
    ),
  );
  if (ok == true) store.deleteDeck(deck);
  return ok == true;
}

/// A small sample deck so an empty app can be tried in one tap.
List<ImportedCard> sampleCards() => tr(zh: 'zh', en: 'en') == 'zh'
    ? const [
        ImportedCard('澳大利亚的首都', '堪培拉'),
        ImportedCard('加拿大的首都', '渥太华'),
        ImportedCard('土耳其的首都', '安卡拉'),
        ImportedCard('巴西的首都', '巴西利亚'),
        ImportedCard('新西兰的首都', '惠灵顿'),
        ImportedCard('瑞士的首都', '伯尔尼'),
        ImportedCard('摩洛哥的首都', '拉巴特'),
        ImportedCard('越南的首都', '河内'),
      ]
    : const [
        ImportedCard('Capital of Australia', 'Canberra'),
        ImportedCard('Capital of Canada', 'Ottawa'),
        ImportedCard('Capital of Turkey', 'Ankara'),
        ImportedCard('Capital of Brazil', 'Brasília'),
        ImportedCard('Capital of New Zealand', 'Wellington'),
        ImportedCard('Capital of Switzerland', 'Bern'),
        ImportedCard('Capital of Morocco', 'Rabat'),
        ImportedCard('Capital of Vietnam', 'Hanoi'),
      ];
