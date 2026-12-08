import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:daycount/main.dart';
import 'package:daycount/tool/ui/home_screen.dart';

void main() {
  testWidgets('app boots into the paper-calendar home', (tester) async {
    await tester.pumpWidget(const DaycountApp());
    await tester.pump(); // one frame; the store loads asynchronously
    expect(find.byType(HomeScreen), findsOneWidget);
    // Under `flutter test` the app boots in the 'en' locale.
    expect(find.text('Daybird'), findsOneWidget);
  });

  testWidgets('empty store shows the empty page and Add a day', (tester) async {
    // `flutter test` load() awaits real file I/O that FakeAsync never
    // delivers; mark the (still empty) store loaded so the empty page builds.
    tool.store.loaded = true;
    await tester.pumpWidget(const DaycountApp());
    await tester.pump();
    expect(find.text('No days yet'), findsOneWidget);
    expect(find.text('Add a day'), findsOneWidget);
  });

  testWidgets('a pinned day fills the calendar block and rows show counts', (tester) async {
    // A phone-sized screen (440 × 956 pt), so the list below the block builds.
    tester.view.physicalSize = const Size(1320, 2868);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tool.store.loaded = true;
    final today = DateTime.now();
    tool.store.add(title: 'Iceland trip', date: today.add(const Duration(days: 23)), pinned: true);
    tool.store.add(title: 'Design exam', date: today.add(const Duration(days: 10)));
    await tester.pumpWidget(const DaycountApp());
    await tester.pump();
    expect(find.textContaining('Iceland trip', findRichText: true), findsOneWidget);
    expect(find.text('23'), findsOneWidget);
    expect(find.text('Design exam'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('More days to keep'), findsOneWidget);
  });
}
