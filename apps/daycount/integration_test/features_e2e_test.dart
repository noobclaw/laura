// G8e acceptance: every user-facing feature of Daybird (倒数日), driven
// through the UI on the iOS simulator, then checked against what actually
// happened (persisted file re-read into a fresh store, day counts against an
// independent Julian-day calculation, widget data, the share PNG).
//
// Feature list (PLAN.md, store/listing.md, store-aso/spec.json, the UI):
//  F1  Empty state on first launch ("No days yet" + Add a day)
//  F2  Title is required (visible error, nothing saved)
//  F3  Add a future one-off day: title, inline calendar (month arrows + day),
//      emoji, ink color, pin toggle, note -> count down "N days until"
//  F4  Add a past day -> count up "N days since"
//  F5  Add a day for today -> "Today"
//  F6  Repeat yearly (birthday): rolls forward to the next occurrence,
//      row says "repeats yearly"
//  F7  Repeat yearly, this year's date already passed -> next year
//  F8  Leap day 29 Feb yearly -> 28 Feb in a common year
//  F9  Yearly day whose first date is still ahead counts to that date
//  F10 Free plan keeps 5 days: the 6th Add opens the paywall with the reason
//  F11 Ink colors: 2 free, the other 6 open the paywall
//  F12 Edit a day + "Changes saved" toast + Undo
//  F13 Delete with confirm (Keep it / Delete) + "Deleted" toast + Undo
//  F14 Undo of a delete is refused (with a message) when the free plan is full
//  F15 Pin / unpin from the detail page (toast + Undo); pinned day leads home
//  F16 Sort "More days": Soonest first / Title A–Z / Newest added (persisted)
//  F17 Detail page: big count, full target date, yearly On/Off, note
//  F18 Home-screen widgets page: previews of the pinned day, Refresh widget
//      (toast + the data handed to WidgetKit through the App Group)
//  F19 Settings: Pro card, Language (immediate switch, persisted), Privacy
//      policy, Refresh widget, Rate (presence only), Restore purchases,
//      About (version)
//  F20 Paywall: Pro benefits, store price (or $1.99 fallback), Unlock Pro
//      gives a visible answer, Terms of use, Privacy policy
//  F21 Pro unlocked (purchase delivery is SYNTHETIC: StoreKit has no product
//      on the simulator, so the test calls the same onUnlocked callback that
//      main.dart hands PurchaseService) -> paywall closes, 6th day allowed,
//      all inks, Settings says Unlocked, persisted
//  F22 Rating prompt asked after the 3rd saved day (the system sheet itself
//      is replaced by ReviewPrompt.requestOverride; counts the request)
//  F23 Long title and double-tap Save (no overflow, no duplicate)
//  F24 Dark mode screens
//  F25 Share a day: 1080 × 1350 PNG, note hidden unless switched on
//  F26 Edge dates (leap years, year end, DST weekends) against the
//      independent calculation
//  F27 Everything survives a reload (fresh store reading the saved file)
//  F28 A save that fails (temp path blocked) is announced, not silent
//
// Not drivable here: the real home-screen widget rendering (WidgetKit
// extension), the App Store purchase sheet, the system rating sheet and the
// App Store page behind "Rate this app" (it would leave the app).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_widget/home_widget.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:daycount/core/json_file_store.dart';
import 'package:daycount/core/l10n.dart';
import 'package:daycount/core/purchase.dart';
import 'package:daycount/core/review_prompt.dart';
import 'package:daycount/main.dart' as app;
import 'package:daycount/tool/models.dart';
import 'package:daycount/tool/store.dart';
import 'package:daycount/tool/ui/calendar_block.dart';
import 'package:daycount/tool/ui/edit_screen.dart';
import 'package:daycount/tool/ui/format.dart';
import 'package:daycount/tool/ui/home_screen.dart';
import 'package:daycount/tool/ui/paywall_screen.dart';
import 'package:daycount/tool/ui/share_screen.dart';

const lang = String.fromEnvironment('SHOT_LANG', defaultValue: 'en');

Future<void> settle(WidgetTester t, [int ms = 1500]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

// ---- Independent date arithmetic (Julian day numbers, own leap rule) ----
int jdn(int y, int m, int d) {
  final a = (14 - m) ~/ 12;
  final yy = y + 4800 - a;
  final mm = m + 12 * a - 3;
  return d + (153 * mm + 2) ~/ 5 + 365 * yy + yy ~/ 4 - yy ~/ 100 + yy ~/ 400 - 32045;
}

bool leap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
int monthLen(int y, int m) => const [31, 0, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1] == 0
    ? (leap(y) ? 29 : 28)
    : const [31, 0, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1];

/// (y, m, d) the day points at: one-off = itself; yearly = first occurrence
/// on/after today, never before the anchor itself.
(int, int, int) expectTarget((int, int, int) anchor, (int, int, int) today, bool yearly) {
  if (!yearly) return anchor;
  if (jdn(anchor.$1, anchor.$2, anchor.$3) > jdn(today.$1, today.$2, today.$3)) return anchor;
  for (var y = today.$1; y <= today.$1 + 1; y++) {
    final d = anchor.$3 <= monthLen(y, anchor.$2) ? anchor.$3 : monthLen(y, anchor.$2);
    if (jdn(y, anchor.$2, d) >= jdn(today.$1, today.$2, today.$3)) return (y, anchor.$2, d);
  }
  throw StateError('unreachable');
}

int expectDays((int, int, int) anchor, (int, int, int) today, bool yearly) {
  final t = expectTarget(anchor, today, yearly);
  return jdn(t.$1, t.$2, t.$3) - jdn(today.$1, today.$2, today.$3);
}

(int, int, int) ymd(DateTime d) => (d.year, d.month, d.day);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Daybird features end to end', timeout: const Timeout(Duration(minutes: 30)), (t) async {
    await AppLanguage.set(lang);
    var reviewAsks = 0;
    // SYNTHETIC: the system rating sheet is replaced by a counter.
    ReviewPrompt.requestOverride = () async => reviewAsks++;
    app.main();
    await settle(t, 3000);
    final store = app.tool.store;
    for (var i = 0; i < 50 && !store.loaded; i++) {
      await settle(t, 200);
    }
    final failures = <String>[];
    void check(bool ok, String what) {
      debugPrint('${ok ? 'PASS' : 'FAIL'} $what');
      if (!ok) failures.add(what);
    }

    var shot = 0;
    Future<void> snap(String name) async {
      shot++;
      await binding.takeScreenshot('e2e-${shot.toString().padLeft(2, '0')}-$name');
    }

    // Overflow / layout errors are failures too, but must not abort the run.
    final origOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final msg = details.exceptionAsString();
      debugPrint('FLUTTER ERROR: $msg\n${details.stack}');
      failures.add('Flutter error: ${msg.split('\n').first}');
      debugPrint('E2E SUMMARY: ABORTED after ${failures.length} FAIL ($lang)');
      origOnError?.call(details);
    };

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final t0 = ymd(today);
    DateTime plus(int d) => DateTime(today.year, today.month, today.day + d);

    NavigatorState nav() => t.state<NavigatorState>(find.byType(Navigator).first);
    final vScroll = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    bool exists(Finder f) {
      try {
        return f.evaluate().isNotEmpty;
      } catch (_) {
        return false; // a `.first` over nothing
      }
    }

    Future<void> reveal(Finder f) async {
      if (!exists(f)) {
        await t.scrollUntilVisible(f, 120, scrollable: vScroll.first, maxScrolls: 60);
      }
      await t.ensureVisible(f.first);
      await settle(t, 400);
    }

    Future<void> openSettings() async {
      final f = find.byTooltip(tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni'));
      if (!exists(f)) await t.scrollUntilVisible(f, -300, scrollable: vScroll.first, maxScrolls: 30);
      await t.tap(f);
    }

    Future<void> tapText(String s, {bool scroll = false}) async {
      final f = find.text(s);
      if (scroll) await reveal(f);
      await t.tap(f.last);
      await settle(t, 900);
    }

    bool shows(String s) => find.text(s).evaluate().isNotEmpty;
    bool showsPart(String s) => find.textContaining(s, findRichText: true).evaluate().isNotEmpty;
    Finder switchFor(String label) => find.descendant(
        of: find.ancestor(of: find.text(label), matching: find.byType(Row)),
        matching: find.byType(CupertinoSwitch));
    Finder ink(int i) => find.byWidgetPredicate((w) =>
        w is AnimatedContainer &&
        w.decoration is BoxDecoration &&
        (w.decoration! as BoxDecoration).shape == BoxShape.circle &&
        (w.decoration! as BoxDecoration).color == Color(kEventColors[i]));
    void clearSnack() => t.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first).removeCurrentSnackBar();
    bool snackShows(String part) => find
        .descendant(of: find.byType(SnackBar), matching: find.textContaining(part))
        .evaluate()
        .isNotEmpty;
    Future<bool> waitFor(bool Function() cond, {int ms = 6000}) async {
      for (var i = 0; i < ms ~/ 100; i++) {
        if (cond()) return true;
        await t.pump(const Duration(milliseconds: 100));
      }
      return cond();
    }

    Future<EventStore> reload() async {
      await settle(t, 800);
      final s = EventStore();
      await s.load();
      return s;
    }

    CountdownEvent byTitle(String title) {
      final e = store.events.where((e) => e.title == title).firstOrNull;
      if (e != null) return e;
      check(false, 'a day titled "$title" exists');
      return CountdownEvent(id: 'missing', title: '', date: DateTime(1900));
    }

    // Pick a date on the inline calendar of the open editor, starting from the
    // month it shows now ([shown]).
    Future<void> pickDate(DateTime shown, DateTime d) async {
      final steps = (d.year * 12 + d.month) - (shown.year * 12 + shown.month);
      final tip = steps > 0 ? tr(zh: '下个月', en: 'Next month', zht: '下個月', ja: '次の月', ko: '다음 달', de: 'Nächster Monat', fr: 'Mois suivant', es: 'Mes siguiente', pt: 'Próximo mês', it: 'Mese successivo') : tr(zh: '上个月', en: 'Previous month', zht: '上個月', ja: '前の月', ko: '이전 달', de: 'Vorheriger Monat', fr: 'Mois précédent', es: 'Mes anterior', pt: 'Mês anterior', it: 'Mese precedente');
      for (var i = 0; i < steps.abs(); i++) {
        await t.tap(find.byTooltip(tip));
        await t.pump(const Duration(milliseconds: 60));
      }
      await settle(t, 400);
      final header = monthTitle(d);
      check(shows(header), 'calendar navigated to $header');
      await t.tap(find.descendant(of: find.byType(MonthCalendar), matching: find.text('${d.day}')).first);
      await settle(t, 400);
    }

    final saveLabel = tr(zh: '保存', en: 'Save', zht: '儲存', ja: '保存', ko: '저장', de: 'Sichern', fr: 'Enregistrer', es: 'Guardar', pt: 'Salvar', it: 'Salva');
    final addLabel = tr(zh: '添加重要日子', en: 'Add a day', zht: '新增重要日子', ja: '日を追加', ko: '날 추가하기', de: 'Tag hinzufügen', fr: 'Ajouter un jour', es: 'Añadir un día', pt: 'Adicionar dia', it: 'Aggiungi un giorno');

    Future<void> addViaUi({
      required String title,
      required DateTime date,
      String? emoji,
      int? color,
      bool pin = false,
      bool yearly = false,
      String note = '',
      String? shotName,
      void Function()? whileOpen,
    }) async {
      await tapText(addLabel);
      check(find.byType(EditScreen).evaluate().isNotEmpty, 'Add a day opens the editor ($title)');
      await t.enterText(find.byType(TextField).first, title);
      await settle(t, 300);
      await pickDate(today, date);
      final dateLine = longDate(date);
      check(shows(dateLine), 'date field shows the picked day ($dateLine)');
      if (yearly) {
        await reveal(find.text(tr(zh: '每年重复', en: 'Repeat yearly', zht: '每年重複', ja: '毎年繰り返す', ko: '매년 반복', de: 'Jährlich wiederholen', fr: 'Répéter chaque année', es: 'Repetir cada año', pt: 'Repetir todo ano', it: 'Ripeti ogni anno')));
        await t.tap(switchFor(tr(zh: '每年重复', en: 'Repeat yearly', zht: '每年重複', ja: '毎年繰り返す', ko: '매년 반복', de: 'Jährlich wiederholen', fr: 'Répéter chaque année', es: 'Repetir cada año', pt: 'Repetir todo ano', it: 'Ripeti ogni anno')).first);
        await settle(t, 300);
      }
      if (pin) {
        await reveal(find.text(tr(zh: '置顶到首页和小组件', en: 'Pin to home & widget', zht: '置頂到首頁和小工具', ja: 'ホームとウィジェットに固定', ko: '홈과 위젯에 고정', de: 'Auf Start & Widget anheften', fr: 'Épingler à l’accueil et au widget', es: 'Fijar en inicio y widget', pt: 'Fixar no início e no widget', it: 'Fissa in home e nel widget')));
        await t.tap(switchFor(tr(zh: '置顶到首页和小组件', en: 'Pin to home & widget', zht: '置頂到首頁和小工具', ja: 'ホームとウィジェットに固定', ko: '홈과 위젯에 고정', de: 'Auf Start & Widget anheften', fr: 'Épingler à l’accueil et au widget', es: 'Fijar en inicio y widget', pt: 'Fixar no início e no widget', it: 'Fissa in home e nel widget')).first);
        await settle(t, 300);
      }
      if (emoji != null) {
        await reveal(find.text(kEventEmojis.first));
        await t.scrollUntilVisible(find.text(emoji), 120,
            scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right).first);
        await settle(t, 300);
        await t.tap(find.text(emoji).first);
        await settle(t, 300);
      }
      if (color != null) {
        await reveal(ink(color));
        await t.tap(ink(color));
        await settle(t, 500);
      }
      if (note.isNotEmpty) {
        await reveal(find.text(tr(zh: '备注', en: 'Note', zht: '備註', ja: 'メモ', ko: '메모', de: 'Notiz', fr: 'Note', es: 'Nota', pt: 'Nota', it: 'Nota')));
        await t.enterText(find.byType(TextField).last, note);
        await settle(t, 300);
      }
      if (shotName != null) await snap(shotName);
      whileOpen?.call();
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t, 300);
      await t.tap(find.text(saveLabel));
      await settle(t, 1500);
    }

    Future<void> openDetailOf(String title) async {
      final f = find.text(title);
      if (!exists(f)) {
        final rich = find.textContaining(title, findRichText: true);
        if (rich.evaluate().isEmpty) await reveal(f);
      }
      final target = f.evaluate().isNotEmpty ? f.first : find.textContaining(title, findRichText: true).first;
      await t.ensureVisible(target);
      await t.tap(target);
      await settle(t, 1500);
    }

    /// The detail page shows [days] (or "Today") and the target's full date.
    void detailShows(String what, int days, (int, int, int) target) {
      final count = days == 0 ? tr(zh: '今天', en: 'Today', zht: '今天', ja: '今日', ko: '오늘', de: 'Heute', fr: 'Aujourd’hui', es: 'Hoy', pt: 'Hoje', it: 'Oggi') : '${days.abs()}';
      check(shows(count), '$what: detail shows $count');
      final full = fullDate(DateTime(target.$1, target.$2, target.$3));
      check(shows(full), '$what: detail shows target date $full');
    }

    // ---------------- F1 empty state ----------------
    check(store.events.isEmpty, 'F1 fresh install starts with no days');
    check(shows(tr(zh: '还没有日子', en: 'No days yet', zht: '還沒有日子', ja: 'まだ日がありません', ko: '아직 날이 없어요', de: 'Noch keine Tage', fr: 'Aucun jour pour l’instant', es: 'Aún no hay días', pt: 'Nenhum dia ainda', it: 'Ancora nessun giorno')), 'F1 empty page says No days yet');
    check(shows(addLabel), 'F1 Add a day button on the first screen');
    check(shows(todayLine(today)), 'F1 home shows today ${todayLine(today)}');
    await snap('empty');

    // ---------------- F2 title required ----------------
    await tapText(addLabel);
    await t.tap(find.text(saveLabel));
    await settle(t, 800);
    check(showsPart(tr(zh: '给这个日子起个名字', en: 'Give the day a name', zht: '幫這個日子取個名字', ja: 'この日に名前を付けてください', ko: '이 날의 이름을 정해 주세요', de: 'Gib dem Tag einen Namen', fr: 'Donnez un nom à ce jour', es: 'Ponle un nombre al día', pt: 'Dê um nome ao dia', it: 'Dai un nome al giorno')), 'F2 empty title shows a visible error');
    check(store.events.isEmpty, 'F2 nothing saved without a title');
    await snap('title-required');
    nav().pop();
    await settle(t);

    // ---------------- F3 future one-off, pinned, emoji, color, note ----------------
    final trip = tr(zh: '冰岛之旅', en: 'Iceland trip');
    final tripNote = tr(zh: '10:20 的航班，落地后取车。', en: 'Flight at 10:20, pick up the car after landing.');
    final tripDate = plus(40);
    await addViaUi(title: trip, date: tripDate, emoji: '✈️', color: 1, pin: true, note: tripNote, shotName: 'edit-filled');
    check(store.events.length == 1, 'F3 one day saved');
    final e1 = byTitle(trip);
    check(e1.pinned && e1.emoji == '✈️' && e1.colorValue == kEventColors[1] && e1.note == tripNote,
        'F3 saved pin, emoji, ink 2 and note');
    check(dateOnly(e1.date) == tripDate, 'F3 saved date is the tapped day $tripDate');
    final tripDays = expectDays(ymd(tripDate), t0, false);
    check(tripDays == 40, 'F3 independent count is 40 days');
    check(find.descendant(of: find.byType(CalendarBlock), matching: find.text('$tripDays')).evaluate().isNotEmpty,
        'F3 home calendar block shows $tripDays');
    check(find.descendant(of: find.byType(CalendarBlock), matching: find.text(tr(zh: '天后', en: 'days until', zht: '天後', ja: '日後', ko: '일 남음', de: 'Tage bis', fr: 'jours avant', es: 'días para', pt: 'dias até', it: 'giorni a'))).evaluate().isNotEmpty,
        'F3 block says days until');
    check(find.descendant(of: find.byType(CalendarBlock), matching: find.text(tr(zh: '已置顶', en: 'Pinned', zht: '已置頂', ja: '固定中', ko: '고정됨', de: 'Angeheftet', fr: 'Épinglé', es: 'Fijado', pt: 'Fixado', it: 'Fissato'))).evaluate().isNotEmpty,
        'F3 block shows the Pinned tag');
    await snap('home-one-day');

    // ---------------- F4 past day ----------------
    final moved = tr(zh: '搬进新家', en: 'Moved into our home');
    final movedDate = plus(-47);
    await addViaUi(title: moved, date: movedDate, emoji: '🏠');
    final movedDays = expectDays(ymd(movedDate), t0, false);
    check(movedDays == -47, 'F4 independent count is -47');
    check(find.descendant(of: find.widgetWithText(DayRow, moved), matching: find.text('47')).evaluate().isNotEmpty,
        'F4 home row shows 47');
    check(find.descendant(of: find.widgetWithText(DayRow, moved), matching: find.text(tr(zh: '天前', en: 'days since', zht: '天前', ja: '日前', ko: '일 지남', de: 'Tage seit', fr: 'jours depuis', es: 'días desde', pt: 'dias desde', it: 'giorni da'))).evaluate().isNotEmpty,
        'F4 home row says days since');

    // ---------------- F5 today ----------------
    final dentist = tr(zh: '看牙医', en: 'Dentist');
    await addViaUi(title: dentist, date: today);
    check(find.descendant(of: find.widgetWithText(DayRow, dentist), matching: find.text(tr(zh: '今天', en: 'Today', zht: '今天', ja: '今日', ko: '오늘', de: 'Heute', fr: 'Aujourd’hui', es: 'Hoy', pt: 'Hoje', it: 'Oggi'))).evaluate().isNotEmpty,
        'F5 home row for today says Today');
    await settle(t, 1500);
    // ---------------- F22 rating prompt after the third saved day ----------------
    check(reviewAsks == 1, 'F22 rating prompt requested once after the 3rd saved day (asked $reviewAsks)');

    // ---------------- F6 yearly birthday, still ahead this year ----------------
    final mum = tr(zh: '妈妈的生日', en: 'Mum’s birthday');
    final next35 = plus(35);
    final mumAnchor = DateTime(next35.year - 1, next35.month, next35.day);
    await addViaUi(title: mum, date: mumAnchor, emoji: '🎂', yearly: true);
    final mumDays = expectDays(ymd(mumAnchor), t0, true);
    check(mumDays == 35, 'F6 independent next birthday is in 35 days ($mumDays)');
    final mumRow = find.widgetWithText(DayRow, mum);
    await reveal(mumRow);
    check(find.descendant(of: mumRow, matching: find.text('$mumDays')).evaluate().isNotEmpty, 'F6 row shows $mumDays');
    check(find.descendant(of: mumRow, matching: find.textContaining(tr(zh: '每年重复', en: 'repeats yearly', zht: '每年重複', ja: '毎年', ko: '매년 반복', de: 'jährlich', fr: 'chaque année', es: 'cada año', pt: 'todo ano', it: 'ogni anno'))).evaluate().isNotEmpty,
        'F6 row says repeats yearly');

    // ---------------- F8 leap day (29 Feb 2024, yearly) ----------------
    final leapTitle = tr(zh: '闰日纪念', en: 'Leap day');
    final leapAnchor = DateTime(2024, 2, 29);
    await addViaUi(title: leapTitle, date: leapAnchor, yearly: true);
    final leapTarget = expectTarget((2024, 2, 29), t0, true);
    final leapDays = expectDays((2024, 2, 29), t0, true);
    check(dateOnly(byTitle(leapTitle).date) == leapAnchor, 'F8 saved anchor is 29 Feb 2024');
    check(leapTarget.$3 == (leap(leapTarget.$1) ? 29 : 28), 'F8 independent target ${leapTarget.$1}-${leapTarget.$2}-${leapTarget.$3}');
    await snap('home-five-days');
    await openDetailOf(leapTitle);
    detailShows('F8 leap day', leapDays, leapTarget);
    check(shows(tr(zh: '开', en: 'On', zht: '開', ja: 'オン', ko: '켬', de: 'An', fr: 'Oui', es: 'Sí', pt: 'Sim', it: 'Sì')), 'F17 detail says Repeats yearly On');
    await snap('detail-leap-day');
    nav().pop();
    await settle(t);

    // ---------------- F17 detail of the trip (note, pinned, Off) ----------------
    await openDetailOf(trip);
    detailShows('F17 trip', tripDays, ymd(tripDate));
    check(shows(tripNote), 'F17 detail shows the note');
    check(shows(tr(zh: '关', en: 'Off', zht: '關', ja: 'オフ', ko: '끔', de: 'Aus', fr: 'Non', es: 'No', pt: 'Não', it: 'No')), 'F17 detail says Repeats yearly Off');
    check(shows(tr(zh: '已置顶到首页和小组件', en: 'Pinned to home & widget', zht: '已置頂到首頁和小工具', ja: 'ホームとウィジェットに固定', ko: '홈과 위젯에 고정됨', de: 'Auf Start & Widget angeheftet', fr: 'Épinglé à l’accueil et au widget', es: 'Fijado en inicio y widget', pt: 'Fixado no início e no widget', it: 'Fissato in home e nel widget')), 'F17 detail says pinned');
    await snap('detail-trip');

    // ---------------- F11 locked inks open the paywall ----------------
    await tapText(tr(zh: '编辑', en: 'Edit day', zht: '編輯', ja: '編集', ko: '편집', de: 'Bearbeiten', fr: 'Modifier', es: 'Editar', pt: 'Editar', it: 'Modifica'));
    await reveal(ink(4));
    check(find.descendant(of: find.byType(EditScreen), matching: find.byIcon(Icons.lock_outline)).evaluate().length == 6,
        'F11 six inks show a lock on the free plan');
    await t.tap(ink(4));
    await settle(t, 1500);
    check(showsPart(tr(zh: '前两种墨色免费', en: 'Two inks are free', zht: '前兩種墨色免費', ja: '2 色は無料', ko: '2가지 색은 무료', de: 'Zwei Farben sind gratis', fr: 'Deux encres sont gratuites', es: 'Dos tintas son gratis', pt: 'Duas tintas são grátis', it: 'Due inchiostri sono gratis')), 'F11 locked ink opens the paywall with the reason');
    await snap('paywall-ink');
    await t.tap(find.byIcon(Icons.close).last);
    await settle(t);
    nav().pop(); // leave the editor without saving
    await settle(t);
    check(byTitle(trip).colorValue == kEventColors[1], 'F11 color unchanged after closing the paywall');

    // ---------------- F12 edit + Changes saved + Undo ----------------
    await tapText(tr(zh: '编辑', en: 'Edit day', zht: '編輯', ja: '編集', ko: '편집', de: 'Bearbeiten', fr: 'Modifier', es: 'Editar', pt: 'Editar', it: 'Modifica'));
    final trip2 = '$trip 2027';
    await t.enterText(find.byType(TextField).first, trip2);
    await settle(t, 300);
    FocusManager.instance.primaryFocus?.unfocus();
    await tapText(saveLabel);
    check(byTitle(trip2).id == e1.id, 'F12 title edited in place');
    check(await waitFor(() => snackShows(tr(zh: '已保存修改', en: 'Changes saved', zht: '已儲存修改', ja: '変更を保存しました', ko: '변경 내용을 저장했습니다', de: 'Änderungen gespeichert', fr: 'Modifications enregistrées', es: 'Cambios guardados', pt: 'Alterações salvas', it: 'Modifiche salvate'))), 'F12 toast says Changes saved');
    check(shows(trip2), 'F12 detail shows the new title');
    await snap('edit-saved-toast');
    await t.tap(find.descendant(of: find.byType(SnackBar), matching: find.text(tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'))).last);
    await settle(t, 1200);
    check(store.events.any((e) => e.title == trip) && !store.events.any((e) => e.title == trip2), 'F12 Undo restores the old title');
    check((await reload()).events.any((e) => e.title == trip), 'F12 undone title is what is saved on disk');

    // ---------------- F15 pin / unpin with Undo ----------------
    await tapText(tr(zh: '取消置顶', en: 'Unpin day', zht: '取消置頂', ja: '固定を解除', ko: '고정 해제', de: 'Lösen', fr: 'Désépingler', es: 'No fijar', pt: 'Desafixar', it: 'Sblocca'));
    check(!byTitle(trip).pinned, 'F15 Unpin day unpins');
    check(await waitFor(() => snackShows(tr(zh: '已取消置顶', en: 'Unpinned', zht: '已取消置頂', ja: '固定を解除しました', ko: '고정 해제됨', de: 'Nicht mehr angeheftet', fr: 'Désépinglé', es: 'Ya no está fijado', pt: 'Desafixado', it: 'Non più fissato'))), 'F15 toast says Unpinned');
    await t.tap(find.descendant(of: find.byType(SnackBar), matching: find.text(tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'))).last);
    await settle(t, 1000);
    check(byTitle(trip).pinned, 'F15 Undo pins it again');
    nav().pop();
    await settle(t);
    // Pin the past day too: pinned days lead, upcoming before past.
    await openDetailOf(moved);
    await tapText(tr(zh: '置顶', en: 'Pin day', zht: '置頂', ja: '固定する', ko: '고정', de: 'Anheften', fr: 'Épingler', es: 'Fijar', pt: 'Fixar', it: 'Fissa'));
    check(byTitle(moved).pinned, 'F15 Pin day pins');
    check(await waitFor(() => snackShows(tr(zh: '已置顶到首页和小组件', en: 'Pinned to home & widget', zht: '已置頂到首頁和小工具', ja: 'ホームとウィジェットに固定', ko: '홈과 위젯에 고정됨', de: 'Auf Start & Widget angeheftet', fr: 'Épinglé à l’accueil et au widget', es: 'Fijado en inicio y widget', pt: 'Fixado no início e no widget', it: 'Fissato in home e nel widget'))), 'F15 toast says Pinned');
    nav().pop();
    await settle(t);
    check(find.descendant(of: find.byType(CalendarBlock), matching: find.textContaining(trip, findRichText: true)).evaluate().isNotEmpty,
        'F15 with two pinned days the upcoming one leads home');
    // Unpin the trip: the pinned past day must now lead.
    await openDetailOf(trip);
    await tapText(tr(zh: '取消置顶', en: 'Unpin day', zht: '取消置頂', ja: '固定を解除', ko: '고정 해제', de: 'Lösen', fr: 'Désépingler', es: 'No fijar', pt: 'Desafixar', it: 'Sblocca'));
    nav().pop();
    await settle(t);
    check(find.descendant(of: find.byType(CalendarBlock), matching: find.textContaining(moved, findRichText: true)).evaluate().isNotEmpty,
        'F15 the only pinned day (a past one) leads home');
    await snap('home-pinned-past');
    // Back to: trip pinned, moved not pinned.
    await openDetailOf(moved);
    await tapText(tr(zh: '取消置顶', en: 'Unpin day', zht: '取消置頂', ja: '固定を解除', ko: '고정 해제', de: 'Lösen', fr: 'Désépingler', es: 'No fijar', pt: 'Desafixar', it: 'Sblocca'));
    nav().pop();
    await settle(t);
    await openDetailOf(trip);
    await tapText(tr(zh: '置顶', en: 'Pin day', zht: '置頂', ja: '固定する', ko: '고정', de: 'Anheften', fr: 'Épingler', es: 'Fijar', pt: 'Fixar', it: 'Fissa'));
    nav().pop();
    await settle(t);
    check(byTitle(trip).pinned && !byTitle(moved).pinned, 'F15 state back to: trip pinned only');

    // ---------------- F10 free limit: 5 days ----------------
    check(store.events.length == 5 && !store.pro, 'F10 five days on the free plan');
    await tapText(addLabel);
    check(find.byType(EditScreen).evaluate().isEmpty, 'F10 6th Add does not open the editor');
    check(showsPart(tr(zh: '免费版最多记 5 个日子', en: 'The free plan keeps 5 days', zht: '免費版最多記 5 個日子', ja: '無料版で記録できるのは 5 件まで', ko: '무료 버전은 5개까지 저장할 수 있고', de: 'Die Gratisversion speichert 5 Tage', fr: 'La version gratuite garde 5 jours', es: 'El plan gratuito guarda 5 días', pt: 'O plano gratuito guarda 5 dias', it: 'Il piano gratuito conserva 5 giorni')), 'F10 paywall explains the 5-day limit');
    check(showsPart(r'$') || showsPart('¥') || showsPart('€') || showsPart('£'), 'F20 paywall shows a price');
    await snap('paywall-limit');
    await t.tap(find.byIcon(Icons.close).last);
    await settle(t);
    check(store.events.length == 5, 'F10 still five days after closing the paywall');

    // ---------------- F13 delete: Keep it, Delete, Undo ----------------
    await openDetailOf(dentist);
    await tapText(tr(zh: '删除这个日子', en: 'Delete this day', zht: '刪除這個日子', ja: 'この日を削除', ko: '이 날 삭제', de: 'Diesen Tag löschen', fr: 'Supprimer ce jour', es: 'Eliminar este día', pt: 'Excluir este dia', it: 'Elimina questo giorno'), scroll: true);
    check(showsPart(tr(zh: '删除「$dentist」', en: 'Delete “$dentist”', zht: '刪除「$dentist」', ja: '「$dentist」を削除', ko: '‘$dentist’을(를) 삭제', de: '„$dentist“ löschen', fr: 'Supprimer « $dentist »', es: '¿Eliminar «$dentist»', pt: 'Excluir “$dentist”', it: 'Eliminare «$dentist»')), 'F13 confirm dialog names the day');
    await snap('delete-confirm');
    await tapText(tr(zh: '保留', en: 'Keep it', zht: '保留', ja: '残す', ko: '유지', de: 'Behalten', fr: 'Garder', es: 'Conservar', pt: 'Manter', it: 'Tieni'));
    check(store.events.any((e) => e.title == dentist), 'F13 Keep it keeps the day');
    await tapText(tr(zh: '删除这个日子', en: 'Delete this day', zht: '刪除這個日子', ja: 'この日を削除', ko: '이 날 삭제', de: 'Diesen Tag löschen', fr: 'Supprimer ce jour', es: 'Eliminar este día', pt: 'Excluir este dia', it: 'Elimina questo giorno'), scroll: true);
    await t.tap(find.text(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina')).last);
    check(await waitFor(() => snackShows(tr(zh: '已删除「$dentist」', en: 'Deleted “$dentist”', zht: '已刪除「$dentist」', ja: '「$dentist」を削除しました', ko: '‘$dentist’ 삭제됨', de: '„$dentist“ gelöscht', fr: '« $dentist » supprimé', es: '«$dentist» eliminado', pt: '“$dentist” excluído', it: '«$dentist» eliminato'))), 'F13 toast says Deleted “$dentist”');
    check(!store.events.any((e) => e.title == dentist), 'F13 Delete removes the day');
    await snap('deleted-toast');
    await t.pump(const Duration(milliseconds: 200));
    final onDisk = (await JsonFileStore('daycount.json').read())?['events'] as List<dynamic>? ?? [];
    check(!onDisk.any((e) => (e as Map)['title'] == dentist), 'F13 deletion saved on disk');
    await t.tap(find.descendant(of: find.byType(SnackBar), matching: find.text(tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'))).last);
    await settle(t, 1000);
    check(store.events.any((e) => e.title == dentist), 'F13 Undo brings the day back');
    check((await reload()).events.any((e) => e.title == dentist), 'F13 restored day saved on disk');

    // ---------------- F14 undo refused when the free plan filled up meanwhile ----------------
    await openDetailOf(dentist);
    await tapText(tr(zh: '删除这个日子', en: 'Delete this day', zht: '刪除這個日子', ja: 'この日を削除', ko: '이 날 삭제', de: 'Diesen Tag löschen', fr: 'Supprimer ce jour', es: 'Eliminar este día', pt: 'Excluir este dia', it: 'Elimina questo giorno'), scroll: true);
    await t.tap(find.text(tr(zh: '删除', en: 'Delete', zht: '刪除', ja: '削除', ko: '삭제', de: 'Löschen', fr: 'Supprimer', es: 'Eliminar', pt: 'Excluir', it: 'Elimina')).last);
    await waitFor(() => snackShows(tr(zh: '已删除「$dentist」', en: 'Deleted “$dentist”', zht: '已刪除「$dentist」', ja: '「$dentist」を削除しました', ko: '‘$dentist’ 삭제됨', de: '„$dentist“ gelöscht', fr: '« $dentist » supprimé', es: '«$dentist» eliminado', pt: '“$dentist” excluído', it: '«$dentist» eliminato')));
    // A day added while the toast is up (added directly: the editor would hide the toast).
    final filler = tr(zh: '补位', en: 'Filler');
    store.add(title: filler, date: plus(3));
    await settle(t, 300);
    await t.tap(find.descendant(of: find.byType(SnackBar), matching: find.text(tr(zh: '撤销', en: 'Undo', zht: '復原', ja: '取り消す', ko: '실행 취소', de: 'Rückgängig', fr: 'Annuler', es: 'Deshacer', pt: 'Desfazer', it: 'Annulla'))).last);
    await settle(t, 1200);
    check(!store.events.any((e) => e.title == dentist) && store.events.length == EventStore.freeLimit,
        'F14 undo did not make a sixth free day');
    check(await waitFor(() => snackShows(tr(zh: '没能撤销', en: 'could not be undone', zht: '無法復原', ja: '取り消せませんでした', ko: '되돌릴 수 없습니다', de: 'ließ sich nicht rückgängig machen', fr: 'impossible d’annuler', es: 'no se pudo deshacer', pt: 'não foi possível desfazer', it: 'impossibile annullare'))), 'F14 says why the undo failed');
    await snap('undo-refused');
    store.delete(byTitle(filler));
    await settle(t, 500);

    // ---------------- F16 sort ----------------
    Future<List<String>> rowTitles() async {
      await settle(t, 600);
      return [for (final e in moreDays(store, dateOnly(DateTime.now()))) e.title];
    }

    List<String> onScreenRows() => [
          for (final el in find.byType(DayRow).evaluate()) (el.widget as DayRow).event.title,
        ];
    Future<void> pickSort(String label) async {
      await reveal(find.text(tr(zh: '排序', en: 'Sort', zht: '排序', ja: '並べ替え', ko: '정렬', de: 'Sortieren', fr: 'Trier', es: 'Ordenar', pt: 'Ordenar', it: 'Ordina')));
      await tapText(tr(zh: '排序', en: 'Sort', zht: '排序', ja: '並べ替え', ko: '정렬', de: 'Sortieren', fr: 'Trier', es: 'Ordenar', pt: 'Ordenar', it: 'Ordina'));
      await tapText(label);
    }

    await pickSort(tr(zh: '按名称', en: 'Title A–Z', zht: '依名稱', ja: 'タイトル順', ko: '제목순', de: 'Titel A–Z', fr: 'Titre A–Z', es: 'Título A–Z', pt: 'Título A–Z', it: 'Titolo A–Z'));
    final az = await rowTitles();
    final azExpect = [...az]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    check(store.sortMode == 'az' && az.join('|') == azExpect.join('|'), 'F16 Title A–Z orders rows ${az.join(', ')}');
    check(onScreenRows().join('|') == az.take(onScreenRows().length).join('|'), 'F16 rows on screen follow A–Z');
    await snap('sort-az');
    await pickSort(tr(zh: '最近添加', en: 'Newest added', zht: '最近新增', ja: '追加の新しい順', ko: '최근 추가순', de: 'Zuletzt hinzugefügt', fr: 'Ajout récent', es: 'Añadidos recientes', pt: 'Adicionados recentes', it: 'Aggiunti di recente'));
    final added = await rowTitles();
    final order = [for (final e in store.events) e.title].reversed.where((x) => x != byTitle(trip).title).toList();
    check(added.join('|') == order.join('|'), 'F16 Newest added orders rows ${added.join(', ')}');
    check((await reload()).sortMode == 'added', 'F16 sort choice saved on disk');
    await pickSort(tr(zh: '最近的日子在前', en: 'Soonest first', zht: '最近的日子在前', ja: '近い日から', ko: '가까운 날짜순', de: 'Nächste zuerst', fr: 'Les plus proches', es: 'Los más próximos', pt: 'Mais próximos', it: 'I più vicini'));
    final soon = await rowTitles();
    final soonDays = [for (final x in soon) statusOf(byTitle(x), today).days];
    var ordered = true;
    for (var i = 1; i < soonDays.length; i++) {
      final a = soonDays[i - 1], b = soonDays[i];
      if (a >= 0 && b >= 0 && a > b) ordered = false;
      if (a < 0 && b >= 0) ordered = false;
      if (a < 0 && b < 0 && a < b) ordered = false;
    }
    check(ordered, 'F16 Soonest first: upcoming soonest first, then most recent past ($soonDays)');

    // ---------------- F18 widgets page ----------------
    await reveal(find.text(tr(zh: '桌面小组件', en: 'Home-screen widgets', zht: '桌面小工具', ja: 'ホーム画面ウィジェット', ko: '홈 화면 위젯', de: 'Home-Bildschirm-Widgets', fr: 'Widgets d’écran d’accueil', es: 'Widgets de inicio', pt: 'Widgets da tela inicial', it: 'Widget della schermata Home')));
    await tapText(tr(zh: '桌面小组件', en: 'Home-screen widgets', zht: '桌面小工具', ja: 'ホーム画面ウィジェット', ko: '홈 화면 위젯', de: 'Home-Bildschirm-Widgets', fr: 'Widgets d’écran d’accueil', es: 'Widgets de inicio', pt: 'Widgets da tela inicial', it: 'Widget della schermata Home'));
    check(find.text('$tripDays').evaluate().length >= 2, 'F18 small widget previews show the pinned day count $tripDays');
    await snap('widgets');
    await tapText(tr(zh: '刷新小组件', en: 'Refresh widget', zht: '重新整理小工具', ja: 'ウィジェットを更新', ko: '위젯 새로고침', de: 'Widget aktualisieren', fr: 'Actualiser le widget', es: 'Actualizar widget', pt: 'Atualizar widget', it: 'Aggiorna widget'), scroll: true);
    check(await waitFor(() => snackShows(tr(zh: '小组件已刷新', en: 'Widget refreshed', zht: '小工具已重新整理', ja: 'ウィジェットを更新しました', ko: '위젯을 새로고침했습니다', de: 'Widget aktualisiert', fr: 'Widget actualisé', es: 'Widget actualizado', pt: 'Widget atualizado', it: 'Widget aggiornato'))), 'F18 toast says Widget refreshed');
    try {
      final wTitle = await HomeWidget.getWidgetData<String>('dc_title');
      final wDate = await HomeWidget.getWidgetData<String>('dc_date_iso');
      final wHas = await HomeWidget.getWidgetData<String>('dc_has_event');
      final iso = '${tripDate.year}-${tripDate.month.toString().padLeft(2, '0')}-${tripDate.day.toString().padLeft(2, '0')}';
      check(wTitle == trip && wDate == iso && wHas == 'true', 'F18 widget data = pinned day ($wTitle, $wDate, $wHas)');
    } catch (e) {
      check(false, 'F18 widget data readable from the App Group ($e)');
    }
    nav().pop();
    await settle(t);

    // ---------------- F19 settings ----------------
    await openSettings();
    await settle(t);
    check(shows(tr(zh: '倒数日 Pro', en: 'Daybird Pro', zht: '倒數日 Pro', ja: 'Daybird Pro', ko: 'Daybird Pro', de: 'Daybird Pro', fr: 'Daybird Pro', es: 'Daybird Pro', pt: 'Daybird Pro', it: 'Daybird Pro')), 'F19 settings starts with the Pro card');
    check(shows(tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua')), 'F19 language row present');
    check(shows(tr(zh: '给我们评分', en: 'Rate this app', zht: '為我們評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app')), 'F19 Rate this app row present');
    check(shows(tr(zh: '倒数日 · 版本 1.1.4', en: 'Daybird · Version 1.1.4', zht: 'Daybird · 版本 1.1.4', ja: 'Daybird · バージョン 1.1.4', ko: 'Daybird · 버전 1.1.4', de: 'Daybird · Version 1.1.4', fr: 'Daybird · Version 1.1.4', es: 'Daybird · Versión 1.1.4', pt: 'Daybird · Versão 1.1.4', it: 'Daybird · Versione 1.1.4')), 'F19 About shows version 1.1.4');
    await snap('settings');
    await tapText(tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'));
    check(showsPart(tr(zh: '不收集、不存储、也不传输任何个人数据', en: 'does not collect, store, or transmit any personal data', zht: '不收集、不儲存，也不傳輸任何個人資料', ja: '個人データを収集、保存、送信しません', ko: '어떤 개인 데이터도 수집·저장·전송하지 않습니다', de: 'erhebt, speichert und überträgt keine personenbezogenen Daten', fr: 'ne collecte, ne stocke et ne transmet aucune donnée personnelle', es: 'no recopila, almacena ni transmite ningún dato personal', pt: 'não coleta, armazena nem transmite nenhum dado pessoal', it: 'non raccoglie, conserva né trasmette alcun dato personale')),
        'F19 privacy policy page opens');
    nav().pop();
    await settle(t);
    await tapText(tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Informazioni'));
    check(showsPart(tr(zh: '全部在本机运行', en: 'all on your device', zht: '全部在本機運行', ja: 'すべて端末内で', ko: '모두 기기 안에서', de: 'komplett auf deinem Gerät', fr: 'entièrement sur votre appareil', es: 'todo en tu dispositivo', pt: 'tudo no seu aparelho', it: 'tutto sul tuo dispositivo')), 'F19 About page opens');
    nav().pop();
    await settle(t);
    await tapText(tr(zh: '刷新小组件', en: 'Refresh widget', zht: '重新整理小工具', ja: 'ウィジェットを更新', ko: '위젯 새로고침', de: 'Widget aktualisieren', fr: 'Actualiser le widget', es: 'Actualizar widget', pt: 'Atualizar widget', it: 'Aggiorna widget'));
    check(await waitFor(() => snackShows(tr(zh: '小组件已刷新', en: 'Widget refreshed', zht: '小工具已重新整理', ja: 'ウィジェットを更新しました', ko: '위젯을 새로고침했습니다', de: 'Widget aktualisiert', fr: 'Widget actualisé', es: 'Widget actualizado', pt: 'Widget atualizado', it: 'Widget aggiornato'))), 'F19 settings Refresh widget answers');

    // Language: switch to the other one, immediately, and persisted.
    final other = lang == 'zh' ? 'en' : 'zh';
    await tapText(tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'));
    await tapText(AppLanguage.label(other));
    await settle(t, 2000);
    check(AppLanguage.effectiveCode == other, 'F19 language switched to $other');
    final otherName = other == 'zh' ? '倒数日' : 'Daybird';
    check(shows(otherName) || shows(other == 'zh' ? '设置' : 'Settings'), 'F19 screen redrawn in $other at once');
    check((await JsonFileStore('language.json').read())?['code'] == other, 'F19 language choice saved');
    await snap('language-switched');
    while (nav().canPop()) {
      nav().pop();
      await settle(t, 500);
    }
    await AppLanguage.set(lang);
    await settle(t, 2000);
    check(AppLanguage.effectiveCode == lang, 'F19 language back to $lang');

    // ---------------- F20 paywall from settings ----------------
    await openSettings();
    await settle(t);
    await tapText(tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro を見る', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'));
    check(shows(tr(zh: '记下每一个重要日子', en: 'Keep every important date', zht: '記下每一個重要日子', ja: '大切な日をすべて記録', ko: '소중한 날을 모두 기록', de: 'Jedes wichtige Datum behalten', fr: 'Gardez chaque date importante', es: 'Guarda cada fecha importante', pt: 'Guarde cada data importante', it: 'Conserva ogni data importante')) &&
            shows(tr(zh: '八种墨色随便选', en: 'Choose all eight ink colors', zht: '八種墨色隨你選', ja: 'インク 8 色すべて', ko: '잉크 8가지 모두 사용', de: 'Alle acht Tintenfarben', fr: 'Les huit encres', es: 'Las ocho tintas', pt: 'Todas as oito tintas', it: 'Tutti gli otto inchiostri')),
        'F20 paywall lists the Pro benefits');
    check(shows(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti')), 'F20 paywall has Restore purchases');
    await snap('paywall');
    await tapText(tr(zh: '解锁 Pro', en: 'Unlock Pro', zht: '解鎖 Pro', ja: 'Pro を解除', ko: 'Pro 잠금 해제', de: 'Pro freischalten', fr: 'Débloquer Pro', es: 'Desbloquear Pro', pt: 'Desbloquear Pro', it: 'Sblocca Pro'));
    check(await waitFor(() => find.byType(SnackBar).evaluate().isNotEmpty, ms: 20000),
        'F20 Unlock Pro gives a visible answer on the simulator');
    final snackText = [
      for (final el in find.descendant(of: find.byType(SnackBar), matching: find.byType(Text)).evaluate())
        (el.widget as Text).data ?? '',
    ].join(' ');
    debugPrint('INFO Unlock Pro answer: $snackText');
    await snap('unlock-answer');
    clearSnack();
    await settle(t, 600);
    await tapText(tr(zh: '使用条款', en: 'Terms of use', zht: '使用條款', ja: '利用規約', ko: '이용 약관', de: 'Nutzungsbedingungen', fr: 'Conditions d’utilisation', es: 'Condiciones de uso', pt: 'Termos de uso', it: 'Condizioni d’uso'), scroll: true);
    check(showsPart('apple.com/legal/internet-services/itunes/dev/stdeula'), 'F20 Terms of use shows the EULA link');
    nav().pop();
    await settle(t);

    // ---------------- F21 Pro delivered (SYNTHETIC delivery, real app path) ----------------
    store.unlockPro(); // what main.dart passes as PurchaseService onUnlocked
    PurchaseService.instance.unlocked.value++;
    await settle(t, 1500);
    check(store.pro, 'F21 Pro flag on');
    check(find.byType(PaywallScreen).evaluate().isEmpty && shows(tr(zh: '已解锁', en: 'Unlocked', zht: '已解鎖', ja: '解除済み', ko: '해제됨', de: 'Freigeschaltet', fr: 'Débloqué', es: 'Desbloqueado', pt: 'Desbloqueado', it: 'Sbloccato')),
        'F21 paywall closed itself, Settings says Unlocked');
    check(shows(tr(zh: 'Pro 已解锁', en: 'Pro is unlocked', zht: 'Pro 已解鎖', ja: 'Pro は解除済み', ko: 'Pro 잠금 해제됨', de: 'Pro ist freigeschaltet', fr: 'Pro est débloqué', es: 'Pro está desbloqueado', pt: 'Pro desbloqueado', it: 'Pro è sbloccato')), 'F21 Restore row says Pro is unlocked');
    await snap('settings-pro');
    check((await reload()).pro, 'F21 Pro saved on disk');
    nav().pop();
    await settle(t);

    // F9 + F21: a sixth day, yearly with a first date still ahead, Pro ink.
    final wedding = tr(zh: '婚礼', en: 'Wedding');
    final weddingDate = DateTime(today.year + 2, 3, 1);
    final countBefore = store.events.length;
    check(countBefore >= EventStore.freeLimit - 1, 'F21 starting from $countBefore days');
    // Fill to the free limit first so the next save is beyond it.
    while (store.events.length < EventStore.freeLimit) {
      store.add(title: 'Pad ${store.events.length}', date: plus(200 + store.events.length));
    }
    await settle(t, 600);
    await addViaUi(
      title: wedding,
      date: weddingDate,
      emoji: '💍',
      color: 4,
      yearly: true,
      whileOpen: () => check(
          find.descendant(of: find.byType(EditScreen), matching: find.byIcon(Icons.lock_outline)).evaluate().isEmpty,
          'F21 no locked inks with Pro'),
    );
    check(store.events.length == EventStore.freeLimit + 1, 'F21 a sixth day saved with Pro');
    check(byTitle(wedding).colorValue == kEventColors[4], 'F21 Pro ink 5 saved');
    final wDays = expectDays(ymd(weddingDate), t0, true);
    await openDetailOf(wedding);
    detailShows('F9 yearly day with a first date ahead', wDays, ymd(weddingDate));
    await snap('detail-wedding');
    nav().pop();
    await settle(t);

    // F7 yearly whose date this year has passed -> next year.
    final anniv = tr(zh: '相识纪念日', en: 'First met');
    final annivAnchor = DateTime(plus(-10).year - 2, plus(-10).month, plus(-10).day);
    await addViaUi(title: anniv, date: annivAnchor, yearly: true);
    final aTarget = expectTarget(ymd(annivAnchor), t0, true);
    final aDays = expectDays(ymd(annivAnchor), t0, true);
    check(aDays > 300, 'F7 independent: rolled to next year ($aDays days)');
    await openDetailOf(anniv);
    detailShows('F7 yearly passed this year', aDays, aTarget);
    nav().pop();
    await settle(t);

    // ---------------- F23 long title + double-tap Save ----------------
    final long = List.filled(12, tr(zh: '很长的名字', en: 'Very long ')).join();
    final before = store.events.length;
    await tapText(addLabel);
    await t.enterText(find.byType(TextField).first, long);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(t, 300);
    await t.tap(find.text(saveLabel));
    await t.pump(const Duration(milliseconds: 30));
    if (find.text(saveLabel).evaluate().isNotEmpty) await t.tap(find.text(saveLabel), warnIfMissed: false);
    await settle(t, 1500);
    check(store.events.length == before + 1, 'F23 double-tap Save adds exactly one day');
    await reveal(find.widgetWithText(DayRow, long.trim()));
    await snap('home-long-title');
    await openDetailOf(long.trim());
    await snap('detail-long-title');
    nav().pop();
    await settle(t);

    // ---------------- F24 dark mode ----------------
    t.binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await settle(t, 1200);
    await t.scrollUntilVisible(find.byType(CalendarBlock), -300, scrollable: vScroll.first, maxScrolls: 20);
    await snap('home-dark');
    await openDetailOf(trip);
    await snap('detail-dark');
    nav().pop();
    await settle(t);
    t.binding.platformDispatcher.clearPlatformBrightnessTestValue();
    await settle(t, 1200);

    // ---------------- F26 edge dates against the independent calculation ----------------
    final cases = <(String, (int, int, int), (int, int, int), bool)>[
      ('leap anchor, common-year 28 Feb', (2024, 2, 29), (2027, 2, 28), true),
      ('leap anchor, day after 28 Feb', (2024, 2, 29), (2027, 3, 1), true),
      ('leap anchor, in a leap year', (2024, 2, 29), (2028, 2, 1), true),
      ('leap anchor on 29 Feb itself', (2024, 2, 29), (2028, 2, 29), true),
      ('year end', (2027, 1, 1), (2026, 12, 31), false),
      ('US DST start weekend', (2026, 3, 9), (2026, 3, 7), false),
      ('EU DST end weekend', (2026, 10, 26), (2026, 10, 24), false),
      ('31 Dec yearly from 1 Jan', (2000, 12, 31), (2027, 1, 1), true),
      ('century non-leap 2100', (2096, 2, 29), (2100, 2, 1), true),
      ('far past count-up', (1990, 5, 20), (2026, 12, 8), false),
    ];
    for (final c in cases) {
      final e = CountdownEvent(id: 'x', title: 'x', date: DateTime(c.$2.$1, c.$2.$2, c.$2.$3), yearlyRepeat: c.$4);
      final s = statusOf(e, DateTime(c.$3.$1, c.$3.$2, c.$3.$3));
      final want = expectDays(c.$2, c.$3, c.$4);
      check(s.days == want, 'F26 ${c.$1}: app ${s.days} == independent $want');
    }
    debugPrint('INFO simulator time zone: ${now.timeZoneName} (offset ${now.timeZoneOffset})');

    // ---------------- F28 a save that does not reach the disk is announced ----------------
    // Real failure: the atomic write's temp path is made a directory.
    final docs = await getApplicationDocumentsDirectory();
    final blocker = Directory('${docs.path}/daycount.json.tmp');
    await blocker.create();
    await openDetailOf(moved);
    await tapText(tr(zh: '置顶', en: 'Pin day', zht: '置頂', ja: '固定する', ko: '고정', de: 'Anheften', fr: 'Épingler', es: 'Fijar', pt: 'Fixar', it: 'Fissa'));
    check(await waitFor(() => snackShows(tr(zh: '没能保存刚才的改动', en: 'could not be saved', zht: '剛才的修改沒能儲存', ja: '直前の変更を保存できませんでした', ko: '방금 변경한 내용을 저장하지 못했습니다', de: 'konnte nicht gespeichert werden', fr: 'n’a pas pu être enregistrée', es: 'No se pudo guardar tu último cambio', pt: 'Não foi possível salvar sua última alteração', it: 'Impossibile salvare l’ultima modifica'))), 'F28 a failed save says so');
    await snap('save-failed');
    await blocker.delete();
    await tapText(tr(zh: '取消置顶', en: 'Unpin day', zht: '取消置頂', ja: '固定を解除', ko: '고정 해제', de: 'Lösen', fr: 'Désépingler', es: 'No fijar', pt: 'Desafixar', it: 'Sblocca'));
    nav().pop();
    await settle(t);

    // ---------------- F27 reload: everything on disk ----------------
    final r = await reload();
    check(r.events.length == store.events.length, 'F27 same number of days after reload (${r.events.length})');
    var same = true;
    for (final e in store.events) {
      final o = r.events.where((x) => x.id == e.id).firstOrNull;
      if (o == null ||
          o.title != e.title ||
          dateOnly(o.date) != dateOnly(e.date) ||
          o.pinned != e.pinned ||
          o.yearlyRepeat != e.yearlyRepeat ||
          o.emoji != e.emoji ||
          o.colorValue != e.colorValue ||
          o.note != e.note) {
        same = false;
        debugPrint('INFO mismatch after reload: ${e.title}');
      }
    }
    check(same, 'F27 every field of every day survives a reload');
    check(r.pro && r.sortMode == store.sortMode, 'F27 Pro and sort survive a reload');

    // ---------------- F19 restore purchases (visible answer) ----------------
    await openSettings();
    await settle(t);
    await tapText(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'));
    check(await waitFor(() => find.byType(SnackBar).evaluate().isNotEmpty, ms: 8000), 'F19 Restore purchases gives a visible answer');
    await snap('restore-answer');
    nav().pop();
    await settle(t);

    // ---------------- F25 share (last: the system share sheet stays up) ----------------
    await openDetailOf(trip);
    await tapText(tr(zh: '分享这一天', en: 'Share this day', zht: '分享這一天', ja: 'この日を共有', ko: '이 날 공유하기', de: 'Diesen Tag teilen', fr: 'Partager ce jour', es: 'Compartir este día', pt: 'Compartilhar este dia', it: 'Condividi questo giorno'));
    final card = find.byType(ShareCard);
    check(card.evaluate().isNotEmpty, 'F25 share preview opens');
    check(find.descendant(of: card, matching: find.text(tripNote)).evaluate().isEmpty, 'F25 note hidden by default');
    check(find.descendant(of: card, matching: find.text('$tripDays')).evaluate().isNotEmpty &&
            find.descendant(of: card, matching: find.text(trip)).evaluate().isNotEmpty,
        'F25 card shows $tripDays and the title');
    await snap('share-preview');
    await reveal(find.text(tr(zh: '包含备注', en: 'Include note', zht: '包含備註', ja: 'メモを入れる', ko: '메모 포함', de: 'Notiz einfügen', fr: 'Inclure la note', es: 'Incluir la nota', pt: 'Incluir a nota', it: 'Includi la nota')));
    await t.tap(switchFor(tr(zh: '包含备注', en: 'Include note', zht: '包含備註', ja: 'メモを入れる', ko: '메모 포함', de: 'Notiz einfügen', fr: 'Inclure la note', es: 'Incluir la nota', pt: 'Incluir a nota', it: 'Includi la nota')).first);
    await settle(t, 600);
    check(find.descendant(of: card, matching: find.text(tripNote)).evaluate().isNotEmpty, 'F25 note appears when switched on');
    await snap('share-preview-note');
    final tmp = await getTemporaryDirectory();
    final beforeFiles = tmp.listSync().whereType<File>().map((f) => f.path).toSet();
    // SYNTHETIC: the system share sheet is replaced by a mock of share_plus's
    // channel, so what the app hands over can be opened and checked.
    final shared = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'),
        (call) async {
      debugPrint('INFO share call ${call.method} ${call.arguments}');
      shared.add(call.arguments);
      return 'dev.fluttercommunity.plus/share/unavailable';
    });
    await t.tap(find.text(tr(zh: '分享图片', en: 'Share image', zht: '分享圖片', ja: '画像を共有', ko: '이미지 공유', de: 'Bild teilen', fr: 'Partager l’image', es: 'Compartir imagen', pt: 'Compartilhar imagem', it: 'Condividi immagine')).last);
    await settle(t, 4000);
    check(shared.length == 1 && '${shared.first}'.contains('daybird-') && '${shared.first}'.contains('.png'),
        'F25 the PNG is handed to the share sheet');
    final pngs = tmp
        .listSync()
        .whereType<File>()
        .where((f) => f.path.contains('daybird-') && f.path.endsWith('.png') && !beforeFiles.contains(f.path))
        .toList();
    check(pngs.length == 1, 'F25 one PNG written for the share sheet');
    if (pngs.isNotEmpty) {
      final bytes = await pngs.first.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      check(frame.image.width == 1080 && frame.image.height == 1350,
          'F25 share image is 1080 × 1350 (${frame.image.width} × ${frame.image.height}, ${bytes.length} bytes)');
      // Show the produced file itself so the screenshot is of the output.
      nav().push(MaterialPageRoute(
          builder: (_) => Scaffold(backgroundColor: Colors.black, body: Center(child: Image.memory(bytes)))));
      await settle(t, 1500);
      await snap('share-output-png');
    }

    FlutterError.onError = origOnError;
    debugPrint('E2E SUMMARY: ${failures.isEmpty ? 'ALL PASS' : '${failures.length} FAIL'} ($lang)');
    for (final f in failures) {
      debugPrint('  FAILED: $f');
    }
    expect(failures, isEmpty);
  });
}
