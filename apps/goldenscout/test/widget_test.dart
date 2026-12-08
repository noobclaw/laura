import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldenscout/main.dart';
import 'package:goldenscout/tool/astro.dart';
import 'package:goldenscout/tool/ui/dial.dart';

void main() {
  testWidgets('app boots', (tester) async {
    await tester.pumpWidget(const ShellApp());
    await tester.pump();
    expect(find.byType(ShellApp), findsOneWidget);
    // Tear the tree down so the Today refresh timer is cancelled.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the light dial renders a real day', (tester) async {
    final day = computeDayLight(DateTime(2026, 12, 8), 37.8064, -122.4747, zoneOverride: const Duration(hours: -8));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: LightDial(day: day, atMinute: 13 * 60 + 30, sunAz: 203, sunAlt: 26))),
    ));
    expect(find.text('13:30'), findsOneWidget);
    expect(find.text('Sun 203° · 26° high'), findsOneWidget);
  });

  test('band colours follow the altitude thresholds', () {
    expect(bandColor(20), kDay);
    expect(bandColor(2), kGolden);
    expect(bandColor(-5), kBlue);
    expect(bandColor(-12), kNight);
  });
}
