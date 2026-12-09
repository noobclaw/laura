import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../import_deck.dart';
import '../import_flow.dart';
import '../models.dart';
import '../store.dart';
import 'deck_screen.dart';
import 'paywall_screen.dart';
import 'rc_tokens.dart';
import 'rc_widgets.dart';

/// Import as a page: pick a CSV / TSV / .apkg, see what was read, name the
/// deck, import. At the free two-deck limit the cards can be merged into an
/// existing deck, or Pro opens to add another — the import never silently
/// disappears behind a paywall.
class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key, required this.store, this.pick = pickAndParse});

  final RemcardStore store;

  /// Opens the system document picker and parses the file. Replaceable only
  /// so the on-device feature test can hand in a file without the system UI.
  final Future<ParsedImport?> Function() pick;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  ParsedImport? _parsed;
  String? _error;
  bool _busy = false;
  final _name = TextEditingController();
  String? _nameErr;
  Deck? _mergeInto;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await widget.pick();
      if (!mounted) return;
      if (p != null) {
        setState(() {
          _parsed = p;
          _name.text = p.suggestedName;
        });
      }
    } on ImportException catch (e) {
      if (mounted) setState(() => _error = importProblemText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _import() {
    final p = _parsed;
    if (p == null) return;
    final store = widget.store;
    Deck deck;
    if (store.atDeckLimit) {
      final target = _mergeInto ?? store.decks.first;
      store.addCardsToDeck(target, p.result.cards);
      deck = target;
    } else {
      final n = _name.text.trim();
      if (n.isEmpty) {
        setState(() => _nameErr = tr(zh: '给牌组起个名字', en: 'Add a name for the deck'));
        return;
      }
      deck = store.importDeck(n, p.result.cards);
    }
    rcToast(context, tr(
      zh: '已导入 ${p.result.cards.length} 张卡片到「${deck.name}」',
      en: 'Imported ${p.result.cards.length} cards into “${deck.name}”',
    ));
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DeckScreen(store: store, deck: deck)));
  }

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final store = widget.store;
    final p = _parsed;
    final atLimit = store.atDeckLimit && store.decks.isNotEmpty;
    final target = _mergeInto ?? (store.decks.isEmpty ? null : store.decks.first);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: RcTopBar(
        title: tr(zh: '导入牌组', en: 'Import a deck'),
        trailing: IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          icon: Icon(Icons.close, color: c.ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                children: [
                  Text(tr(zh: '把卡片带进来。', en: 'Bring your cards.'), style: RcText.page(c)),
                  const SizedBox(height: 8),
                  Text(
                    tr(zh: '支持 CSV、TSV 和 Anki 牌组包，文件只在这台手机上读取。',
                        en: 'Import CSV, TSV or an Anki package. Files are read only on this phone.'),
                    style: RcText.body(c).copyWith(color: c.muted),
                  ),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(child: RcButton(secondary: true, icon: Icons.description_outlined, label: 'CSV / TSV', onPressed: _busy ? null : _pick)),
                    const SizedBox(width: 12),
                    Expanded(child: RcButton(secondary: true, icon: Icons.filter_none, label: 'Anki .apkg', onPressed: _busy ? null : _pick)),
                  ]),
                  const SizedBox(height: 12),
                  if (_busy)
                    RcNote(icon: Icons.hourglass_empty, text: tr(zh: '正在读取牌组…', en: 'Reading the deck…')),
                  if (_error != null)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.paper,
                        borderRadius: BorderRadius.circular(RcRadius.control),
                        border: Border.all(color: c.danger, width: 1.5),
                      ),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Icon(Icons.error_outline, color: c.danger, size: 18),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_error!, style: RcText.body(c).copyWith(fontSize: 14))),
                      ]),
                    ),
                  if (p != null) ...[
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(RcRadius.control)),
                      child: Row(children: [
                        Icon(Icons.check, color: c.ink),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: sys(15, FontWeight.w600, color: c.ink)),
                            Text(
                              tr(
                                zh: '${p.result.cards.length} 张可导入${p.result.skippedRows > 0 ? ' · 跳过 ${p.result.skippedRows} 行' : ''}'
                                    '${p.result.formatLabel.isEmpty ? '' : ' · ${p.result.formatLabel}'}',
                                en: '${p.result.cards.length} cards ready${p.result.skippedRows > 0 ? ' · ${p.result.skippedRows} skipped' : ''}'
                                    '${p.result.formatLabel.isEmpty ? '' : ' · ${p.result.formatLabel}'}',
                              ),
                              style: RcText.small(c).copyWith(fontSize: 14),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    if (!atLimit)
                      RcField(label: tr(zh: '牌组名称', en: 'Deck name'), controller: _name, error: _nameErr)
                    else ...[
                      Text(tr(zh: '合并到', en: 'Merge into'), style: RcText.small(c, w: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final d in store.decks)
                          RcChip(label: d.name, selected: d == target, onTap: () => setState(() => _mergeInto = d)),
                      ]),
                    ],
                    if (p.deckCount > 1) ...[
                      const SizedBox(height: 10),
                      Text(
                        tr(zh: '这个包里有 ${p.deckCount} 个牌组，会合并成一个。', en: 'This package holds ${p.deckCount} decks; they are combined into one.'),
                        style: RcText.small(c),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Text(tr(zh: '预览', en: 'Preview'), style: RcText.section(c)),
                    const SizedBox(height: 4),
                    for (final card in p.result.cards.take(3))
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(card.front, maxLines: 1, overflow: TextOverflow.ellipsis, style: sys(16, FontWeight.w600, color: c.ink)),
                          Text(card.back, maxLines: 1, overflow: TextOverflow.ellipsis, style: RcText.small(c).copyWith(fontSize: 14)),
                        ]),
                      ),
                    if (p.result.cards.length > 3)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(tr(zh: '…还有 ${p.result.cards.length - 3} 张', en: '…and ${p.result.cards.length - 3} more'), style: RcText.small(c)),
                      ),
                    if (p.result.skippedRows > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          tr(zh: '${p.result.skippedRows} 行缺正面或背面，会跳过。', en: p.result.skippedRows == 1 ? '1 row has no front or back. It will be skipped.' : '${p.result.skippedRows} rows have no front or back. They will be skipped.'),
                          style: RcText.small(c).copyWith(fontSize: 14),
                        ),
                      ),
                    if (atLimit) ...[
                      const SizedBox(height: 14),
                      RcNote(text: tr(
                        zh: '你已经有 ${store.decks.length} 个牌组。可以合并到现有牌组，或解锁 Pro 再新建。',
                        en: 'You have ${store.decks.length} decks. Choose an existing deck to merge, or unlock Pro to add another.',
                      )),
                    ],
                  ],
                ],
              ),
            ),
            if (p != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
                child: RcButton(
                  label: atLimit && target != null
                      ? tr(zh: '导入到「${target.name}」', en: 'Import into ${target.name}')
                      : tr(zh: '导入 ${p.result.cards.length} 张卡片', en: 'Import ${p.result.cards.length} cards'),
                  onPressed: p.result.cards.isEmpty ? null : _import,
                ),
              ),
            if (p != null && atLimit)
              RcLink(label: tr(zh: '用 Pro 新建牌组', en: 'Create new deck with Pro'), onPressed: () => showPaywall(context)),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }
}
