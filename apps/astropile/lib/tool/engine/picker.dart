import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../../core/l10n.dart';
import '../models.dart';
import 'output.dart';

/// What an import attempt produced: the usable frames plus one localised
/// line per file that had to be skipped. Never silent.
class ImportResult {
  const ImportResult({
    required this.frames,
    required this.skipped,
    this.scratchDir,
    this.error,
    this.permissionDenied = false,
  });
  final List<SourceFrame> frames;
  final List<String> skipped;

  /// Set when HEIC renditions were written; the caller owns it and must
  /// delete it once the frames are no longer needed.
  final String? scratchDir;

  /// Whole-import failure (picker unavailable, permission), or null.
  final String? error;
  final bool permissionDenied;
}

/// Header facts + EXIF exposure, read off the UI thread.
class _Probe {
  const _Probe(this.format, this.width, this.height, this.bytes, this.iso,
      this.exposure, this.focal);
  final SourceFormat format;
  final int width;
  final int height;
  final int bytes;
  final int? iso;
  final double? exposure;
  final double? focal;
}

/// Imports through the system pickers, which need no storage permission on
/// either platform (PHPicker / Android Photo Picker). HEIC is turned into a
/// JPEG rendition by the platform codec so the pure-Dart decoder downstream
/// always sees something it understands.
class FrameImporter {
  FrameImporter();

  final ImagePicker _picker = ImagePicker();
  int _seq = 0;

  /// [limit] caps the selection in the system picker itself: HEIC photos are
  /// converted on import, so letting someone tick 100 when only 6 can be
  /// stacked costs minutes and gigabytes for nothing.
  Future<ImportResult> pickFromLibrary({int? limit}) async {
    List<XFile> files;
    try {
      files = await _picker.pickMultiImage(
          requestFullMetadata: true, limit: limit != null && limit >= 2 ? limit : null);
    } on PlatformException catch (e) {
      return ImportResult(
          frames: const [],
          skipped: const [],
          error: _pickerError(e),
          permissionDenied: e.code == 'photo_access_denied');
    } catch (e) {
      return ImportResult(
          frames: const [],
          skipped: const [],
          error: '${tr(zh: '无法打开相册', en: 'Could not open the photo library', zht: '無法開啟照片圖庫', ja: '写真ライブラリを開けません', ko: '사진 보관함을 열 수 없습니다', de: 'Mediathek ließ sich nicht öffnen', fr: 'Impossible d’ouvrir la photothèque', es: 'No se pudo abrir la fototeca', pt: 'Não foi possível abrir a biblioteca', it: 'Impossibile aprire la libreria')}: $e');
    }
    return _ingest(files);
  }

  String _pickerError(PlatformException e) => switch (e.code) {
        'photo_access_denied' => tr(
            zh: '没有相册访问权限。请在系统设置里允许本应用访问照片。',
            en: 'Photos permission was denied. Allow photo access for this app in system settings.', zht: '沒有照片存取權限。請在系統設定中允許本應用程式存取照片。', ja: '写真へのアクセスが許可されていません。設定でこのアプリに写真へのアクセスを許可してください。', ko: '사진 접근 권한이 없습니다. 설정에서 이 앱의 사진 접근을 허용하세요.', de: 'Kein Zugriff auf Fotos. Erlaube dieser App den Fotozugriff in den Einstellungen.', fr: 'Accès aux Photos refusé. Autorisez l’accès aux photos pour cette app dans Réglages.', es: 'Se denegó el acceso a Fotos. Permítelo para esta app en Ajustes.', pt: 'O acesso a Fotos foi negado. Permita o acesso para este app em Ajustes.', it: 'Accesso a Foto negato. Consentilo per questa app in Impostazioni.'),
        _ => '${tr(zh: '选择照片失败', en: 'Could not pick photos', zht: '無法選取照片', ja: '写真を選べませんでした', ko: '사진을 고르지 못했습니다', de: 'Fotos konnten nicht gewählt werden', fr: 'Impossible de choisir les photos', es: 'No se pudieron elegir las fotos', pt: 'Não foi possível escolher as fotos', it: 'Impossibile scegliere le foto')}: ${e.message ?? e.code}',
      };

  /// Ingest files this app just wrote itself — the in-app burst.
  ///
  /// Same probe and same reporting as the library path, so a capture that
  /// produced something unreadable is reported rather than silently dropped;
  /// it just skips the picker and the HEIC rendition step (the burst is
  /// written as JPEG).
  static Future<ImportResult> fromPaths(List<String> paths) =>
      FrameImporter()._ingest([for (final p in paths) XFile(p)]);

  Future<ImportResult> _ingest(List<XFile> files) async {
    if (files.isEmpty) return const ImportResult(frames: [], skipped: []);
    final frames = <SourceFrame>[];
    final skipped = <String>[];
    Directory? convDir;
    for (final f in files) {
      final name = _displayName(f);
      try {
        var probe = await _probeFile(f.path);
        var path = f.path;
        var baked = false;
        if (probe.format == SourceFormat.heic ||
            (probe.width <= 0 && probe.format == SourceFormat.unknown)) {
          convDir ??= await WorkDirs.fresh('import');
          // `autoCorrectionAngle` bakes the rotation into the pixels while
          // `keepExif` carries the original orientation tag along with them.
          // Both are wanted — the tag is where ISO and shutter live, and the
          // exposure-outlier check needs them — so the rendition is marked
          // as already-upright and nothing downstream rotates it again.
          Uint8List? out;
          try {
            out = await FlutterImageCompress.compressWithFile(
              f.path,
              minWidth: 1 << 20,
              minHeight: 1 << 20,
              quality: 96,
              format: CompressFormat.jpeg,
              keepExif: true,
              autoCorrectionAngle: true,
            );
          } catch (e) {
            debugPrint('system decode failed for $name: $e');
          }
          if (out == null || out.isEmpty) {
            // Only a file that really is HEIC gets the HEIC advice; anything
            // else the system could not decode either is simply not an image.
            skipped.add(probe.format == SourceFormat.heic
                ? '$name: ${tr(zh: '系统无法解码这张 HEIC 照片,请改用 JPEG 导出后再试', en: 'the system could not decode this HEIC photo — export it as JPEG and try again', zht: '系統無法解碼這張 HEIC 照片，請改用 JPEG 匯出後再試', ja: 'この HEIC 写真をシステムが読み込めません。JPEG で書き出してからお試しください', ko: '시스템이 이 HEIC 사진을 해독하지 못합니다. JPEG로 내보낸 뒤 다시 시도하세요', de: 'das System kann dieses HEIC-Foto nicht lesen – als JPEG exportieren und erneut versuchen', fr: 'le système ne peut pas décoder cette photo HEIC – exportez-la en JPEG et réessayez', es: 'el sistema no puede decodificar esta foto HEIC; expórtala como JPEG e inténtalo de nuevo', pt: 'o sistema não conseguiu decodificar esta foto HEIC; exporte como JPEG e tente de novo', it: 'il sistema non riesce a decodificare questa foto HEIC: esportala in JPEG e riprova')}'
                : '$name: ${tr(zh: '不是可识别的图片', en: 'not a recognisable image', zht: '不是可辨識的圖片', ja: '画像として認識できません', ko: '인식할 수 없는 이미지입니다', de: 'kein erkennbares Bild', fr: 'image non reconnue', es: 'no es una imagen reconocible', pt: 'não é uma imagem reconhecível', it: 'non è un’immagine riconoscibile')}');
            continue;
          }
          _seq++;
          final jpgPath = '${convDir.path}/${_seq}_${_asciiStem(name)}.jpg';
          await File(jpgPath).writeAsBytes(out, flush: true);
          path = jpgPath;
          probe = await _probeFile(jpgPath, orientationBaked: true);
          baked = true;
        }
        if (probe.width <= 0 || probe.height <= 0) {
          skipped.add('$name: ${tr(zh: '不是可识别的图片', en: 'not a recognisable image', zht: '不是可辨識的圖片', ja: '画像として認識できません', ko: '인식할 수 없는 이미지입니다', de: 'kein erkennbares Bild', fr: 'image non reconnue', es: 'no es una imagen reconocible', pt: 'não é uma imagem reconhecível', it: 'non è un’immagine riconoscibile')}');
          continue;
        }
        _seq++;
        frames.add(SourceFrame(
          id: '${DateTime.now().microsecondsSinceEpoch}-$_seq',
          path: path,
          name: name,
          bytes: probe.bytes,
          width: probe.width,
          height: probe.height,
          format: probe.format,
          orientationBaked: baked,
          iso: probe.iso,
          exposureSeconds: probe.exposure,
          focalMm: probe.focal,
        ));
      } catch (e) {
        debugPrint('import failed for $name: $e');
        skipped.add('$name: ${tr(zh: '读取失败', en: 'could not be read', zht: '讀取失敗', ja: '読み込めませんでした', ko: '읽지 못했습니다', de: 'konnte nicht gelesen werden', fr: 'illisible', es: 'no se pudo leer', pt: 'não pôde ser lida', it: 'impossibile da leggere')}');
      }
    }
    return ImportResult(frames: frames, skipped: skipped, scratchDir: convDir?.path);
  }

  String _asciiStem(String name) {
    final dot = name.lastIndexOf('.');
    final stem = dot > 0 ? name.substring(0, dot) : name;
    final safe = stem.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    return safe.isEmpty ? 'frame' : safe;
  }

  String _displayName(XFile f) {
    var n = f.name.trim();
    if (n.isEmpty) n = f.path.split(RegExp(r'[\\/]')).last;
    if (n.startsWith('image_picker_')) {
      final ext = n.contains('.') ? n.substring(n.lastIndexOf('.')) : '';
      n = 'IMG_${(++_seq + 1000).toString().substring(1)}$ext';
    }
    return n;
  }
}

Future<_Probe> _probeFile(String path, {bool orientationBaked = false}) =>
    Isolate.run(() {
      final bytes = File(path).readAsBytesSync();
      return _probeBytes(bytes, orientationBaked: orientationBaked);
    });

_Probe _probeBytes(Uint8List bytes, {bool orientationBaked = false}) {
  final format = _sniff(bytes);
  var w = 0;
  var h = 0;
  var orientation = 1;
  int? iso;
  double? exposure;
  double? focal;
  try {
    final dec = img.findDecoderForData(bytes);
    final info = dec?.startDecode(bytes);
    w = info?.width ?? 0;
    h = info?.height ?? 0;
    if (format == SourceFormat.jpeg) {
      final exif = img.decodeJpgExif(bytes);
      if (exif != null) {
        orientation = (exif.imageIfd.orientation ?? 1).clamp(1, 8);
        // Numeric tags: 0x829a ExposureTime, 0x8827 ISO, 0x920a FocalLength.
        exposure = exif.exifIfd[0x829a]?.toDouble();
        iso = exif.exifIfd[0x8827]?.toInt();
        focal = exif.exifIfd[0x920a]?.toDouble();
      }
    }
  } catch (_) {
    // A truncated header reports 0×0; the caller rejects it with a readable
    // message instead of crashing here.
  }
  if (!orientationBaked && orientation >= 5 && orientation <= 8) {
    final t = w;
    w = h;
    h = t;
  }
  if (exposure != null && (exposure <= 0 || !exposure.isFinite)) exposure = null;
  if (iso != null && iso <= 0) iso = null;
  if (focal != null && (focal <= 0 || !focal.isFinite)) focal = null;
  return _Probe(format, w, h, bytes.length, iso, exposure, focal);
}

SourceFormat _sniff(Uint8List b) {
  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
    return SourceFormat.jpeg;
  }
  if (b.length >= 8 &&
      b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47) {
    return SourceFormat.png;
  }
  if (b.length >= 12 && b[4] == 0x66 && b[5] == 0x74 && b[6] == 0x79 && b[7] == 0x70) {
    final brand = String.fromCharCodes(b, 8, 12).toLowerCase();
    if (brand.startsWith('hei') || brand.startsWith('mif') || brand.startsWith('msf')) {
      return SourceFormat.heic;
    }
  }
  return SourceFormat.unknown;
}
