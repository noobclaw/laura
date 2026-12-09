import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../models.dart';
import '../store.dart';
import 'home_screen.dart';
import 'rc_tokens.dart';
import 'rc_widgets.dart';
import 'review_screen.dart';

/// When a card comes up next, in words: Today / Tomorrow / 12 Dec / New.
String dueWords(Flashcard card, int today) {
  if (card.isNew) return tr(zh: '新卡', en: 'New');
  final d = card.dueDay - today;
  if (d <= 0) return tr(zh: '今天', en: 'Today');
  if (d == 1) return tr(zh: '明天', en: 'Tomorrow');
  final date = DateTime(1970).add(Duration(days: card.dueDay));
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return tr(zh: '${date.month}月${date.day}日', en: '${date.day} ${m[date.month - 1]}');
}

class DeckScreen extends StatefulWidget {
  const DeckScreen({super.key, required this.store, required this.deck, this.dayChange});

  final RemcardStore store;
  final Deck deck;
  final Listenable? dayChange;

  @override
  State<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends State<DeckScreen> {
  final _query = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final store = widget.store, deck = widget.deck;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: RcTopBar(
        title: tr(zh: '牌组', en: 'Deck'),
        trailing: PopupMenuButton<String>(
          tooltip: tr(zh: '更多', en: 'More'),
          icon: Icon(Icons.more_horiz, color: c.muted),
          color: c.paper,
          onSelected: (v) => v == 'rename' ? _rename() : _delete(),
          itemBuilder: (_) => [
            PopupMenuItem(value: 'rename', child: Text(tr(zh: '重命名牌组', en: 'Rename deck'))),
            PopupMenuItem(value: 'delete', child: Text(tr(zh: '删除牌组', en: 'Delete deck'))),
          ],
        ),
      ),
      body: ListenableBuilder(
        listenable: widget.dayChange == null ? store : Listenable.merge([store, widget.dayChange!]),
        builder: (context, _) {
          if (!store.decks.contains(deck)) return const SizedBox.shrink();
          final today = epochDayOf(DateTime.now());
          final due = deck.dueCount(today);
          final q = _query.text.trim().toLowerCase();
          final cards = q.isEmpty
              ? deck.cards
              : deck.cards.where((x) => x.front.toLowerCase().contains(q) || x.back.toLowerCase().contains(q)).toList();
          return SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(padding: EdgeInsets.only(top: 6), child: DeckCover(size: 40)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(deck.name, style: RcText.page(c)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(RcRadius.control)),
                        child: Text(
                          due == 0 ? tr(zh: '今天没有到期', en: 'Nothing due today') : tr(zh: '今天 $due 张到期', en: '$due due today'),
                          style: sys(12, FontWeight.w600, color: c.accent),
                        ),
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: RcButton(
                      icon: Icons.play_arrow,
                      label: tr(zh: '开始复习', en: 'Start review'),
                      onPressed: due == 0
                          ? null
                          : () => Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => ReviewScreen(store: store, decks: [deck], title: deck.name))),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: RcButton(
                      secondary: true,
                      icon: Icons.add,
                      label: tr(zh: '加卡片', en: 'Add card'),
                      onPressed: () => openCardEditor(context, store, deck),
                    ),
                  ),
                ]),
                const SizedBox(height: 26),
                Row(children: [
                  Expanded(
                    child: Text(tr(zh: '${deck.cards.length} 张卡片', en: '${deck.cards.length} ${deck.cards.length == 1 ? 'card' : 'cards'}'),
                        style: RcText.section(c)),
                  ),
                  if (deck.cards.isNotEmpty)
                    RcLink(
                      icon: _searching ? Icons.close : Icons.search,
                      label: _searching ? tr(zh: '关闭', en: 'Close') : tr(zh: '搜索卡片', en: 'Search cards'),
                      onPressed: () => setState(() {
                        _searching = !_searching;
                        if (!_searching) _query.clear();
                      }),
                    ),
                ]),
                if (_searching) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _query,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    style: RcText.body(c),
                    decoration: InputDecoration(
                      hintText: tr(zh: '搜正面或背面', en: 'Search front or back'),
                      prefixIcon: Icon(Icons.search, color: c.muted),
                      filled: true,
                      fillColor: c.paper,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(RcRadius.control), borderSide: BorderSide(color: c.line)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(RcRadius.control), borderSide: BorderSide(color: c.line)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(RcRadius.control), borderSide: BorderSide(color: c.accent, width: 2)),
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                if (deck.cards.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: RcNote(text: tr(
                      zh: '这个牌组还是空的。点「加卡片」写第一张，正面写问题，背面写答案。',
                      en: 'This deck is empty. Tap Add card: question on the front, answer on the back.',
                    )),
                  )
                else if (cards.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(tr(zh: '没有匹配「${_query.text}」的卡片。', en: 'No cards match “${_query.text}”.'), style: RcText.small(c)),
                  ),
                for (final card in cards)
                  _CardRow(
                    card: card,
                    today: today,
                    onEdit: () => openCardEditor(context, store, deck, card: card),
                    onDelete: () {
                      final at = store.deleteCard(deck, card);
                      rcToast(context, tr(zh: '已删除卡片', en: 'Card deleted'),
                          action: tr(zh: '撤销', en: 'Undo'), onAction: () => store.restoreCard(deck, card, at));
                    },
                  ),
                const SizedBox(height: 18),
                Row(children: [
                  RcLink(icon: Icons.edit_outlined, label: tr(zh: '重命名牌组', en: 'Rename deck'), onPressed: _rename),
                  const Spacer(),
                  RcLink(icon: Icons.delete_outline, label: tr(zh: '删除牌组', en: 'Delete deck'), color: c.danger, onPressed: _delete),
                ]),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _rename() async {
    final n = await promptDeckName(context, widget.store,
        title: tr(zh: '重命名牌组', en: 'Rename deck'), action: tr(zh: '保存', en: 'Save'), editing: widget.deck);
    if (n != null) widget.store.renameDeck(widget.deck, n);
  }

  Future<void> _delete() async {
    final gone = await confirmDeleteDeck(context, widget.store, widget.deck);
    if (gone && mounted) Navigator.of(context).pop();
  }
}

class _CardRow extends StatelessWidget {
  const _CardRow({required this.card, required this.today, required this.onEdit, required this.onDelete});

  final Flashcard card;
  final int today;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return InkWell(
      onTap: onEdit,
      child: Container(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(card.front, maxLines: 2, overflow: TextOverflow.ellipsis, style: sys(16, FontWeight.w600, color: c.ink)),
              const SizedBox(height: 2),
              Text(card.back, maxLines: 1, overflow: TextOverflow.ellipsis, style: RcText.small(c).copyWith(fontSize: 14)),
              const SizedBox(height: 4),
              Text(dueWords(card, today), style: sys(12, FontWeight.w600, color: c.accent)),
            ]),
          ),
          PopupMenuButton<String>(
            tooltip: tr(zh: '卡片操作', en: 'Card actions'),
            icon: Icon(Icons.more_horiz, color: c.muted),
            color: c.paper,
            onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(tr(zh: '编辑', en: 'Edit'))),
              PopupMenuItem(value: 'delete', child: Text(tr(zh: '删除', en: 'Delete'))),
            ],
          ),
        ]),
      ),
    );
  }
}

/// Card editor: front/back fields, Save stays visible above the keyboard.
/// Editing text never resets the card's schedule.
Future<void> openCardEditor(BuildContext context, RemcardStore store, Deck deck, {Flashcard? card}) {
  return Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => CardEditScreen(store: store, deck: deck, card: card),
  ));
}

class CardEditScreen extends StatefulWidget {
  const CardEditScreen({super.key, required this.store, required this.deck, this.card});

  final RemcardStore store;
  final Deck deck;
  final Flashcard? card;

  @override
  State<CardEditScreen> createState() => _CardEditScreenState();
}

class _CardEditScreenState extends State<CardEditScreen> {
  late final _front = TextEditingController(text: widget.card?.front ?? '');
  late final _back = TextEditingController(text: widget.card?.back ?? '');
  String? _frontErr, _backErr;

  /// Cards saved in this editor session. Shown inline next to the Save
  /// button: a toast floated over the button itself, so a quick second
  /// "Save card" hit the toast and the card was silently not saved.
  int _saved = 0;

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    super.dispose();
  }

  void _save() {
    final f = _front.text.trim(), b = _back.text.trim();
    final missing = tr(zh: '这一面不能为空', en: 'This side can’t be empty');
    setState(() {
      _frontErr = f.isEmpty ? missing : null;
      _backErr = b.isEmpty ? missing : null;
    });
    if (f.isEmpty || b.isEmpty) return;
    if (widget.card == null) {
      widget.store.addCard(widget.deck, f, b);
      _front.clear();
      _back.clear();
      setState(() => _saved++);
    } else {
      widget.store.updateCard(widget.card!, f, b);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final editing = widget.card != null;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: RcTopBar(title: editing ? tr(zh: '编辑卡片', en: 'Edit card') : tr(zh: '新卡片', en: 'New card')),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                Text(widget.deck.name, style: RcText.small(c).copyWith(fontSize: 14)),
                const SizedBox(height: 12),
                RcField(label: tr(zh: '正面', en: 'Front'), controller: _front, error: _frontErr, big: true,
                    autofocus: !editing, minLines: 2, maxLines: 5),
                const SizedBox(height: 12),
                RcField(label: tr(zh: '背面', en: 'Back'), controller: _back, error: _backErr, big: true, minLines: 2, maxLines: 6),
                const SizedBox(height: 12),
                Text(
                  editing
                      ? tr(zh: '修改只改这张卡的文字，复习进度保持不变。', en: 'Changes apply to this card. Its review schedule stays as it is.')
                      : _saved > 0
                          ? tr(
                              zh: '已保存在本机 · 这次加了 $_saved 张，牌组共 ${widget.deck.cards.length} 张。接着写下一张。',
                              en: 'Saved on this device · $_saved added, ${widget.deck.cards.length} in this deck. Write the next one.',
                            )
                          : tr(zh: '保存后可以接着写下一张。', en: 'After saving you can write the next card right away.'),
                  style: _saved > 0 && !editing ? RcText.small(c).copyWith(color: c.accent, fontWeight: FontWeight.w600) : RcText.small(c),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: RcButton(icon: Icons.check, label: tr(zh: '保存卡片', en: 'Save card'), onPressed: _save),
          ),
        ]),
      ),
    );
  }
}
