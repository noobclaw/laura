import '../core/l10n.dart';

/// What kind of picture this is; picks the network and the clean-up.
enum LiftMode {
  /// Real-ESRGAN general + optional face restoration and colorization.
  photo('photo'),
  /// Real-ESRGAN anime/illustration weights: crisp lines, flat colour.
  art('art'),
  /// General weights, strong denoise, then paper flattened to white.
  document('document');

  const LiftMode(this.wire);
  final String wire;

  static LiftMode fromWire(String? s) =>
      LiftMode.values.firstWhere((m) => m.wire == s, orElse: () => LiftMode.photo);

  String get label => switch (this) {
        LiftMode.photo => tr(zh: '照片', en: 'Photo', zht: '照片', ja: '写真', es: 'Foto', pt: 'Foto', de: 'Foto', fr: 'Photo', ko: '사진', it: 'Foto'),
        LiftMode.art => tr(zh: '插画', en: 'Art', zht: '插畫', ja: 'イラスト', es: 'Ilustración', pt: 'Ilustração', de: 'Grafik', fr: 'Dessin', ko: '일러스트', it: 'Disegno'),
        LiftMode.document => tr(zh: '文件', en: 'Document', zht: '文件', ja: '書類', es: 'Documento', pt: 'Documento', de: 'Dokument', fr: 'Document', ko: '문서', it: 'Documento'),
      };

  String get hint => switch (this) {
        LiftMode.photo => tr(zh: '人像、风景、老照片', en: 'People, places, old prints', zht: '人像、風景、老照片', ja: '人物・風景・昔の写真', es: 'Personas, lugares, fotos antiguas', pt: 'Pessoas, lugares, fotos antigas', de: 'Menschen, Orte, alte Abzüge', fr: 'Portraits, paysages, vieux tirages', ko: '인물, 풍경, 옛날 사진', it: 'Persone, luoghi, vecchie stampe'),
        LiftMode.art => tr(zh: '动漫、插画、图标、截图', en: 'Anime, drawings, logos, screenshots', zht: '動漫、插畫、圖示、截圖', ja: 'アニメ・イラスト・ロゴ・スクショ', es: 'Anime, dibujos, logos, capturas', pt: 'Anime, desenhos, logos, capturas', de: 'Anime, Zeichnungen, Logos, Screenshots', fr: 'Anime, dessins, logos, captures', ko: '애니메이션, 그림, 로고, 스크린샷', it: 'Anime, disegni, loghi, screenshot'),
        LiftMode.document => tr(zh: '文件、收据、手写、旧信件', en: 'Pages, receipts, handwriting, letters', zht: '文件、收據、手寫、舊信件', ja: '書類・レシート・手書き・手紙', es: 'Páginas, recibos, manuscritos, cartas', pt: 'Páginas, recibos, manuscritos, cartas', de: 'Seiten, Belege, Handschrift, Briefe', fr: 'Pages, reçus, manuscrits, lettres', ko: '문서, 영수증, 손글씨, 편지', it: 'Pagine, ricevute, scritte a mano, lettere'),
      };
}

enum OutputFormat {
  jpeg('jpeg', 'jpg', 'JPEG'),
  png('png', 'png', 'PNG'),
  heic('heic', 'heic', 'HEIC');

  const OutputFormat(this.wire, this.ext, this.label);
  final String wire;
  final String ext;
  final String label;

  static OutputFormat fromExt(String path) {
    final e = path.split('.').last.toLowerCase();
    return OutputFormat.values.firstWhere((f) => f.ext == e, orElse: () => OutputFormat.jpeg);
  }
}

/// Everything beyond scale and denoise that a run can do. iOS only; the
/// Android bridge and the Dart fallback ignore what they cannot do and the
/// UI never offers it there.
class LiftOptions {
  const LiftOptions({
    this.mode = LiftMode.photo,
    this.faces = false,
    this.faceStrength = kNaturalFaceStrength,
    this.faceBoxes,
    this.colorize = false,
    this.format = OutputFormat.jpeg,
    this.keepMetadata = true,
  });

  final LiftMode mode;
  final bool faces;
  /// 0..1 blend of the restored face over the upscaled one.
  final double faceStrength;
  /// Normalised [x, y, w, h] of the faces left on; null = all found.
  final List<List<double>>? faceBoxes;
  final bool colorize;
  final OutputFormat format;
  final bool keepMetadata;

  Map<String, Object?> toWire() => {
        'mode': mode.wire,
        'faces': faces && mode == LiftMode.photo,
        'faceStrength': faceStrength,
        if (faceBoxes != null) 'faceBoxes': faceBoxes,
        'colorize': colorize && mode == LiftMode.photo,
        'format': format.wire,
        'keepMetadata': keepMetadata,
      };
}

/// "Natural": the default. Removes blur and noise from faces but keeps most
/// of the person's own detail — the point where GFPGAN stops inventing.
const double kNaturalFaceStrength = 0.5;
