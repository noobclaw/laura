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
          zht: '免費版最多記 ${EventStore.freeLimit} 個日子，你已經記滿了。',
          ja: '無料版で記録できるのは ${EventStore.freeLimit} 件までで、すべて使っています。',
          ko: '무료 버전은 ${EventStore.freeLimit}개까지 저장할 수 있고 모두 사용 중입니다.',
          de: 'Die Gratisversion speichert ${EventStore.freeLimit} Tage, und alle sind belegt.',
          fr: 'La version gratuite garde ${EventStore.freeLimit} jours, et ils sont tous utilisés.',
          es: 'El plan gratuito guarda ${EventStore.freeLimit} días y ya los usas todos.',
          pt: 'O plano gratuito guarda ${EventStore.freeLimit} dias e todos estão em uso.',
          it: 'Il piano gratuito conserva ${EventStore.freeLimit} giorni e sono tutti occupati.',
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
      setState(() => _titleError = tr(zh: '给这个日子起个名字，比如「妈妈的生日」。', en: 'Give the day a name, like “Mum’s birthday”.', zht: '幫這個日子取個名字，例如「媽媽的生日」。', ja: 'この日に名前を付けてください（例：「母の誕生日」）。', ko: '이 날의 이름을 정해 주세요. 예: ‘엄마 생신’', de: 'Gib dem Tag einen Namen, z. B. „Mamas Geburtstag“.', fr: 'Donnez un nom à ce jour, par exemple « Anniversaire de maman ».', es: 'Ponle un nombre al día, como «Cumpleaños de mamá».', pt: 'Dê um nome ao dia, como “Aniversário da mãe”.', it: 'Dai un nome al giorno, ad esempio «Compleanno della mamma».'));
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
            content: Text(tr(zh: '已保存修改', en: 'Changes saved', zht: '已儲存修改', ja: '変更を保存しました', ko: '변경 내용을 저장했습니다', de: 'Änderungen gespeichert', fr: 'Modifications enregistrées', es: 'Cambios guardados', pt: 'Alterações salvas', it: 'Modifiche salvate'), style: sys(14, FontWeight.w500, color: Colors.white)),
            action: SnackBarAction(
              label: tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'),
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
          reason: tr(zh: '前两种墨色免费，其余六种随 Pro 解锁。', en: 'Two inks are free. Pro unlocks the other six.', zht: '前兩種墨色免費，其餘六種隨 Pro 解鎖。', ja: '2 色は無料。残りの 6 色は Pro で使えます。', ko: '2가지 색은 무료이고 나머지 6가지는 Pro에서 열립니다.', de: 'Zwei Farben sind gratis. Pro schaltet die anderen sechs frei.', fr: 'Deux encres sont gratuites. Pro débloque les six autres.', es: 'Dos tintas son gratis. Pro desbloquea las otras seis.', pt: 'Duas tintas são grátis. O Pro libera as outras seis.', it: 'Due inchiostri sono gratis. Pro sblocca gli altri sei.'));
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
        title: widget.initial == null ? tr(zh: '新的日子', en: 'New day', zht: '新的日子', ja: '新しい日', ko: '새로운 날', de: 'Neuer Tag', fr: 'Nouveau jour', es: 'Nuevo día', pt: 'Novo dia', it: 'Nuovo giorno') : tr(zh: '编辑日子', en: 'Edit day', zht: '編輯', ja: '編集', ko: '편집', de: 'Bearbeiten', fr: 'Modifier', es: 'Editar', pt: 'Editar', it: 'Modifica'),
        trailing: TextButton(
          onPressed: _save,
          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 44)),
          child: Text(tr(zh: '保存', en: 'Save', zht: '儲存', ja: '保存', ko: '저장', de: 'Sichern', fr: 'Enregistrer', es: 'Guardar', pt: 'Salvar', it: 'Salva'), style: sys(17, FontWeight.w600, color: c.accent)),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          children: [
            DsField(
              label: tr(zh: '名称', en: 'Title', zht: '名稱', ja: 'タイトル', ko: '제목', de: 'Titel', fr: 'Titre', es: 'Título', pt: 'Título', it: 'Titolo'),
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
            toggle(tr(zh: '每年重复', en: 'Repeat yearly', zht: '每年重複', ja: '毎年繰り返す', ko: '매년 반복', de: 'Jährlich wiederholen', fr: 'Répéter chaque année', es: 'Repetir cada año', pt: 'Repetir todo ano', it: 'Ripeti ogni anno'), _yearly, (v) => setState(() => _yearly = v)),
            toggle(tr(zh: '置顶到首页和小组件', en: 'Pin to home & widget', zht: '置頂到首頁和小工具', ja: 'ホームとウィジェットに固定', ko: '홈과 위젯에 고정', de: 'Auf Start & Widget anheften', fr: 'Épingler à l’accueil et au widget', es: 'Fijar en inicio y widget', pt: 'Fixar no início e no widget', it: 'Fissa in home e nel widget'), _pinned, (v) => setState(() => _pinned = v)),
            sectionHead(tr(zh: '标记', en: 'Symbol', zht: '標記', ja: 'マーク', ko: '표시', de: 'Symbol', fr: 'Symbole', es: 'Símbolo', pt: 'Símbolo', it: 'Simbolo'), tr(zh: '这一天的记号', en: 'Your day’s mark', zht: '這一天的記號', ja: 'この日のしるし', ko: '이 날의 표시', de: 'Das Zeichen deines Tages', fr: 'La marque de votre jour', es: 'La marca de tu día', pt: 'A marca do seu dia', it: 'Il segno del tuo giorno')),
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
            sectionHead(tr(zh: '颜色', en: 'Color', zht: '顏色', ja: '色', ko: '색상', de: 'Farbe', fr: 'Couleur', es: 'Color', pt: 'Cor', it: 'Colore'), tr(zh: '八种墨色', en: '8 ink colors', zht: '八種墨色', ja: 'インク 8 色', ko: '잉크 8가지', de: '8 Tintenfarben', fr: '8 encres', es: '8 tintas', pt: '8 tintas', it: '8 inchiostri')),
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
              label: tr(zh: '备注', en: 'Note', zht: '備註', ja: 'メモ', ko: '메모', de: 'Notiz', fr: 'Note', es: 'Nota', pt: 'Nota', it: 'Nota'),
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
                Text(tr(zh: '日期', en: 'Date', zht: '日期', ja: '日付', ko: '날짜', de: 'Datum', fr: 'Date', es: 'Fecha', pt: 'Data', it: 'Data'), style: DsText.small(c, w: FontWeight.w500)),
                const SizedBox(height: 4),
                Text(
                  longDate(date),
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
      label: locked ? tr(zh: 'Pro 墨色', en: 'Pro ink', zht: 'Pro 墨色', ja: 'Pro のインク', ko: 'Pro 잉크', de: 'Pro-Tinte', fr: 'Encre Pro', es: 'Tinta Pro', pt: 'Tinta Pro', it: 'Inchiostro Pro') : tr(zh: '墨色', en: 'Ink', zht: '墨色', ja: 'インク', ko: '잉크', de: 'Tinte', fr: 'Encre', es: 'Tinta', pt: 'Tinta', it: 'Inchiostro'),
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
                monthTitle(first),
                style: sys(14, FontWeight.w500, color: c.muted),
              ),
            ),
          ),
          IconButton(
            tooltip: tr(zh: '上个月', en: 'Previous month', zht: '上個月', ja: '前の月', ko: '이전 달', de: 'Vorheriger Monat', fr: 'Mois précédent', es: 'Mes anterior', pt: 'Mês anterior', it: 'Mese precedente'),
            onPressed: () => setState(() => _month = DateTime(first.year, first.month - 1)),
            icon: Icon(Icons.chevron_left, color: c.muted),
          ),
          IconButton(
            tooltip: tr(zh: '下个月', en: 'Next month', zht: '下個月', ja: '次の月', ko: '다음 달', de: 'Nächster Monat', fr: 'Mois suivant', es: 'Mes siguiente', pt: 'Próximo mês', it: 'Mese successivo'),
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
