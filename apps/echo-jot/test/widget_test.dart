import 'dart:async';
import 'dart:io';

import 'package:echo_jot/main.dart';
import 'package:echo_jot/tool/dictation_engine.dart';
import 'package:echo_jot/tool/note.dart';
import 'package:echo_jot/tool/ui/home_screen.dart';
import 'package:echo_jot/tool/ui/prefs_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// NB: never `await` real file I/O inside `testWidgets` — the fake-async clock
/// does not complete dart:io futures and the test hangs until the timeout. These
/// tests build the store with a path only; nothing here writes to disk.
NoteStore storeWith(List<Note> notes) =>
    NoteStore.forTest(File('${Directory.systemTemp.path}/echojot_widget.json'), notes);

Widget host(NoteStore store) => MaterialApp(home: EchoJotHome(store: store));

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1320, 2868);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('app boots without crashing', (tester) async {
    await tester.pumpWidget(const EchoJotApp());
    await tester.pump();
    expect(find.byType(EchoJotApp), findsOneWidget);
  });

  testWidgets('empty timeline invites the first note; Start is one tap away', (tester) async {
    phone(tester);
    await tester.pumpWidget(host(storeWith([])));
    await tester.pump();
    expect(find.text('Speak your first note'), findsOneWidget);
    expect(find.text('Start dictation'), findsOneWidget);
    // Search stays closed until the search icon is tapped.
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('dock shows the active engine and follows the preference', (tester) async {
    phone(tester);
    DictationEnginePref.current.value = DictationEngine.system;
    await tester.pumpWidget(host(storeWith([])));
    await tester.pump();
    expect(find.text(engineShort(DictationEngine.system)), findsOneWidget);

    DictationEnginePref.current.value = DictationEngine.whisper;
    await tester.pump();
    expect(find.text(engineShort(DictationEngine.whisper)), findsOneWidget);
    expect(find.text('Words stay here. The recording is deleted after transcription.'), findsOneWidget);
    DictationEnginePref.current.value = DictationEngine.system;
  });

  testWidgets('the engine link opens the dictation preferences with both engines', (tester) async {
    phone(tester);
    await tester.pumpWidget(host(storeWith([])));
    await tester.pump();
    await tester.tap(find.text(engineShort(DictationEngine.system)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(PrefsScreen), findsOneWidget);
    expect(find.text('System on-device'), findsOneWidget);
    expect(find.text('Whisper offline'), findsOneWidget);
  });

  testWidgets('notes render with title, excerpt and meta', (tester) async {
    phone(tester);
    final store = storeWith([
      Note(id: '1', createdAt: DateTime.now(), durationMs: 64000, text: 'Buy milk. Call the dentist.'),
    ]);
    await tester.pumpWidget(host(store));
    await tester.pump();
    expect(find.byType(NoteRow), findsOneWidget);
    expect(find.text('Buy milk'), findsOneWidget);
    expect(find.text('Call the dentist.'), findsOneWidget);
    expect(find.textContaining('1:04 · 5 words'), findsOneWidget);
    expect(find.text('Speak your first note'), findsNothing);
  });

  testWidgets('timeline follows the store: add grows it, swipe removes, undo restores, search filters',
      (tester) async {
    phone(tester);
    final store = storeWith([
      Note(id: 'a', createdAt: DateTime(2026, 1, 2), text: 'Alpha first. Body a.'),
      Note(id: 'b', createdAt: DateTime(2026, 1, 1), text: 'Bravo second. Body b.'),
    ]);
    await tester.pumpWidget(host(store));
    await tester.pump();
    expect(find.byType(NoteRow), findsNWidgets(2));

    unawaited(store.add(Note(id: 'c', createdAt: DateTime(2026, 1, 3), text: 'Charlie third. Body c.')));
    await tester.pump();
    expect(find.byType(NoteRow), findsNWidgets(3));
    expect(find.text('Charlie third'), findsOneWidget);

    final newest = store.notes.first;
    await tester.drag(find.byType(Dismissible).first, const Offset(-900, 0));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(NoteRow), findsNWidgets(2));
    expect(store.notes.length, 2);

    unawaited(store.insertAt(0, newest));
    await tester.pump();
    expect(find.byType(NoteRow), findsNWidgets(3));

    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'bravo');
    await tester.pump();
    expect(find.byType(NoteRow), findsOneWidget);
    expect(find.text('Bravo second'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('No matching notes'), findsOneWidget);
  });
}
