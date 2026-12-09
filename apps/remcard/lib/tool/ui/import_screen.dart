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
        setState(() => _nameErr = tr(zh: '给牌组起个名字', en: 'Add a name for the deck', zht: '幫牌組取個名字', ja: 'デッキ名を入力してください', ko: '덱 이름을 입력하세요', de: 'Gib dem Stapel einen Namen', fr: 'Donnez un nom au paquet', es: 'Ponle un nombre al mazo', pt: 'Dê um nome ao baralho', it: 'Dai un nome al mazzo'));
        return;
      }
      deck = store.importDeck(n, p.result.cards);
    }
    rcToast(context, tr(
      zh: '已导入 ${p.result.cards.length} 张卡片到「${deck.name}」',
      en: 'Imported ${p.result.cards.length} cards into “${deck.name}”',
      zht: '已匯入 ${p.result.cards.length} 張卡片到「${deck.name}」',
      ja: '「${deck.name}」にカード${p.result.cards.length}枚を読み込みました',
      ko: '‘${deck.name}’에 카드 ${p.result.cards.length}장을 가져왔습니다',
      de: '${p.result.cards.length} Karten in „${deck.name}“ importiert',
      fr: '${p.result.cards.length} cartes importées dans « ${deck.name} »',
      es: '${p.result.cards.length} tarjetas importadas en «${deck.name}»',
      pt: '${p.result.cards.length} cartões importados para “${deck.name}”',
      it: '${p.result.cards.length} carte importate in «${deck.name}»',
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
        title: tr(zh: '导入牌组', en: 'Import a deck', zht: '匯入牌組', ja: 'デッキを読み込む', ko: '덱 가져오기', de: 'Stapel importieren', fr: 'Importer un paquet', es: 'Importar mazo', pt: 'Importar baralho', it: 'Importa mazzo'),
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
                  Text(tr(zh: '把卡片带进来。', en: 'Bring your cards.', zht: '把卡片帶進來。', ja: 'カードを持ち込もう。', ko: '카드를 가져오세요.', de: 'Bring deine Karten mit.', fr: 'Apportez vos cartes.', es: 'Trae tus tarjetas.', pt: 'Traga seus cartões.', it: 'Porta le tue carte.'), style: RcText.page(c)),
                  const SizedBox(height: 8),
                  Text(
                    tr(zh: '支持 CSV、TSV 和 Anki 牌组包，文件只在这台手机上读取。',
                        en: 'Import CSV, TSV or an Anki package. Files are read only on this phone.',
                        zht: '支援 CSV、TSV 和 Anki 牌組包,檔案只在這支手機上讀取。',
                        ja: 'CSV・TSV・Anki パッケージに対応。ファイルはこのスマホの中だけで読み込みます。',
                        ko: 'CSV, TSV, Anki 패키지를 가져옵니다. 파일은 이 휴대폰에서만 읽습니다.',
                        de: 'CSV, TSV oder ein Anki-Paket importieren. Dateien werden nur auf diesem Handy gelesen.',
                        fr: 'Importez un CSV, un TSV ou un paquet Anki. Les fichiers sont lus uniquement sur ce téléphone.',
                        es: 'Importa CSV, TSV o un paquete de Anki. Los archivos solo se leen en este móvil.',
                        pt: 'Importe CSV, TSV ou um pacote do Anki. Os arquivos são lidos só neste celular.',
                        it: 'Importa CSV, TSV o un pacchetto Anki. I file vengono letti solo su questo telefono.'),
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
                    RcNote(icon: Icons.hourglass_empty, text: tr(zh: '正在读取牌组…', en: 'Reading the deck…', zht: '正在讀取牌組…', ja: 'デッキを読み込み中…', ko: '덱을 읽는 중…', de: 'Stapel wird gelesen …', fr: 'Lecture du paquet…', es: 'Leyendo el mazo…', pt: 'Lendo o baralho…', it: 'Lettura del mazzo…')),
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
                                zht: '${p.result.cards.length} 張可匯入${p.result.skippedRows > 0 ? ' · 略過 ${p.result.skippedRows} 列' : ''}${p.result.formatLabel.isEmpty ? '' : ' · ${p.result.formatLabel}'}',
                                ja: '${p.result.cards.length}枚を読み込めます${p.result.skippedRows > 0 ? ' · ${p.result.skippedRows}行スキップ' : ''}${p.result.formatLabel.isEmpty ? '' : ' · ${p.result.formatLabel}'}',
                                ko: '${p.result.cards.length}장 준비됨${p.result.skippedRows > 0 ? ' · ${p.result.skippedRows}줄 건너뜀' : ''}${p.result.formatLabel.isEmpty ? '' : ' · ${p.result.formatLabel}'}',
                                de: '${p.result.cards.length} Karten bereit${p.result.skippedRows > 0 ? ' · ${p.result.skippedRows} übersprungen' : ''}${p.result.formatLabel.isEmpty ? '' : ' · ${p.result.formatLabel}'}',
                                fr: '${p.result.cards.length} cartes prêtes${p.result.skippedRows > 0 ? ' · lignes ignorées : ${p.result.skippedRows}' : ''}${p.result.formatLabel.isEmpty ? '' : ' · ${p.result.formatLabel}'}',
                                es: '${p.result.cards.length} tarjetas listas${p.result.skippedRows > 0 ? ' · filas omitidas: ${p.result.skippedRows}' : ''}${p.result.formatLabel.isEmpty ? '' : ' · ${p.result.formatLabel}'}',
                                pt: '${p.result.cards.length} cartões prontos${p.result.skippedRows > 0 ? ' · linhas ignoradas: ${p.result.skippedRows}' : ''}${p.result.formatLabel.isEmpty ? '' : ' · ${p.result.formatLabel}'}',
                                it: '${p.result.cards.length} carte pronte${p.result.skippedRows > 0 ? ' · righe saltate: ${p.result.skippedRows}' : ''}${p.result.formatLabel.isEmpty ? '' : ' · ${p.result.formatLabel}'}',
                              ),
                              style: RcText.small(c).copyWith(fontSize: 14),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    if (!atLimit)
                      RcField(label: tr(zh: '牌组名称', en: 'Deck name', zht: '牌組名稱', ja: 'デッキ名', ko: '덱 이름', de: 'Name des Stapels', fr: 'Nom du paquet', es: 'Nombre del mazo', pt: 'Nome do baralho', it: 'Nome del mazzo'), controller: _name, error: _nameErr)
                    else ...[
                      Text(tr(zh: '合并到', en: 'Merge into', zht: '合併到', ja: '統合先', ko: '합칠 덱', de: 'Zusammenführen in', fr: 'Fusionner dans', es: 'Combinar en', pt: 'Juntar em', it: 'Unisci in'), style: RcText.small(c, w: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final d in store.decks)
                          RcChip(label: d.name, selected: d == target, onTap: () => setState(() => _mergeInto = d)),
                      ]),
                    ],
                    if (p.deckCount > 1) ...[
                      const SizedBox(height: 10),
                      Text(
                        tr(zh: '这个包里有 ${p.deckCount} 个牌组，会合并成一个。', en: 'This package holds ${p.deckCount} decks; they are combined into one.', zht: '這個包裡有 ${p.deckCount} 個牌組,會合併成一個。', ja: 'このパッケージにはデッキが${p.deckCount}個あり、1つにまとめます。', ko: '이 패키지에는 덱이 ${p.deckCount}개 있으며 하나로 합칩니다.', de: 'Dieses Paket enthält ${p.deckCount} Stapel; sie werden zu einem zusammengeführt.', fr: 'Ce paquet contient ${p.deckCount} paquets ; ils sont réunis en un seul.', es: 'Este paquete tiene ${p.deckCount} mazos; se combinan en uno.', pt: 'Este pacote tem ${p.deckCount} baralhos; eles são juntados em um só.', it: 'Questo pacchetto contiene ${p.deckCount} mazzi; vengono uniti in uno.'),
                        style: RcText.small(c),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Text(tr(zh: '预览', en: 'Preview', zht: '預覽', ja: 'プレビュー', ko: '미리보기', de: 'Vorschau', fr: 'Aperçu', es: 'Vista previa', pt: 'Prévia', it: 'Anteprima'), style: RcText.section(c)),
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
                        child: Text(tr(zh: '…还有 ${p.result.cards.length - 3} 张', en: '…and ${p.result.cards.length - 3} more', zht: '…還有 ${p.result.cards.length - 3} 張', ja: '…ほか${p.result.cards.length - 3}枚', ko: '…외 ${p.result.cards.length - 3}장', de: '… und ${p.result.cards.length - 3} weitere', fr: '… et ${p.result.cards.length - 3} de plus', es: '…y ${p.result.cards.length - 3} más', pt: '…e mais ${p.result.cards.length - 3}', it: '…e altre ${p.result.cards.length - 3}'), style: RcText.small(c)),
                      ),
                    if (p.result.skippedRows > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          tr(zh: '${p.result.skippedRows} 行缺正面或背面，会跳过。', en: p.result.skippedRows == 1 ? '1 row has no front or back. It will be skipped.' : '${p.result.skippedRows} rows have no front or back. They will be skipped.', zht: '${p.result.skippedRows} 列缺少正面或背面,會略過。', ja: '${p.result.skippedRows}行は表か裏が空なのでスキップします。', ko: '${p.result.skippedRows}줄에 앞면이나 뒷면이 없어 건너뜁니다.', de: p.result.skippedRows == 1 ? '1 Zeile hat keine Vorder- oder Rückseite und wird übersprungen.' : '${p.result.skippedRows} Zeilen haben keine Vorder- oder Rückseite und werden übersprungen.', fr: p.result.skippedRows == 1 ? '1 ligne n’a pas de recto ou de verso : elle sera ignorée.' : '${p.result.skippedRows} lignes n’ont pas de recto ou de verso : elles seront ignorées.', es: p.result.skippedRows == 1 ? '1 fila no tiene anverso o reverso. Se omitirá.' : '${p.result.skippedRows} filas no tienen anverso o reverso. Se omitirán.', pt: p.result.skippedRows == 1 ? '1 linha não tem frente ou verso. Ela será ignorada.' : '${p.result.skippedRows} linhas não têm frente ou verso. Elas serão ignoradas.', it: p.result.skippedRows == 1 ? '1 riga non ha fronte o retro. Verrà saltata.' : '${p.result.skippedRows} righe non hanno fronte o retro. Verranno saltate.'),
                          style: RcText.small(c).copyWith(fontSize: 14),
                        ),
                      ),
                    if (atLimit) ...[
                      const SizedBox(height: 14),
                      RcNote(text: tr(
                        zh: '你已经有 ${store.decks.length} 个牌组。可以合并到现有牌组，或解锁 Pro 再新建。',
                        en: 'You have ${store.decks.length} decks. Choose an existing deck to merge, or unlock Pro to add another.',
                        zht: '你已經有 ${store.decks.length} 個牌組。可以合併到現有牌組,或解鎖 Pro 再新增。',
                        ja: 'デッキはすでに${store.decks.length}個あります。既存のデッキに統合するか、Pro を解除して追加してください。',
                        ko: '덱이 이미 ${store.decks.length}개 있습니다. 기존 덱에 합치거나 Pro를 잠금 해제해 새로 추가하세요.',
                        de: 'Du hast ${store.decks.length} Stapel. Wähle einen bestehenden zum Zusammenführen oder schalte Pro für einen weiteren frei.',
                        fr: 'Vous avez ${store.decks.length} paquets. Choisissez un paquet existant pour fusionner, ou débloquez Pro pour en ajouter un.',
                        es: 'Tienes ${store.decks.length} mazos. Elige uno existente para combinar o desbloquea Pro para añadir otro.',
                        pt: 'Você tem ${store.decks.length} baralhos. Escolha um existente para juntar ou desbloqueie o Pro para criar outro.',
                        it: 'Hai ${store.decks.length} mazzi. Scegline uno esistente da unire o sblocca Pro per aggiungerne un altro.',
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
                      ? tr(zh: '导入到「${target.name}」', en: 'Import into ${target.name}', zht: '匯入到「${target.name}」', ja: '「${target.name}」に読み込む', ko: '‘${target.name}’에 가져오기', de: 'In „${target.name}“ importieren', fr: 'Importer dans « ${target.name} »', es: 'Importar en «${target.name}»', pt: 'Importar para “${target.name}”', it: 'Importa in «${target.name}»')
                      : tr(zh: '导入 ${p.result.cards.length} 张卡片', en: 'Import ${p.result.cards.length} cards', zht: '匯入 ${p.result.cards.length} 張卡片', ja: 'カード${p.result.cards.length}枚を読み込む', ko: '카드 ${p.result.cards.length}장 가져오기', de: '${p.result.cards.length} Karten importieren', fr: 'Importer ${p.result.cards.length} cartes', es: 'Importar ${p.result.cards.length} tarjetas', pt: 'Importar ${p.result.cards.length} cartões', it: 'Importa ${p.result.cards.length} carte'),
                  onPressed: p.result.cards.isEmpty ? null : _import,
                ),
              ),
            if (p != null && atLimit)
              RcLink(label: tr(zh: '用 Pro 新建牌组', en: 'Create new deck with Pro', zht: '用 Pro 建立新牌組', ja: 'Pro で新しいデッキを作成', ko: 'Pro로 새 덱 만들기', de: 'Neuen Stapel mit Pro anlegen', fr: 'Créer un paquet avec Pro', es: 'Crear mazo nuevo con Pro', pt: 'Criar baralho novo com o Pro', it: 'Crea un nuovo mazzo con Pro'), onPressed: () => showPaywall(context)),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }
}
