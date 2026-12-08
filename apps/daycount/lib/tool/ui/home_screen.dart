import 'package:flutter/material.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../models.dart';
import '../store.dart';
import 'calendar_block.dart';
import 'detail_screen.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'edit_screen.dart';
import 'format.dart';
import 'settings_screen.dart';
import 'widgets_screen.dart';

/// "More days" in the order the user picked (pinned/soonest, title, newest).
List<CountdownEvent> moreDays(EventStore store, DateTime today) {
  final all = sortedEvents(store.events, today);
  if (all.isEmpty) return const [];
  final rest = all.skip(1).toList();
  switch (store.sortMode) {
    case 'az':
      rest.sort((a, b) => displayTitle(a).toLowerCase().compareTo(displayTitle(b).toLowerCase()));
    case 'added':
      final order = {for (var i = 0; i < store.events.length; i++) store.events[i].id: i};
      rest.sort((a, b) => order[b.id]!.compareTo(order[a.id]!));
  }
  return rest;
}

String sortLabel(String mode) => switch (mode) {
      'az' => tr(zh: '按名称', en: 'Title A–Z'),
      'added' => tr(zh: '最近添加', en: 'Newest added'),
      _ => tr(zh: '最近的日子在前', en: 'Soonest first'),
    };

void openDetail(BuildContext context, EventStore store, CountdownEvent e) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailScreen(store: store, eventId: e.id)));

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.store});
  final EventStore store;

  Future<void> _pickSort(BuildContext context) async {
    final c = DsColors.of(context);
    final mode = await dsSheet<String>(
      context,
      title: tr(zh: '排序', en: 'Sort'),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final m in const ['soon', 'az', 'added'])
            DsRow(
              title: sortLabel(m),
              onTap: () => Navigator.pop(ctx, m),
              trailing: m == store.sortMode ? Icon(Icons.check, color: c.accent) : null,
            ),
        ],
      ),
    );
    if (mode != null) store.setSort(mode);
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final today = dateOnly(DateTime.now());
        final all = sortedEvents(store.events, today);
        final featured = all.firstOrNull;
        final rest = moreDays(store, today);
        return Scaffold(
          backgroundColor: c.bg,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                    children: [
                      Row(children: [
                        Expanded(child: Text(Branding.appName, style: display(28, FontWeight.w400, height: 36, color: c.ink))),
                        IconButton(
                          tooltip: tr(zh: '设置', en: 'Settings'),
                          onPressed: () => Navigator.of(context)
                              .push(MaterialPageRoute(builder: (_) => SettingsScreen(store: store))),
                          icon: Icon(Icons.more_horiz, color: c.ink),
                        ),
                      ]),
                      const SizedBox(height: 26),
                      Text(todayLine(today), style: sys(14, FontWeight.w400, color: c.muted)),
                      const SizedBox(height: 18),
                      if (!store.loaded)
                        const SizedBox(height: 300)
                      else if (featured == null)
                        const _EmptyBlock()
                      else
                        CalendarBlock(event: featured, today: today, onTap: () => openDetail(context, store, featured)),
                      if (rest.isNotEmpty) ...[
                        const SizedBox(height: 26),
                        Row(children: [
                          Expanded(
                            child: Text(tr(zh: '其他重要日子', en: 'More days to keep'),
                                style: display(23, FontWeight.w400, height: 30, color: c.ink)),
                          ),
                          InkWell(
                            onTap: () => _pickSort(context),
                            borderRadius: BorderRadius.circular(DsRadius.control),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(tr(zh: '排序', en: 'Sort'), style: sys(15, FontWeight.w500, color: c.accent)),
                                const SizedBox(width: 6),
                                Icon(Icons.keyboard_arrow_down, size: 20, color: c.accent),
                              ]),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        for (final e in rest) DayRow(event: e, today: today, onTap: () => openDetail(context, store, e)),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(24, 4, 24, 8 + MediaQuery.of(context).viewPadding.bottom),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    DsButton(
                      label: tr(zh: '添加重要日子', en: 'Add a day'),
                      icon: Icons.add,
                      onPressed: store.loaded ? () => addDay(context, store) : null,
                    ),
                    const SizedBox(height: 6),
                    DsLink(
                      label: tr(zh: '桌面小组件', en: 'Home-screen widgets'),
                      icon: Icons.calendar_today_outlined,
                      color: c.muted,
                      onPressed: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => WidgetsScreen(store: store))),
                    ),
                  ]),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A list row: ink bar, title, date line, and the count in mono numerals.
class DayRow extends StatelessWidget {
  const DayRow({super.key, required this.event, required this.today, required this.onTap});
  final CountdownEvent event;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final s = statusOf(event, today);
    return Semantics(
      button: true,
      label: '${countPhrase(event, s)}, ${rowDate(event, s, today)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 5,
                height: 44,
                decoration: BoxDecoration(color: event.color, borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(event.emoji, style: emojiStyle(17)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(displayTitle(event),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: display(19, FontWeight.w400, height: 26, color: c.ink)),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Text(rowDate(event, s, today), style: sys(14, FontWeight.w400, height: 20, color: c.muted)),
                ]),
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (s.isToday)
                  Text(tr(zh: '今天', en: 'Today'), style: display(24, FontWeight.w400, height: 34, color: c.accent))
                else
                  Text('${s.absDays}', style: mono(28, height: 32, color: c.ink)),
                if (!s.isToday) Text(countWord(s), style: sys(12, FontWeight.w400, color: c.muted)),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyBlock extends StatelessWidget {
  const _EmptyBlock();

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: paperSheet(c),
      padding: const EdgeInsets.fromLTRB(30, 44, 30, 44),
      child: Column(children: [
        Text('0', style: sys(120, FontWeight.w400, height: 132, color: c.line, tabular: true)),
        const SizedBox(height: 8),
        Text(tr(zh: '还没有日子', en: 'No days yet'),
            style: display(30, FontWeight.w400, height: 38, color: c.ink)),
        const SizedBox(height: 10),
        Text(
          tr(
            zh: '加一个生日、旅行或考试，它会出现在这页日历上，也能放到桌面小组件。',
            en: 'Add a birthday, a trip or an exam. It lands on this page and on your home-screen widget.',
          ),
          textAlign: TextAlign.center,
          style: DsText.body(c).copyWith(color: c.muted),
        ),
      ]),
    );
  }
}
