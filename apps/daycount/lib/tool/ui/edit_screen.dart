import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/review_prompt.dart';
import '../models.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';
import 'paywall_screen.dart';

/// "Add a day": the free plan keeps [EventStore.freeLimit]; past that the
/// paywall says so instead of an editor that cannot save.
Future<void> addDay(BuildContext context, EventStore store) async {
  if (store.atLimit) {
    await showPaywall(context, store,
        reason: tr(
          zh: '免费版最多记 ${EventStore.freeLimit} 个日子，你已经记满了。',
          en: 'The free plan keeps ${EventStore.freeLimit} days, and yours are all in use.',
        ));
    if (!store.pro || !context.mounted) return;
  }
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditScreen(store: store)));
}

class EditScreen extends StatefulWidget {
  const EditScreen({super.key, required this.store, this.initial});
  final EventStore store;

  /// Null = a new day.
  final CountdownEvent? initial;

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late DateTime _date;
  late String _emoji;
  late int _color;
  late bool _pinned;
  late bool _yearly;
  String? _titleError;

  EventStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    _title = TextEditingController(text: e?.title ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _date = e != null ? dateOnly(e.date) : dateOnly(DateTime.now());
    _emoji = e?.emoji ?? '📅';
    _color = inkOf(e?.colorValue ?? kEventColors.first);
    _pinned = e?.pinned ?? false;
    _yearly = e?.yearlyRepeat ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (_title.text.trim().isEmpty) {
      setState(() => _titleError = tr(zh: '给这个日子起个名字，比如「妈妈的生日」。', en: 'Give the day a name, like “Mum’s birthday”.'));
      return;
    }
    final e = widget.initial;
    if (e == null) {
      store.add(
        title: _title.text,
        date: _date,
        emoji: _emoji,
        colorValue: _color,
        pinned: _pinned,
        yearlyRepeat: _yearly,
        note: _note.text,
      );
      // Core action for the store-rating prompt: a day saved.
      unawaited(ReviewPrompt.noteCoreAction());
    } else {
      // Snapshot for Undo: every edit can be taken back from the toast.
      final before = (e.title, e.date, e.emoji, e.colorValue, e.pinned, e.yearlyRepeat, e.note);
      final messenger = ScaffoldMessenger.of(context);
      final c = DsColors.of(context);
      final dark = Theme.of(context).brightness == Brightness.dark;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            behavior: SnackBarBehavior.floating,
            // An Undo toast must still time out (see ds_widgets.dart dsToast).
            persist: false,
            backgroundColor: dark ? const Color(0xFF514A43) : const Color(0xFF322E2B),
            content: Text(tr(zh: '已保存修改', en: 'Changes saved'), style: sys(14, FontWeight.w500, color: Colors.white)),
            action: SnackBarAction(
              label: tr(zh: '撤销', en: 'Undo'),
              textColor: c.soft,
              onPressed: () {
                e
                  ..title = before.$1
                  ..date = before.$2
                  ..emoji = before.$3
                  ..colorValue = before.$4
                  ..pinned = before.$5
                  ..yearlyRepeat = before.$6
                  ..note = before.$7;
                store.update(e);
              },
            ),
          ));
      });
      e
        ..title = _title.text
        ..date = _date
        ..emoji = _emoji
        ..colorValue = _color
        ..pinned = _pinned
        ..yearlyRepeat = _yearly
        ..note = _note.text;
      store.update(e);
    }
    Navigator.of(context).pop();
  }

  Future<void> _pickColor(int i) async {
    final value = kEventColors[i];
    if (i >= kFreeColorCount && !store.pro) {
      await showPaywall(context, store,
          reason: tr(zh: '前两种墨色免费，其余六种随 Pro 解锁。', en: 'Two inks are free. Pro unlocks the other six.'));
      if (!store.pro || !mounted) return;
    }
    setState(() => _color = value);
  }

  Future<void> _jumpDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (picked != null) setState(() => _date = dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    Widget sectionHead(String title, String hint) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 12),
          child: Row(children: [
            Expanded(child: Text(title, style: sys(18, FontWeight.w700, color: c.ink))),
            Text(hint, style: sys(14, FontWeight.w400, color: c.muted)),
          ]),
        );
    Widget toggle(String label, bool value, ValueChanged<bool> onChanged) => MergeSemantics(
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
            child: Row(children: [
              Expanded(child: Text(label, style: sys(16, FontWeight.w400, color: c.ink))),
              CupertinoSwitch(
                value: value,
                onChanged: onChanged,
                activeTrackColor: c.accent,
                inactiveTrackColor: c.line,
              ),
            ]),
          ),
        );
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(
        title: widget.initial == null ? tr(zh: '新的日子', en: 'New day') : tr(zh: '编辑日子', en: 'Edit day'),
        trailing: TextButton(
          onPressed: _save,
          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 44)),
          child: Text(tr(zh: '保存', en: 'Save'), style: sys(17, FontWeight.w600, color: c.accent)),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: [
            DsField(
              label: tr(zh: '名称', en: 'Title'),
              controller: _title,
              error: _titleError,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
            ),
            const SizedBox(height: 12),
            _DateField(date: _date, onTap: _jumpDate),
            const SizedBox(height: 16),
            MonthCalendar(selected: _date, onSelect: (d) => setState(() => _date = d), onTitleTap: _jumpDate),
            const SizedBox(height: 8),
            toggle(tr(zh: '每年重复', en: 'Repeat yearly'), _yearly, (v) => setState(() => _yearly = v)),
            toggle(tr(zh: '置顶到首页和小组件', en: 'Pin to home & widget'), _pinned, (v) => setState(() => _pinned = v)),
            sectionHead(tr(zh: '标记', en: 'Symbol'), tr(zh: '这一天的记号', en: 'Your day’s mark')),
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: kEventEmojis.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final e = kEventEmojis[i];
                  final sel = e == _emoji;
                  return Semantics(
                    selected: sel,
                    button: true,
                    child: GestureDetector(
                      onTap: () => setState(() => _emoji = e),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: sel ? c.soft : c.bg,
                          borderRadius: BorderRadius.circular(DsRadius.control),
                          border: Border.all(color: sel ? c.accent : c.line, width: sel ? 1.5 : 1),
                        ),
                        child: Text(e, style: emojiStyle(22)),
                      ),
                    ),
                  );
                },
              ),
            ),
            sectionHead(tr(zh: '颜色', en: 'Color'), tr(zh: '八种墨色', en: '8 ink colors')),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < kEventColors.length; i++)
                  _InkDot(
                    color: Color(kEventColors[i]),
                    selected: kEventColors[i] == _color,
                    locked: i >= kFreeColorCount && !store.pro,
                    onTap: () => _pickColor(i),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            DsField(
              label: tr(zh: '备注', en: 'Note'),
              controller: _note,
              maxLines: 4,
              minLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.date, required this.onTap});
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DsRadius.control),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: c.paper,
            borderRadius: BorderRadius.circular(DsRadius.control),
            border: Border.all(color: c.line),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(zh: '日期', en: 'Date'), style: DsText.small(c, w: FontWeight.w500)),
                const SizedBox(height: 4),
                Text(
                  tr(zh: '${date.year}年${date.month}月${date.day}日', en: '${date.day} ${monthName(date.month)} ${date.year}'),
                  style: DsText.body(c).copyWith(fontSize: 17),
                ),
              ]),
            ),
            Icon(Icons.calendar_today_outlined, color: c.ink, size: 24),
          ]),
        ),
      ),
    );
  }
}

class _InkDot extends StatelessWidget {
  const _InkDot({required this.color, required this.selected, required this.locked, required this.onTap});
  final Color color;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: locked ? tr(zh: 'Pro 墨色', en: 'Pro ink') : tr(zh: '墨色', en: 'Ink'),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 44,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: selected ? Border.all(color: c.bg, width: 2) : null,
                boxShadow: selected ? [BoxShadow(color: color, spreadRadius: 2)] : null,
              ),
              child: selected
                  ? const Icon(Icons.check, color: Colors.white, size: 20)
                  : locked
                      ? const Icon(Icons.lock_outline, color: Colors.white, size: 16)
                      : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Inline month grid, Monday first. The month title jumps to any year.
class MonthCalendar extends StatefulWidget {
  const MonthCalendar({super.key, required this.selected, required this.onSelect, this.onTitleTap});
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback? onTitleTap;

  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar> {
  late DateTime _month = DateTime(widget.selected.year, widget.selected.month);

  @override
  void didUpdateWidget(MonthCalendar old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      _month = DateTime(widget.selected.year, widget.selected.month);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final first = _month;
    final lead = first.weekday - 1;
    final days = DateTime(first.year, first.month + 1, 0).day;
    final today = dateOnly(DateTime.now());
    final cells = <Widget>[
      for (final w in weekdayInitials())
        Center(child: Text(w, style: sys(14, FontWeight.w400, color: c.ink))),
      for (var i = 0; i < lead; i++) const SizedBox(),
      for (var d = 1; d <= days; d++) _day(c, DateTime(first.year, first.month, d), today),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(DsRadius.sheet),
        border: Border.all(color: c.line),
      ),
      child: Column(children: [
        Row(children: [
          const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: widget.onTitleTap,
              child: Text(
                tr(zh: '${first.year}年${first.month}月', en: '${monthName(first.month)} ${first.year}'),
                style: sys(14, FontWeight.w500, color: c.muted),
              ),
            ),
          ),
          IconButton(
            tooltip: tr(zh: '上个月', en: 'Previous month'),
            onPressed: () => setState(() => _month = DateTime(first.year, first.month - 1)),
            icon: Icon(Icons.chevron_left, color: c.muted),
          ),
          IconButton(
            tooltip: tr(zh: '下个月', en: 'Next month'),
            onPressed: () => setState(() => _month = DateTime(first.year, first.month + 1)),
            icon: Icon(Icons.chevron_right, color: c.muted),
          ),
        ]),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.32,
          mainAxisSpacing: 0,
          children: cells,
        ),
      ]),
    );
  }

  Widget _day(DsColors c, DateTime d, DateTime today) {
    final sel = d == dateOnly(widget.selected);
    final isToday = d == today;
    return Semantics(
      button: true,
      selected: sel,
      label: fullDate(d),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSelect(d),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 46,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: sel ? c.accent : null,
              borderRadius: BorderRadius.circular(DsRadius.control),
              border: !sel && isToday ? Border.all(color: c.line) : null,
            ),
            child: Text('${d.day}',
                style: sys(15, FontWeight.w400, color: sel ? c.onAccent : c.ink, tabular: true)),
          ),
        ),
      ),
    );
  }
}
