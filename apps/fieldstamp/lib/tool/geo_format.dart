import '../core/l10n.dart';
import 'models.dart';

/// Pure formatting helpers for coordinates, altitude, bearing and time.
/// Kept free of Flutter/plugin imports so they can be unit tested directly.
/// Numbers follow the app language's decimal mark ([dec]); the CSV and EXIF
/// writers do not use these and stay machine-readable.

String formatLatLon(double? lat, double? lon, CoordFormat fmt,
    {String noFix = 'No GPS fix'}) {
  if (lat == null || lon == null) return noFix;
  switch (fmt) {
    case CoordFormat.decimal:
      return '${dec(lat, 6)}${usesDecimalComma ? '; ' : ', '}${dec(lon, 6)}';
    case CoordFormat.dms:
      return '${_dms(lat, true)}  ${_dms(lon, false)}';
  }
}

String _dms(double value, bool isLat) {
  final hemi = isLat
      ? (value >= 0 ? 'N' : 'S')
      : (value >= 0 ? 'E' : 'W');
  // Round to 0.1" first, then carry, so 59.96" becomes 1'00.0" and never
  // the impossible 60.0".
  final tenths = (value.abs() * 3600 * 10).round();
  final deg = tenths ~/ 36000;
  final min = (tenths % 36000) ~/ 600;
  final sec = (tenths % 600) / 10;
  return "$deg°${min.toString().padLeft(2, '0')}'${dec(sec, 1).padLeft(4, '0')}\"$hemi";
}

String formatAltitude(double? altMeters, AltUnit unit) {
  if (altMeters == null) return '—';
  if (unit == AltUnit.feet) {
    return '${(altMeters * 3.28084).toStringAsFixed(0)} ft';
  }
  return '${altMeters.toStringAsFixed(0)} m';
}

const List<String> _compass8 = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];

String formatHeading(double? deg) {
  if (deg == null) return '—';
  // Round first: 359.6° is "0° N", never "360° N".
  final d = (((deg % 360) + 360) % 360).round() % 360;
  final idx = ((d + 22.5) ~/ 45) % 8;
  return '$d° ${_compass8[idx]}';
}

String formatTimestamp(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  // Evidence across time zones is unreadable without the offset.
  final off = t.timeZoneOffset;
  final sign = off.isNegative ? '-' : '+';
  final oh = two(off.inHours.abs());
  final om = two(off.inMinutes.abs() % 60);
  return '${t.year}-${two(t.month)}-${two(t.day)} '
      '${two(t.hour)}:${two(t.minute)}:${two(t.second)} $sign$oh:$om';
}

/// [t] shown as the wall-clock time at UTC offset [offsetMinutes].
String formatTimestampAt(DateTime t, int offsetMinutes) {
  String two(int n) => n.toString().padLeft(2, '0');
  final w = t.toUtc().add(Duration(minutes: offsetMinutes));
  final sign = offsetMinutes < 0 ? '-' : '+';
  final oh = two(offsetMinutes.abs() ~/ 60);
  final om = two(offsetMinutes.abs() % 60);
  return '${w.year}-${two(w.month)}-${two(w.day)} '
      '${two(w.hour)}:${two(w.minute)}:${two(w.second)} $sign$oh:$om';
}

String formatDateHeader(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)}';
}

/// Quote a value for CSV output when it contains delimiters.
String csvField(String s) {
  // A note starting with = + - @ would run as a formula in Excel/Sheets.
  if (s.isNotEmpty && '=+-@\t\r'.contains(s[0])) s = "'$s";
  if (s.contains(',') || s.contains('"') || s.contains('\n') || s.contains('\r')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

/// One coordinate for the stamp band's "Latitude …" / "Longitude …" lines.
String formatCoord(double? v, {required bool isLat, required CoordFormat fmt}) {
  if (v == null) return '—';
  return fmt == CoordFormat.dms ? _dms(v, isLat) : dec(v, 6);
}

/// Altitude with one decimal in metres ("12.8 m"), whole feet ("42 ft").
String formatAltitudeFine(double? altMeters, AltUnit unit) {
  if (altMeters == null) return '—';
  if (unit == AltUnit.feet) return '${(altMeters * 3.28084).toStringAsFixed(0)} ft';
  return '${dec(altMeters, 1)} m';
}

/// "±4 m", or null without an accuracy.
String? formatAccuracy(double? acc) => acc == null ? null : '±${acc.toStringAsFixed(0)} m';
