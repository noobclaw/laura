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
      Rating.again => tr(zh: '重来', en: 'Again'),
      Rating.hard => tr(zh: '困难', en: 'Hard'),
      Rating.good => tr(zh: '良好', en: 'Good'),
      Rating.easy => tr(zh: '简单', en: 'Easy'),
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
                  child: Text(tr(zh: '已复习 ${_seen.length}', en: '${_seen.length} reviewed'),
                      style: RcText.small(c).copyWith(fontSize: 14), ),
                ),
                Text(tr(zh: '剩 $remaining 张', en: '$remaining left'),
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
                  label: tr(zh: '显示答案', en: 'Reveal answer'),
                  onPressed: () => setState(() => _revealed = true),
                )
              else ...[
                Center(
                  child: Text(tr(zh: '记得怎么样？', en: 'How well did you remember?'),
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
                              ? tr(zh: '本轮再来', en: 'this session')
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
                    child: Text(tr(zh: '再试一次', en: 'One more try'), style: sys(13, FontWeight.w600, color: c.ink)),
                  )
                else if (label != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(label!, style: RcText.small(c).copyWith(fontSize: 14)),
                  ),
                Text(front, textAlign: TextAlign.center, style: nunito(back == null ? 34 : 30, FontWeight.w700, height: back == null ? 42 : 38, color: c.ink)),
                if (back == null) ...[
                  const SizedBox(height: 22),
                  Text(tr(zh: '轻点卡片看答案', en: 'Tap the card to reveal'), style: sys(14, FontWeight.w500, color: c.accent)),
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
        title: tr(zh: '复习完成', en: 'Review complete'),
        trailing: Builder(
          builder: (ctx) => IconButton(
            tooltip: tr(zh: '分享', en: 'Share'),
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
              tr(zh: '今天的 $reviewed 张\n复习完了。', en: 'That’s today’s\n$reviewed ${reviewed == 1 ? 'card' : 'cards'}.'),
              textAlign: TextAlign.center,
              style: RcText.page(c),
            ),
            const SizedBox(height: 8),
            Text(tr(zh: '剩下的交给记忆。', en: 'You’re done. Let memory do the rest.'),
                textAlign: TextAlign.center, style: RcText.body(c).copyWith(color: c.muted)),
            const SizedBox(height: 24),
            stat(tr(zh: '复习卡片', en: 'Cards reviewed'), '$reviewed'),
            stat(tr(zh: '用时', en: 'Time spent'), tr(zh: '$m 分 $sec 秒', en: '$m min $sec sec')),
            stat(tr(zh: '答错后重学', en: 'Relearned after a miss'), tr(zh: '$lapses 张', en: '$lapses ${lapses == 1 ? 'card' : 'cards'}')),
            stat(tr(zh: '明天到期', en: 'Due tomorrow'), tr(zh: '$tomorrow 张', en: '$tomorrow ${tomorrow == 1 ? 'card' : 'cards'}')),
            const SizedBox(height: 16),
            RcNote(text: tr(
              zh: '下次复习由 FSRS 按你的作答和 ${(store.desiredRetention * 100).round()}% 目标保持率安排。',
              en: 'Next reviews are scheduled by FSRS, using your answers and ${(store.desiredRetention * 100).round()}% target retention.',
            )),
            const SizedBox(height: 24),
            RcButton(label: tr(zh: '回到牌组', en: 'Back to decks'), onPressed: () => Navigator.of(context).pop()),
            const SizedBox(height: 4),
            Builder(
              builder: (ctx) => Center(
                child: RcLink(icon: Icons.ios_share, label: tr(zh: '分享这次复习', en: 'Share session'), onPressed: () => _share(ctx)),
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
