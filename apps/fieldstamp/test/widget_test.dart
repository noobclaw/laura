import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fieldstamp/main.dart';
import 'package:fieldstamp/tool/models.dart';
import 'package:fieldstamp/tool/ui/stamp_band.dart';

void main() {
  testWidgets('app boots into the camera with the current project', (tester) async {
    tester.view.physicalSize = const Size(1320, 2868);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FieldStampApp());
    await tester.pump(); // one frame; the store loads asynchronously
    expect(find.byType(FieldStampApp), findsOneWidget);
    expect(find.text('Current project'), findsOneWidget);
  });

  test('stamp data keeps fixed English labels and hides the tag on Pro', () {
    final r = StampReading(latitude: 37.8064, longitude: -122.4747, altitude: 12.8, accuracy: 4, heading: 214, time: DateTime(2026, 12, 8, 10, 32, 18));
    final free = StampData.from(r, project: 'River bridge', fmt: CoordFormat.decimal, unit: AltUnit.meters, pro: false);
    expect(free.accuracy, '±4 m');
    expect(free.latitude, '37.806400');
    expect(free.altitude, '12.8 m');
    expect(free.bearing, '214° SW');
    expect(free.tag, 'SiteStamp');
    final pro = StampData.from(r, project: 'River bridge', fmt: CoordFormat.dms, unit: AltUnit.feet, pro: true);
    expect(pro.tag, isNull);
    expect(pro.latitude, contains('N'));
    final none = StampData.from(StampReading(time: DateTime(2026)), project: 'x', fmt: CoordFormat.decimal, unit: AltUnit.meters, pro: false);
    expect(none.accuracy, 'No GPS fix');
  });
}
