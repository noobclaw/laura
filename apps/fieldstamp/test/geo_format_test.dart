import 'package:flutter_test/flutter_test.dart';
import 'package:fieldstamp/tool/geo_format.dart';
import 'package:fieldstamp/tool/models.dart';

void main() {
  group('formatLatLon', () {
    test('decimal degrees with 6 dp', () {
      expect(
        formatLatLon(37.7749, -122.4194, CoordFormat.decimal),
        '37.774900, -122.419400',
      );
    });

    test('null coordinates report no fix', () {
      expect(formatLatLon(null, null, CoordFormat.decimal), 'No GPS fix');
      expect(formatLatLon(1.0, null, CoordFormat.dms), 'No GPS fix');
    });

    test('DMS uses N/S and E/W hemispheres', () {
      final s = formatLatLon(-33.8688, 151.2093, CoordFormat.dms);
      expect(s.contains('S'), isTrue);
      expect(s.contains('E'), isTrue);
      expect(s.startsWith('33°'), isTrue);
    });
  });

  group('formatAltitude', () {
    test('meters', () {
      expect(formatAltitude(123.4, AltUnit.meters), '123 m');
    });
    test('feet conversion', () {
      expect(formatAltitude(100, AltUnit.feet), '328 ft');
    });
    test('null altitude', () {
      expect(formatAltitude(null, AltUnit.meters), '—');
    });
  });

  group('formatHeading', () {
    test('cardinal directions map correctly', () {
      expect(formatHeading(0), '0° N');
      expect(formatHeading(90), '90° E');
      expect(formatHeading(180), '180° S');
      expect(formatHeading(270), '270° W');
    });
    test('wraps negatives and >360', () {
      expect(formatHeading(-90), '270° W');
      expect(formatHeading(360), '0° N');
    });
    test('intercardinal rounding', () {
      expect(formatHeading(45), '45° NE');
      expect(formatHeading(135), '135° SE');
    });
    test('null heading', () {
      expect(formatHeading(null), '—');
    });
  });

  group('formatTimestamp', () {
    test('zero-pads fields', () {
      final t = DateTime(2026, 7, 5, 9, 3, 7);
      final out = formatTimestamp(t);
      // Local time followed by the zone offset (evidence across time zones).
      expect(out, startsWith('2026-07-05 09:03:07 '));
      expect(out, matches(RegExp(r' [+-]\d\d:\d\d$')));
    });
  });

  group('csvField', () {
    test('leaves plain values untouched', () {
      expect(csvField('site A'), 'site A');
    });
    test('quotes and escapes values with commas or quotes', () {
      expect(csvField('a,b'), '"a,b"');
      expect(csvField('he said "hi"'), '"he said ""hi"""');
    });
  });

  test('csvField defuses values a spreadsheet would run as a formula', () {
    expect(csvField('=1+1'), "'=1+1");
    expect(csvField('-crack at joint'), "'-crack at joint");
  });

  group('StampPhoto json', () {
    test('round-trips all fields', () {
      final p = StampPhoto(
        id: 'img-1',
        fileName: 'img-1.jpg',
        projectId: 'proj-1',
        capturedAt: DateTime(2026, 7, 5, 12, 0, 0),
        latitude: 1.23,
        longitude: 4.56,
        altitude: 30.0,
        accuracy: 5.0,
        heading: 90.0,
        note: 'crack in wall',
      );
      final back = StampPhoto.fromJson(p.toJson());
      expect(back.id, p.id);
      expect(back.fileName, p.fileName);
      expect(back.projectId, p.projectId);
      expect(back.capturedAt, p.capturedAt);
      expect(back.latitude, p.latitude);
      expect(back.longitude, p.longitude);
      expect(back.altitude, p.altitude);
      expect(back.accuracy, p.accuracy);
      expect(back.heading, p.heading);
      expect(back.note, p.note);
      expect(back.hasFix, isTrue);
    });

    test('keeps the time zone the photo was taken in', () {
      final p = StampPhoto(
        id: 'img-3',
        fileName: 'img-3.jpg',
        projectId: 'default',
        capturedAt: DateTime.utc(2026, 3, 1, 15, 32, 18),
        utcOffsetMinutes: -300,
      );
      expect(p.stampTime, '2026-03-01 10:32:18 -05:00');
      // Survives a save and a later export in another zone.
      expect(StampPhoto.fromJson(p.toJson()).stampTime, '2026-03-01 10:32:18 -05:00');
    });

    test('missing coordinates leave hasFix false', () {
      final p = StampPhoto(
        id: 'img-2',
        fileName: 'img-2.jpg',
        projectId: 'default',
        capturedAt: DateTime(2026, 1, 1),
      );
      expect(p.hasFix, isFalse);
      final back = StampPhoto.fromJson(p.toJson());
      expect(back.hasFix, isFalse);
    });
  });
}
