import 'geo_format.dart';
// Plain data models for FieldStamp. No plugins here so this layer is unit
// testable and safe to import anywhere.

/// A snapshot of the device sensors at the moment a photo is taken (or shown
/// live under the viewfinder). Any field may be null before a fix is acquired.
class StampReading {
  const StampReading({
    this.latitude,
    this.longitude,
    this.altitude,
    this.accuracy,
    this.heading,
    required this.time,
  });

  final double? latitude;
  final double? longitude;
  final double? altitude;
  final double? accuracy;
  final double? heading;
  final DateTime time;

  bool get hasFix => latitude != null && longitude != null;
}

/// One captured, geo-stamped photo. The pixels live in a JPEG file inside the
/// app sandbox; [fileName] points to it. The coordinates are also kept in the
/// record so reports/CSV can be rebuilt without re-reading EXIF.
class StampPhoto {
  StampPhoto({
    required this.id,
    required this.fileName,
    required this.projectId,
    required this.capturedAt,
    this.latitude,
    this.longitude,
    this.altitude,
    this.accuracy,
    this.heading,
    this.note = '',
    int? utcOffsetMinutes,
  }) : utcOffsetMinutes = utcOffsetMinutes ?? capturedAt.timeZoneOffset.inMinutes;

  final String id;
  final String fileName;
  String projectId;
  final DateTime capturedAt;

  /// The device's UTC offset at capture. The ledger must show the wall-clock
  /// time burned into the photo, not that instant re-read in whatever zone
  /// the phone is in when the report is exported.
  final int utcOffsetMinutes;

  /// Wall-clock capture time in the zone the photo was taken in (as a
  /// plain DateTime whose fields read like that clock did).
  DateTime get stampWallClock => capturedAt.toUtc().add(Duration(minutes: utcOffsetMinutes));

  /// Capture time as it was stamped, with its original offset.
  String get stampTime => formatTimestampAt(capturedAt, utcOffsetMinutes);
  final double? latitude;
  final double? longitude;
  final double? altitude;
  final double? accuracy;
  final double? heading;
  String note;

  bool get hasFix => latitude != null && longitude != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'projectId': projectId,
        'capturedAt': capturedAt.toUtc().toIso8601String(),
        'tzMin': utcOffsetMinutes,
        'lat': latitude,
        'lon': longitude,
        'alt': altitude,
        'acc': accuracy,
        'hdg': heading,
        'note': note,
      };

  static StampPhoto fromJson(Map<String, dynamic> j) => StampPhoto(
        id: j['id'] as String,
        fileName: j['fileName'] as String,
        projectId: j['projectId'] as String? ?? 'default',
        capturedAt: DateTime.tryParse(j['capturedAt'] as String? ?? '')?.toLocal() ??
            DateTime.fromMillisecondsSinceEpoch(0),
        latitude: (j['lat'] as num?)?.toDouble(),
        longitude: (j['lon'] as num?)?.toDouble(),
        altitude: (j['alt'] as num?)?.toDouble(),
        accuracy: (j['acc'] as num?)?.toDouble(),
        heading: (j['hdg'] as num?)?.toDouble(),
        note: j['note'] as String? ?? '',
        // Older records stored local time without an offset; they keep
        // reading in the current zone, as they always did.
        utcOffsetMinutes: (j['tzMin'] as num?)?.toInt(),
      );
}

/// A named project / work order that photos are filed under.
class Project {
  Project({required this.id, required this.name, this.nameFollowsLanguage});

  final String id;
  String name;
  // Null is reserved for projects written before the built-in name was tracked.
  bool? nameFollowsLanguage;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (nameFollowsLanguage != null) 'nameFollowsLanguage': nameFollowsLanguage,
      };

  static Project fromJson(Map<String, dynamic> j) => Project(
        id: j['id'] as String,
        name: j['name'] as String,
        nameFollowsLanguage: j['nameFollowsLanguage'] as bool?,
      );
}

enum CoordFormat { decimal, dms }

enum AltUnit { meters, feet }
