import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../dates.dart';
import '../models.dart';
import '../store.dart';
import 'home_screen.dart';
import 'rc_tokens.dart';
import 'rc_widgets.dart';
import 'review_screen.dart';

/// When a card comes up next, in words: Today / Tomorrow / 12 Dec / New.
String dueWords(Flashcard card, int today) {
  if (card.isNew) return tr(zh: '新卡', en: 'New', zht: '新卡', ja: '新規', ko: '새 카드', de: 'Neu', fr: 'Nouvelle', es: 'Nueva', pt: 'Novo', it: 'Nuova');
  final d = card.dueDay - today;
  if (d <= 0) return tr(zh: '今天', en: 'Today', zht: '今天', ja: '今日', ko: '오늘', de: 'Heute', fr: 'Aujourd’hui', es: 'Hoy', pt: 'Hoje', it: 'Oggi');
  if (d == 1) return tr(zh: '明天', en: 'Tomorrow', zht: '明天', ja: '明日', ko: '내일', de: 'Morgen', fr: 'Demain', es: 'Mañana', pt: 'Amanhã', it: 'Domani');
  final date = DateTime(1970).add(Duration(days: card.dueDay));
  return shortDate(date);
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
        title: tr(zh: '牌组', en: 'Deck', zht: '牌組', ja: 'デッキ', ko: '덱', de: 'Stapel', fr: 'Paquet', es: 'Mazo', pt: 'Baralho', it: 'Mazzo'),
        trailing: PopupMenuButton<String>(
          tooltip: tr(zh: '更多', en: 'More', zht: '更多', ja: 'その他', ko: '더 보기', de: 'Mehr', fr: 'Plus', es: 'Más', pt: 'Mais', it: 'Altro'),
          icon: Icon(Icons.more_horiz, color: c.muted),
          color: c.paper,
          onSelected: (v) => v == 'rename' ? _rename() : _delete(),
          itemBuilder: (_) => [
            PopupMenuItem(value: 'rename', child: Text(tr(zh: '重命名牌组', en: 'Rename deck', zht: '重新命名牌組', ja: 'デッキ名を変更', ko: '덱 이름 변경', de: 'Stapel umbenennen', fr: 'Renommer le paquet', es: 'Renombrar mazo', pt: 'Renomear baralho', it: 'Rinomina mazzo'))),
            PopupMenuItem(value: 'delete', child: Text(tr(zh: '删除牌组', en: 'Delete deck', zht: '刪除牌組', ja: 'デッキを削除', ko: '덱 삭제', de: 'Stapel löschen', fr: 'Supprimer le paquet', es: 'Eliminar mazo', pt: 'Apagar baralho', it: 'Elimina mazzo'))),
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
                          due == 0 ? tr(zh: '今天没有到期', en: 'Nothing due today', zht: '今天沒有到期', ja: '今日の復習はありません', ko: '오늘 복습할 카드 없음', de: 'Heute nichts fällig', fr: 'Rien à revoir aujourd’hui', es: 'Nada pendiente hoy', pt: 'Nada para hoje', it: 'Niente da ripassare oggi') : tr(zh: '今天 $due 张到期', en: '$due due today', zht: '今天 $due 張到期', ja: '今日 $due枚', ko: '오늘 $due장', de: 'Heute $due fällig', fr: '$due à revoir aujourd’hui', es: '$due para hoy', pt: '$due para hoje', it: '$due da ripassare oggi'),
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
                      label: tr(zh: '开始复习', en: 'Start review', zht: '開始複習', ja: '復習を始める', ko: '복습 시작', de: 'Lernen starten', fr: 'Commencer la révision', es: 'Empezar repaso', pt: 'Começar revisão', it: 'Inizia ripasso'),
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
                      label: tr(zh: '加卡片', en: 'Add card', zht: '新增卡片', ja: 'カードを追加', ko: '카드 추가', de: 'Karte hinzufügen', fr: 'Ajouter une carte', es: 'Añadir tarjeta', pt: 'Adicionar cartão', it: 'Aggiungi carta'),
                      onPressed: () => openCardEditor(context, store, deck),
                    ),
                  ),
                ]),
                const SizedBox(height: 26),
                Row(children: [
                  Expanded(
                    child: Text(tr(zh: '${deck.cards.length} 张卡片', en: '${deck.cards.length} ${deck.cards.length == 1 ? 'card' : 'cards'}', zht: '${deck.cards.length} 張卡片', ja: 'カード${deck.cards.length}枚', ko: '카드 ${deck.cards.length}장', de: '${deck.cards.length} ${deck.cards.length == 1 ? 'Karte' : 'Karten'}', fr: '${deck.cards.length} ${deck.cards.length <= 1 ? 'carte' : 'cartes'}', es: '${deck.cards.length} ${deck.cards.length == 1 ? 'tarjeta' : 'tarjetas'}', pt: '${deck.cards.length} ${deck.cards.length == 1 ? 'cartão' : 'cartões'}', it: '${deck.cards.length} ${deck.cards.length == 1 ? 'carta' : 'carte'}'),
                        style: RcText.section(c)),
                  ),
                  if (deck.cards.isNotEmpty)
                    RcLink(
                      icon: _searching ? Icons.close : Icons.search,
                      label: _searching ? tr(zh: '关闭', en: 'Close', zht: '關閉', ja: '閉じる', ko: '닫기', de: 'Schließen', fr: 'Fermer', es: 'Cerrar', pt: 'Fechar', it: 'Chiudi') : tr(zh: '搜索卡片', en: 'Search cards', zht: '搜尋卡片', ja: 'カードを検索', ko: '카드 검색', de: 'Karten suchen', fr: 'Rechercher des cartes', es: 'Buscar tarjetas', pt: 'Buscar cartões', it: 'Cerca carte'),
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
                      hintText: tr(zh: '搜正面或背面', en: 'Search front or back', zht: '搜尋正面或背面', ja: '表または裏を検索', ko: '앞면 또는 뒷면 검색', de: 'Vorder- oder Rückseite durchsuchen', fr: 'Chercher au recto ou au verso', es: 'Buscar en anverso o reverso', pt: 'Buscar na frente ou no verso', it: 'Cerca su fronte o retro'),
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
                      zht: '這個牌組還是空的。點「新增卡片」:正面寫問題,背面寫答案。',
                      ja: 'このデッキは空です。「カードを追加」をタップして、表に問題、裏に答えを書きましょう。',
                      ko: '빈 덱입니다. ‘카드 추가’를 눌러 앞면에 질문, 뒷면에 답을 적으세요.',
                      de: 'Dieser Stapel ist leer. Tippe auf „Karte hinzufügen“: Frage vorne, Antwort hinten.',
                      fr: 'Ce paquet est vide. Touchez « Ajouter une carte » : question au recto, réponse au verso.',
                      es: 'Este mazo está vacío. Toca «Añadir tarjeta»: pregunta en el anverso y respuesta en el reverso.',
                      pt: 'Este baralho está vazio. Toque em “Adicionar cartão”: pergunta na frente, resposta no verso.',
                      it: 'Questo mazzo è vuoto. Tocca «Aggiungi carta»: domanda sul fronte, risposta sul retro.',
                    )),
                  )
                else if (cards.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(tr(zh: '没有匹配「${_query.text}」的卡片。', en: 'No cards match “${_query.text}”.', zht: '沒有符合「${_query.text}」的卡片。', ja: '「${_query.text}」に一致するカードはありません。', ko: '‘${_query.text}’와(과) 일치하는 카드가 없습니다.', de: 'Keine Karten zu „${_query.text}“.', fr: 'Aucune carte ne correspond à « ${_query.text} ».', es: 'Ninguna tarjeta coincide con «${_query.text}».', pt: 'Nenhum cartão corresponde a “${_query.text}”.', it: 'Nessuna carta corrisponde a «${_query.text}».'), style: RcText.small(c)),
                  ),
                for (final card in cards)
                  _CardRow(
                    card: card,
                    today: today,
                    onEdit: () => openCardEditor(context, store, deck, card: card),
                    onDelete: () {
                      final at = store.deleteCard(deck, card);
                      rcToast(context, tr(zh: '已删除卡片', en: 'Card deleted', zht: '已刪除卡片', ja: 'カードを削除しました', ko: '카드를 삭제했습니다', de: 'Karte gelöscht', fr: 'Carte supprimée', es: 'Tarjeta eliminada', pt: 'Cartão apagado', it: 'Carta eliminata'),
                          action: tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Widerrufen', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'), onAction: () => store.restoreCard(deck, card, at));
                    },
                  ),
                const SizedBox(height: 18),
                Row(children: [
                  RcLink(icon: Icons.edit_outlined, label: tr(zh: '重命名牌组', en: 'Rename deck', zht: '重新命名牌組', ja: 'デッキ名を変更', ko: '덱 이름 변경', de: 'Stapel umbenennen', fr: 'Renommer le paquet', es: 'Renombrar mazo', pt: 'Renomear baralho', it: 'Rinomina mazzo'), onPressed: _rename),
                  const Spacer(),
                  RcLink(icon: Icons.delete_outline, label: tr(zh: '删除牌组', en: 'Delete deck', zht: '刪除牌組', ja: 'デッキを削除', ko: '덱 삭제', de: 'Stapel löschen', fr: 'Supprimer le paquet', es: 'Eliminar mazo', pt: 'Apagar baralho', it: 'Elimina mazzo'), color: c.danger, onPressed: _delete),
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
        title: tr(zh: '重命名牌组', en: 'Rename deck', zht: '重新命名牌組', ja: 'デッキ名を変更', ko: '덱 이름 변경', de: 'Stapel umbenennen', fr: 'Renommer le paquet', es: 'Renombrar mazo', pt: 'Renomear baralho', it: 'Rinomina mazzo'), action: tr(zh: '保存', en: 'Save', zht: '儲存', ja: '保存', ko: '저장', de: 'Speichern', fr: 'Enregistrer', es: 'Guardar', pt: 'Salvar', it: 'Salva'), editing: widget.deck);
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
            tooltip: tr(zh: '卡片操作', en: 'Card actions', zht: '卡片操作', ja: 'カードの操作', ko: '카드 작업', de: 'Kartenaktionen', fr: 'Actions sur la carte', es: 'Acciones de la tarjeta', pt: 'Ações do cartão', it: 'Azioni sulla carta'),
            icon: Icon(Icons.more_horiz, color: c.muted),
            color: c.paper,
            onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(tr(zh: '编辑', en: 'Edit', zht: '編輯', ja: '編集', ko: '편집', de: 'Bearbeiten', fr: 'Modifier', es: 'Editar', pt: 'Editar', it: 'Modifica'))),
              PopupMenuItem(value: 'delete', child: Text(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Apagar', it: 'Elimina'))),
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
    final missing = tr(zh: '这一面不能为空', en: 'This side can’t be empty', zht: '這一面不能空白', ja: 'この面は空にできません', ko: '이 면은 비워 둘 수 없습니다', de: 'Diese Seite darf nicht leer sein', fr: 'Cette face ne peut pas être vide', es: 'Esta cara no puede estar vacía', pt: 'Este lado não pode ficar vazio', it: 'Questo lato non può essere vuoto');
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
      appBar: RcTopBar(title: editing ? tr(zh: '编辑卡片', en: 'Edit card', zht: '編輯卡片', ja: 'カードを編集', ko: '카드 편집', de: 'Karte bearbeiten', fr: 'Modifier la carte', es: 'Editar tarjeta', pt: 'Editar cartão', it: 'Modifica carta') : tr(zh: '新卡片', en: 'New card', zht: '新卡片', ja: '新しいカード', ko: '새 카드', de: 'Neue Karte', fr: 'Nouvelle carte', es: 'Nueva tarjeta', pt: 'Novo cartão', it: 'Nuova carta')),
      body: SafeArea(
        top: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              children: [
                Text(widget.deck.name, style: RcText.small(c).copyWith(fontSize: 14)),
                const SizedBox(height: 12),
                RcField(label: tr(zh: '正面', en: 'Front', zht: '正面', ja: '表', ko: '앞면', de: 'Vorderseite', fr: 'Recto', es: 'Anverso', pt: 'Frente', it: 'Fronte'), controller: _front, error: _frontErr, big: true,
                    autofocus: !editing, minLines: 2, maxLines: 5),
                const SizedBox(height: 12),
                RcField(label: tr(zh: '背面', en: 'Back', zht: '背面', ja: '裏', ko: '뒷면', de: 'Rückseite', fr: 'Verso', es: 'Reverso', pt: 'Verso', it: 'Retro'), controller: _back, error: _backErr, big: true, minLines: 2, maxLines: 6),
                const SizedBox(height: 12),
                Text(
                  editing
                      ? tr(zh: '修改只改这张卡的文字，复习进度保持不变。', en: 'Changes apply to this card. Its review schedule stays as it is.', zht: '修改只會改這張卡的文字,複習進度保持不變。', ja: '変更はこのカードの文字だけ。復習スケジュールはそのままです。', ko: '이 카드의 내용만 바뀌며, 복습 일정은 그대로입니다.', de: 'Änderungen gelten nur für diese Karte. Ihr Lernplan bleibt, wie er ist.', fr: 'Les modifications ne touchent que cette carte. Son calendrier de révision ne change pas.', es: 'Los cambios solo afectan a esta tarjeta. Su calendario de repaso no cambia.', pt: 'As mudanças valem só para este cartão. A agenda de revisão continua igual.', it: 'Le modifiche valgono solo per questa carta. Il suo calendario di ripasso non cambia.')
                      : _saved > 0
                          ? tr(
                              zh: '已保存在本机 · 这次加了 $_saved 张，牌组共 ${widget.deck.cards.length} 张。接着写下一张。',
                              en: 'Saved on this device · $_saved added, ${widget.deck.cards.length} in this deck. Write the next one.',
                              zht: '已儲存在本機 · 這次新增了 $_saved 張,牌組共 ${widget.deck.cards.length} 張。接著寫下一張。',
                              ja: 'この端末に保存 · 今回 $_saved枚追加、デッキは全${widget.deck.cards.length}枚。次のカードをどうぞ。',
                              ko: '이 기기에 저장됨 · 이번에 $_saved장 추가, 덱에 총 ${widget.deck.cards.length}장. 다음 카드를 쓰세요.',
                              de: 'Auf diesem Gerät gespeichert · $_saved neu, ${widget.deck.cards.length} im Stapel. Schreib die nächste.',
                              fr: 'Enregistré sur l’appareil · $_saved ajoutée(s), ${widget.deck.cards.length} dans ce paquet. Écrivez la suivante.',
                              es: 'Guardado en este dispositivo · $_saved añadidas, ${widget.deck.cards.length} en el mazo. Escribe la siguiente.',
                              pt: 'Salvo neste aparelho · $_saved adicionado(s), ${widget.deck.cards.length} no baralho. Escreva o próximo.',
                              it: 'Salvato sul dispositivo · $_saved aggiunte, ${widget.deck.cards.length} nel mazzo. Scrivi la prossima.',
                            )
                          : tr(zh: '保存后可以接着写下一张。', en: 'After saving you can write the next card right away.', zht: '儲存後可以馬上寫下一張。', ja: '保存したらすぐ次のカードを書けます。', ko: '저장한 뒤 바로 다음 카드를 쓸 수 있습니다.', de: 'Nach dem Speichern kannst du gleich die nächste Karte schreiben.', fr: 'Après l’enregistrement, vous pouvez écrire la carte suivante.', es: 'Después de guardar puedes escribir la siguiente tarjeta.', pt: 'Depois de salvar, você já pode escrever o próximo cartão.', it: 'Dopo aver salvato puoi scrivere subito la carta successiva.'),
                  style: _saved > 0 && !editing ? RcText.small(c).copyWith(color: c.accent, fontWeight: FontWeight.w600) : RcText.small(c),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: RcButton(icon: Icons.check, label: tr(zh: '保存卡片', en: 'Save card', zht: '儲存卡片', ja: 'カードを保存', ko: '카드 저장', de: 'Karte speichern', fr: 'Enregistrer la carte', es: 'Guardar tarjeta', pt: 'Salvar cartão', it: 'Salva carta'), onPressed: _save),
          ),
        ]),
      ),
    );
  }
}
