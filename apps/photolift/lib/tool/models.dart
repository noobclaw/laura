import '../core/l10n.dart';
import 'options.dart';

/// Denoise strength. Each level is a separate set of Real-ESRGAN weights
/// (see pubspec assets): dn0 = plain general-x4v3, dn1 = the "wdn"
/// (with-denoise) weights, dn05 = a 50/50 weight-space blend.
enum DenoiseLevel {
  off('general-x4v3-dn0'),
  light('general-x4v3-dn05'),
  strong('general-x4v3-dn1');

  const DenoiseLevel(this.modelKey);

  /// Asset base name under assets/models/.
  final String modelKey;

  String get label => switch (this) {
        DenoiseLevel.off => tr(zh: '关', en: 'Off', zht: '關', ja: 'オフ', es: 'No', pt: 'Desligado', de: 'Aus', fr: 'Désactivé', ko: '끔', it: 'No'),
        DenoiseLevel.light => tr(zh: '轻度', en: 'Light', zht: '輕度', ja: '弱', es: 'Suave', pt: 'Leve', de: 'Leicht', fr: 'Léger', ko: '약하게', it: 'Leggera'),
        DenoiseLevel.strong => tr(zh: '强', en: 'Strong', zht: '強', ja: '強', es: 'Fuerte', pt: 'Forte', de: 'Stark', fr: 'Fort', ko: '강하게', it: 'Forte'),
      };

  static DenoiseLevel fromIndex(int? i) =>
      DenoiseLevel.values[(i ?? 1).clamp(0, DenoiseLevel.values.length - 1)];
}

/// Which code path produced a result.
enum EngineKind {
  /// iOS: the Real-ESRGAN network on Core ML (Neural Engine / GPU).
  coreml('coreml'),
  ncnnGpu('ncnn-gpu'),
  ncnnCpu('ncnn-cpu'),
  dartFallback('dart-fallback');

  const EngineKind(this.wire);
  final String wire;

  static EngineKind fromWire(String? s) => EngineKind.values.firstWhere(
        (e) => e.wire == s,
        orElse: () => EngineKind.dartFallback,
      );

  bool get isAi => this != EngineKind.dartFallback;

  String get label => switch (this) {
        EngineKind.coreml => tr(zh: 'AI · 神经网络引擎', en: 'AI · Neural Engine', zht: 'AI · 神經網路引擎', ja: 'AI · Neural Engine', es: 'IA · Neural Engine', pt: 'IA · Neural Engine', de: 'KI · Neural Engine', fr: 'IA · Neural Engine', ko: 'AI · 뉴럴 엔진', it: 'IA · Neural Engine'),
        EngineKind.ncnnGpu => tr(zh: 'AI · GPU', en: 'AI · GPU', zht: 'AI · GPU', ja: 'AI · GPU', es: 'IA · GPU', pt: 'IA · GPU', de: 'KI · GPU', fr: 'IA · GPU', ko: 'AI · GPU', it: 'IA · GPU'),
        EngineKind.ncnnCpu => tr(zh: 'AI · CPU', en: 'AI · CPU', zht: 'AI · CPU', ja: 'AI · CPU', es: 'IA · CPU', pt: 'IA · CPU', de: 'KI · CPU', fr: 'IA · CPU', ko: 'AI · CPU', it: 'IA · CPU'),
        EngineKind.dartFallback => tr(zh: '基础放大', en: 'Basic resample', zht: '基礎放大', ja: '標準の拡大', es: 'Ampliación básica', pt: 'Ampliação básica', de: 'Einfaches Skalieren', fr: 'Agrandissement simple', ko: '기본 확대', it: 'Ingrandimento semplice'),
      };
}

/// One processed photo in the local history. Both files live in the app's
/// private `lifted/` folder: the source copy (so the before/after view keeps
/// working after the picker cache is cleared) and the JPEG result.
class LiftRecord {
  LiftRecord({
    required this.id,
    required this.sourceName,
    required this.outputName,
    required this.scale,
    required this.denoise,
    required this.createdAt,
    required this.inWidth,
    required this.inHeight,
    required this.outWidth,
    required this.outHeight,
    required this.engine,
    required this.elapsedMs,
    required this.tagged,
    this.mode = LiftMode.photo,
    this.faces = 0,
    this.colorized = false,
  });

  final String id;
  final String sourceName;
  final String outputName;
  final int scale;
  final DenoiseLevel denoise;
  final DateTime createdAt;
  final int inWidth;
  final int inHeight;
  final int outWidth;
  final int outHeight;
  final EngineKind engine;
  final int elapsedMs;
  /// Free-tier corner tag was burned into the output.
  final bool tagged;
  final LiftMode mode;
  /// Faces restored by the face pack (0 = off or none found).
  final int faces;
  final bool colorized;

  OutputFormat get format => OutputFormat.fromExt(outputName);

  Map<String, dynamic> toJson() => {
        'id': id,
        'sourceName': sourceName,
        'outputName': outputName,
        'scale': scale,
        'denoise': denoise.index,
        'createdAt': createdAt.toIso8601String(),
        'inWidth': inWidth,
        'inHeight': inHeight,
        'outWidth': outWidth,
        'outHeight': outHeight,
        'engine': engine.wire,
        'elapsedMs': elapsedMs,
        'tagged': tagged,
        'mode': mode.wire,
        'faces': faces,
        'colorized': colorized,
      };

  static LiftRecord? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final src = j['sourceName'];
    final out = j['outputName'];
    if (id is! String || src is! String || out is! String) return null;
    return LiftRecord(
      id: id,
      sourceName: src,
      outputName: out,
      scale: (j['scale'] as num?)?.toInt() ?? 2,
      denoise: DenoiseLevel.fromIndex((j['denoise'] as num?)?.toInt()),
      createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      inWidth: (j['inWidth'] as num?)?.toInt() ?? 0,
      inHeight: (j['inHeight'] as num?)?.toInt() ?? 0,
      outWidth: (j['outWidth'] as num?)?.toInt() ?? 0,
      outHeight: (j['outHeight'] as num?)?.toInt() ?? 0,
      engine: EngineKind.fromWire(j['engine'] as String?),
      elapsedMs: (j['elapsedMs'] as num?)?.toInt() ?? 0,
      tagged: j['tagged'] as bool? ?? false,
      mode: LiftMode.fromWire(j['mode'] as String?),
      faces: (j['faces'] as num?)?.toInt() ?? 0,
      colorized: j['colorized'] as bool? ?? false,
    );
  }
}
