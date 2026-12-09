import '../core/l10n.dart';

/// A saved shooting location. Coordinates are stored in decimal degrees.
class SavedLocation {
  final String id;
  String name;
  double lat;
  double lon;

  SavedLocation({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'lat': lat,
        'lon': lon,
      };

  factory SavedLocation.fromJson(Map<String, dynamic> j) => SavedLocation(
        id: j['id'] as String,
        name: (j['name'] as String?)?.trim().isNotEmpty == true
            ? j['name'] as String
            : tr(zh: '未命名机位', en: 'Saved spot', zht: '未命名機位', ja: '保存したスポット', ko: '저장된 촬영지', de: 'Gespeicherter Spot', fr: 'Spot enregistré', es: 'Lugar guardado', pt: 'Local salvo', it: 'Punto salvato'),
        lat: (j['lat'] as num).toDouble(),
        lon: (j['lon'] as num).toDouble(),
      );

  /// A short "12.3456°N, 65.4321°W" style label.
  String get coordLabel {
    final ns = lat >= 0 ? 'N' : 'S';
    final ew = lon >= 0 ? 'E' : 'W';
    return '${dec(lat.abs(), 4)}°$ns${usesDecimalComma ? '; ' : ', '}${dec(lon.abs(), 4)}°$ew';
  }
}

/// "38.71160, -9.13000" — or "38,71160; -9,13000" where the decimal mark is a
/// comma, so the pair stays unambiguous.
String coordPair(double lat, double lon) =>
    '${dec(lat, 5)}${usesDecimalComma ? '; ' : ', '}${dec(lon, 5)}';

/// True when a latitude/longitude pair is within valid geographic bounds.
bool validCoord(double lat, double lon) =>
    lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180;
