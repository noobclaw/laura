import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../models.dart';
import '../store.dart';
import 'rc_tokens.dart';
import 'rc_widgets.dart';
import 'share_image.dart';

String ratingLabel(Rating r) => switch (r) {
      Rating.again => tr(zh: '重来', en: 'Again', zht: '重來', ja: 'もう一度', ko: '다시', de: 'Nochmal', fr: 'À revoir', es: 'Otra vez', pt: 'De novo', it: 'Ripeti'),
      Rating.hard => tr(zh: '困难', en: 'Hard', zht: '困難', ja: '難しい', ko: '어려움', de: 'Schwer', fr: 'Difficile', es: 'Difícil', pt: 'Difícil', it: 'Difficile'),
      Rating.good => tr(zh: '良好', en: 'Good', zht: '良好', ja: '正解', ko: '알맞음', de: 'Gut', fr: 'Correct', es: 'Bien', pt: 'Bom', it: 'Bene'),
      Rating.easy => tr(zh: '简单', en: 'Easy', zht: '簡單', ja: '簡単', ko: '쉬움', de: 'Einfach', fr: 'Facile', es: 'Fácil', pt: 'Fácil', it: 'Facile'),
    };

/// One review session over every due card of [decks] (one deck from the
/// deck screen, all decks with due cards from home). "Again" re-queues the
/// card at the end of this session; other grades are scheduled by FSRS.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.store, required this.decks, required this.title});

  final RemcardStore store;
  final List<Deck> decks;
  final String title;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final List<(Deck, Flashcard)> _queue = [];
  final Set<String> _seen = {};
  final Stopwatch _clock = Stopwatch()..start();
  int _index = 0;
  bool _revealed = false;
  int _lapses = 0;

  @override
  void initState() {
    super.initState();
    final today = epochDayOf(DateTime.now());
    for (final d in widget.decks) {
      for (final card in d.dueCards(today)) {
        _queue.add((d, card));
      }
    }
  }

  void _grade(Rating rating) {
    if (!_revealed || _index >= _queue.length) return;
    final (deck, card) = _queue[_index];
    final repeat = _seen.contains(card.id);
    if (repeat) {
      widget.store.relearnCard(card, rating);
    } else {
      widget.store.reviewCard(card, rating);
    }
    setState(() {
      _seen.add(card.id);
      if (rating == Rating.again) {
        if (!repeat) _lapses += 1;
        _queue.add((deck, card));
      }
      _index += 1;
      _revealed = false;
    });
    if (_index >= _queue.length) {
      _clock.stop();
      unawaited(ReviewPrompt.noteCoreAction());
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    if (_index >= _queue.length) {
      return _DoneScreen(
        store: widget.store,
        decks: widget.decks,
        reviewed: _seen.length,
        lapses: _lapses,
        spent: _clock.elapsed,
      );
    }
    final (deck, card) = _queue[_index];
    final remaining = _queue.length - _index;
    final isRepeat = _seen.contains(card.id);
    final today = epochDayOf(DateTime.now());
    final fsrs = widget.store.scheduler;

    return Scaffold(
      backgroundColor: c.bg,
      appBar: RcTopBar(title: widget.decks.length == 1 ? widget.decks.first.name : widget.title),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text(tr(zh: '已复习 ${_seen.length}', en: '${_seen.length} reviewed', zht: '已複習 ${_seen.length}', ja: '復習済み ${_seen.length}', ko: '${_seen.length}장 복습', de: '${_seen.length} gelernt', fr: '${_seen.length} révisée(s)', es: '${_seen.length} repasadas', pt: '${_seen.length} revisados', it: '${_seen.length} ripassate'),
                      style: RcText.small(c).copyWith(fontSize: 14), ),
                ),
                Text(tr(zh: '剩 $remaining 张', en: '$remaining left', zht: '剩 $remaining 張', ja: '残り $remaining枚', ko: '$remaining장 남음', de: 'noch $remaining', fr: 'reste $remaining', es: 'quedan $remaining', pt: 'faltam $remaining', it: 'ne restano $remaining'),
                    style: sys(14, FontWeight.w400, color: c.muted, tabular: true)),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: _queue.isEmpty ? 1 : _index / _queue.length,
                  minHeight: 4,
                  color: c.accent,
                  backgroundColor: c.line,
                ),
              ),
              const SizedBox(height: 22),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _revealed = true),
                  behavior: HitTestBehavior.opaque,
                  child: _CardFace(
                    label: widget.decks.length > 1 ? deck.name : null,
                    front: card.front,
                    back: _revealed ? card.back : null,
                    repeat: isRepeat,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (!_revealed)
                RcButton(
                  label: tr(zh: '显示答案', en: 'Reveal answer', zht: '顯示答案', ja: '答えを見る', ko: '답 보기', de: 'Antwort zeigen', fr: 'Voir la réponse', es: 'Mostrar respuesta', pt: 'Mostrar resposta', it: 'Mostra risposta'),
                  onPressed: () => setState(() => _revealed = true),
                )
              else ...[
                Center(
                  child: Text(tr(zh: '记得怎么样？', en: 'How well did you remember?', zht: '記得怎麼樣?', ja: 'どのくらい覚えていましたか?', ko: '얼마나 기억났나요?', de: 'Wie gut wusstest du es?', fr: 'Vous vous en souveniez bien ?', es: '¿Qué tal lo recordabas?', pt: 'Você lembrou bem?', it: 'Quanto bene lo ricordavi?'),
                      style: RcText.small(c).copyWith(fontSize: 14)),
                ),
                const SizedBox(height: 10),
                for (final pair in const [[Rating.again, Rating.hard], [Rating.good, Rating.easy]]) ...[
                  Row(children: [
                    for (final r in pair) ...[
                      Expanded(
                        child: _GradeTile(
                          rating: r,
                          interval: r == Rating.again
                              ? tr(zh: '本轮再来', en: 'this session', zht: '本輪再來', ja: 'このセッションで', ko: '이번 세션', de: 'gleich nochmal', fr: 'cette session', es: 'esta sesión', pt: 'nesta sessão', it: 'in questa sessione')
                              : intervalLabel(isRepeat
                                  ? card.previewRelearnInterval(r, today, fsrs)
                                  : card.previewInterval(r, today, fsrs)),
                          onTap: () => _grade(r),
                        ),
                      ),
                      if (r != pair.last) const SizedBox(width: 12),
                    ],
                  ]),
                  if (pair.first == Rating.again) const SizedBox(height: 12),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GradeTile extends StatelessWidget {
  const _GradeTile({required this.rating, required this.interval, required this.onTap});

  final Rating rating;
  final String interval;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final strong = rating == Rating.good;
    final fg = strong ? c.onAccent : c.ink;
    return Semantics(
      button: true,
      label: '${ratingLabel(rating)}, $interval',
      child: Material(
        color: strong ? c.accent : c.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RcRadius.card),
          side: strong ? BorderSide.none : BorderSide(color: c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 74,
            child: ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(ratingLabel(rating), style: nunito(18, FontWeight.w700, color: fg)),
                  const SizedBox(height: 2),
                  Text(interval, style: sys(14, FontWeight.w500, color: strong ? fg.withValues(alpha: .9) : c.muted, tabular: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardFace extends StatelessWidget {
  const _CardFace({this.label, required this.front, this.back, required this.repeat});

  final String? label;
  final String front;
  final String? back;
  final bool repeat;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(RcRadius.sheet),
        border: Border.all(color: c.line),
        boxShadow: [BoxShadow(color: c.ink.withValues(alpha: .06), offset: const Offset(0, 12), blurRadius: 30)],
      ),
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (repeat)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(RcRadius.control)),
                    child: Text(tr(zh: '再试一次', en: 'One more try', zht: '再試一次', ja: 'もう一回', ko: '한 번 더', de: 'Noch ein Versuch', fr: 'Encore une fois', es: 'Otro intento', pt: 'Mais uma tentativa', it: 'Un altro tentativo'), style: sys(13, FontWeight.w600, color: c.ink)),
                  )
                else if (label != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(label!, style: RcText.small(c).copyWith(fontSize: 14)),
                  ),
                Text(front, textAlign: TextAlign.center, style: nunito(back == null ? 34 : 30, FontWeight.w700, height: back == null ? 42 : 38, color: c.ink)),
                if (back == null) ...[
                  const SizedBox(height: 22),
                  Text(tr(zh: '轻点卡片看答案', en: 'Tap the card to reveal', zht: '輕點卡片看答案', ja: 'タップで答えを表示', ko: '카드를 탭해 답 보기', de: 'Tippe auf die Karte für die Antwort', fr: 'Touchez la carte pour voir la réponse', es: 'Toca la tarjeta para ver la respuesta', pt: 'Toque no cartão para ver a resposta', it: 'Tocca la carta per la risposta'), style: sys(14, FontWeight.w500, color: c.accent)),
                ] else ...[
                  Container(width: 50, height: 1, margin: const EdgeInsets.symmetric(vertical: 22), color: c.line),
                  Text(back!, textAlign: TextAlign.center, style: nunito(24, FontWeight.w600, height: 32, color: c.ink)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DoneScreen extends StatelessWidget {
  const _DoneScreen({required this.store, required this.decks, required this.reviewed, required this.lapses, required this.spent});

  final RemcardStore store;
  final List<Deck> decks;
  final int reviewed;
  final int lapses;
  final Duration spent;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final today = epochDayOf(DateTime.now());
    final tomorrow = store.decks.fold<int>(0, (s, d) => s + d.cards.where((x) => x.dueDay == today + 1).length);
    final m = spent.inMinutes, sec = spent.inSeconds % 60;
    Widget stat(String k, String v) => Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            Expanded(child: Text(k, style: sys(15, FontWeight.w600, color: c.ink))),
            Text(v, style: sys(15, FontWeight.w400, color: c.ink, tabular: true)),
          ]),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: RcTopBar(
        title: tr(zh: '复习完成', en: 'Review complete', zht: '複習完成', ja: '復習完了', ko: '복습 완료', de: 'Lernrunde fertig', fr: 'Révision terminée', es: 'Repaso completado', pt: 'Revisão concluída', it: 'Ripasso completato'),
        trailing: Builder(
          builder: (ctx) => IconButton(
            tooltip: tr(zh: '分享', en: 'Share', zht: '分享', ja: '共有', ko: '공유', de: 'Teilen', fr: 'Partager', es: 'Compartir', pt: 'Compartilhar', it: 'Condividi'),
            icon: Icon(Icons.ios_share, color: c.ink),
            onPressed: () => _share(ctx),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          children: [
            Center(
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(color: c.soft, shape: BoxShape.circle),
                child: Icon(Icons.check, size: 48, color: c.accent),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              tr(zh: '今天的 $reviewed 张\n复习完了。', en: 'That’s today’s\n$reviewed ${reviewed == 1 ? 'card' : 'cards'}.', zht: '今天的 $reviewed 張\n複習完了。', ja: '今日の$reviewed枚、\n復習完了。', ko: '오늘의 $reviewed장,\n복습 끝.', de: 'Das waren heute\n$reviewed ${reviewed == 1 ? 'Karte' : 'Karten'}.', fr: 'Et voilà vos\n$reviewed ${reviewed <= 1 ? 'carte' : 'cartes'} du jour.', es: 'Listas tus\n$reviewed ${reviewed == 1 ? 'tarjeta' : 'tarjetas'} de hoy.', pt: 'Pronto: seus\n$reviewed ${reviewed == 1 ? 'cartão' : 'cartões'} de hoje.', it: 'Fatto: le tue\n$reviewed ${reviewed == 1 ? 'carta' : 'carte'} di oggi.'),
              textAlign: TextAlign.center,
              style: RcText.page(c),
            ),
            const SizedBox(height: 8),
            Text(tr(zh: '剩下的交给记忆。', en: 'You’re done. Let memory do the rest.', zht: '剩下的交給記憶。', ja: 'あとは記憶にまかせて。', ko: '나머지는 기억에 맡기세요.', de: 'Fertig. Den Rest erledigt dein Gedächtnis.', fr: 'C’est fini. Laissez la mémoire faire le reste.', es: 'Ya está. Deja que la memoria haga el resto.', pt: 'Pronto. Deixe a memória fazer o resto.', it: 'Hai finito. Al resto pensa la memoria.'),
                textAlign: TextAlign.center, style: RcText.body(c).copyWith(color: c.muted)),
            const SizedBox(height: 24),
            stat(tr(zh: '复习卡片', en: 'Cards reviewed', zht: '複習卡片', ja: '復習したカード', ko: '복습한 카드', de: 'Gelernte Karten', fr: 'Cartes révisées', es: 'Tarjetas repasadas', pt: 'Cartões revisados', it: 'Carte ripassate'), '$reviewed'),
            stat(tr(zh: '用时', en: 'Time spent', zht: '用時', ja: '所要時間', ko: '걸린 시간', de: 'Dauer', fr: 'Temps passé', es: 'Tiempo', pt: 'Tempo gasto', it: 'Tempo impiegato'), tr(zh: '$m 分 $sec 秒', en: '$m min $sec sec', zht: '$m 分 $sec 秒', ja: '$m分$sec秒', ko: '$m분 $sec초', de: '$m Min. $sec Sek.', fr: '$m min $sec s', es: '$m min $sec s', pt: '$m min $sec s', it: '$m min $sec s')),
            stat(tr(zh: '答错后重学', en: 'Relearned after a miss', zht: '答錯後重學', ja: '間違えて再学習', ko: '틀려서 다시 학습', de: 'Nach Fehler neu gelernt', fr: 'Réapprises après erreur', es: 'Reaprendidas tras fallar', pt: 'Reaprendidos após erro', it: 'Riapprese dopo un errore'), tr(zh: '$lapses 张', en: '$lapses ${lapses == 1 ? 'card' : 'cards'}', zht: '$lapses 張', ja: '$lapses枚', ko: '$lapses장', de: '$lapses ${lapses == 1 ? 'Karte' : 'Karten'}', fr: '$lapses ${lapses <= 1 ? 'carte' : 'cartes'}', es: '$lapses ${lapses == 1 ? 'tarjeta' : 'tarjetas'}', pt: '$lapses ${lapses == 1 ? 'cartão' : 'cartões'}', it: '$lapses ${lapses == 1 ? 'carta' : 'carte'}')),
            stat(tr(zh: '明天到期', en: 'Due tomorrow', zht: '明天到期', ja: '明日の復習', ko: '내일 복습', de: 'Morgen fällig', fr: 'À revoir demain', es: 'Para mañana', pt: 'Para amanhã', it: 'Da ripassare domani'), tr(zh: '$tomorrow 张', en: '$tomorrow ${tomorrow == 1 ? 'card' : 'cards'}', zht: '$tomorrow 張', ja: '$tomorrow枚', ko: '$tomorrow장', de: '$tomorrow ${tomorrow == 1 ? 'Karte' : 'Karten'}', fr: '$tomorrow ${tomorrow <= 1 ? 'carte' : 'cartes'}', es: '$tomorrow ${tomorrow == 1 ? 'tarjeta' : 'tarjetas'}', pt: '$tomorrow ${tomorrow == 1 ? 'cartão' : 'cartões'}', it: '$tomorrow ${tomorrow == 1 ? 'carta' : 'carte'}')),
            const SizedBox(height: 16),
            RcNote(text: tr(
              zh: '下次复习由 FSRS 按你的作答和 ${(store.desiredRetention * 100).round()}% 目标保持率安排。',
              en: 'Next reviews are scheduled by FSRS, using your answers and ${(store.desiredRetention * 100).round()}% target retention.',
              zht: '下次複習由 FSRS 依你的作答和 ${(store.desiredRetention * 100).round()}% 目標保持率安排。',
              ja: '次の復習は、あなたの回答と目標保持率 ${(store.desiredRetention * 100).round()}% をもとに FSRS が決めます。',
              ko: '다음 복습은 답변과 목표 기억률 ${(store.desiredRetention * 100).round()}%를 바탕으로 FSRS가 정합니다.',
              de: 'Die nächsten Wiederholungen plant FSRS anhand deiner Antworten und ${(store.desiredRetention * 100).round()} % Ziel-Behaltensrate.',
              fr: 'Les prochaines révisions sont planifiées par FSRS selon vos réponses et une rétention visée de ${(store.desiredRetention * 100).round()} %.',
              es: 'FSRS programa los próximos repasos según tus respuestas y una retención objetivo del ${(store.desiredRetention * 100).round()} %.',
              pt: 'As próximas revisões são agendadas pelo FSRS com base nas suas respostas e em ${(store.desiredRetention * 100).round()}% de retenção desejada.',
              it: 'I prossimi ripassi sono pianificati da FSRS in base alle tue risposte e a una ritenzione obiettivo del ${(store.desiredRetention * 100).round()}%.',
            )),
            const SizedBox(height: 24),
            RcButton(label: tr(zh: '回到牌组', en: 'Back to decks', zht: '回到牌組', ja: 'デッキに戻る', ko: '덱으로 돌아가기', de: 'Zurück zu den Stapeln', fr: 'Retour aux paquets', es: 'Volver a los mazos', pt: 'Voltar aos baralhos', it: 'Torna ai mazzi'), onPressed: () => Navigator.of(context).pop()),
            const SizedBox(height: 4),
            Builder(
              builder: (ctx) => Center(
                child: RcLink(icon: Icons.ios_share, label: tr(zh: '分享这次复习', en: 'Share session', zht: '分享這次複習', ja: '今回の復習を共有', ko: '이번 복습 공유', de: 'Lernrunde teilen', fr: 'Partager la session', es: 'Compartir sesión', pt: 'Compartilhar sessão', it: 'Condividi sessione'), onPressed: () => _share(ctx)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _share(BuildContext context) async {
    final f = await renderSessionImage(reviewed: reviewed, spent: spent, when: DateTime.now());
    if (context.mounted) await shareFile(context, f);
  }
}
