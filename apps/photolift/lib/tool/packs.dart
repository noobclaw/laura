import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../core/l10n.dart';

/// Optional AI model packs (iOS): GFPGAN v1.4 face restoration and DDColor
/// colorization, as Core ML packages. They are not in the app download —
/// the user is asked the first time a feature needs one, the download can be
/// cancelled at any moment, every file is checked against the SHA-256 in the
/// bundled manifest, and from then on everything runs offline. Photos never
/// leave the phone; only the model files come down.
///
/// Host layout: `<base>/<id>.mlpackage/<file path>` (see
/// .github/workflows/photolift-packs.yml, which builds the tree and the
/// manifest bundled at assets/packs/manifest.json).
const String kPackBaseUrl = String.fromEnvironment(
  'PACK_BASE',
  defaultValue: 'https://noobclaw.oss-ap-northeast-1.aliyuncs.com/pixellift/packs/v1/',
);

enum PackFeature {
  faces('faces-gfpgan-v14'),
  color('color-ddcolor-tiny');

  const PackFeature(this.id);
  final String id;

  String get title => switch (this) {
        PackFeature.faces => tr(zh: '人脸修复模型', en: 'Face restoration model', zht: '人臉修復模型', ja: '顔補正モデル', es: 'Modelo de restauración de rostros', pt: 'Modelo de restauração de rostos', de: 'Modell für Gesichtsrestaurierung', fr: 'Modèle de restauration des visages', ko: '얼굴 보정 모델', it: 'Modello per il restauro dei volti'),
        PackFeature.color => tr(zh: '黑白上色模型', en: 'Colorization model', zht: '黑白上色模型', ja: 'カラー化モデル', es: 'Modelo de coloreado', pt: 'Modelo de colorização', de: 'Modell zum Kolorieren', fr: 'Modèle de colorisation', ko: '컬러화 모델', it: 'Modello di colorazione'),
      };

  String get blurb => switch (this) {
        PackFeature.faces => tr(
            zh: '把模糊的人脸修清楚,保留本人五官。',
            en: 'Sharpens blurry faces while keeping each person\'s own features.',
            zht: '把模糊的人臉修清楚，保留本人五官。',
            ja: 'ぼやけた顔をくっきりさせ、その人らしい顔立ちは保ちます。',
            es: 'Aclara rostros borrosos y conserva los rasgos de cada persona.',
            pt: 'Deixa rostos borrados nítidos e mantém os traços de cada pessoa.',
            de: 'Macht unscharfe Gesichter klar und bewahrt die eigenen Gesichtszüge.',
            fr: 'Rend nets les visages flous en gardant les traits de chacun.', ko: '흐린 얼굴을 선명하게 하면서 각자의 이목구비는 그대로 둡니다.', it: 'Rende nitidi i volti sfocati mantenendo i lineamenti di ciascuno.'),
        PackFeature.color => tr(
            zh: '给黑白老照片自动上色。',
            en: 'Adds natural colour to black-and-white photos.',
            zht: '幫黑白老照片自動上色。',
            ja: '白黒写真に自然な色をつけます。',
            es: 'Da color natural a fotos en blanco y negro.',
            pt: 'Dá cor natural a fotos em preto e branco.',
            de: 'Gibt Schwarzweißfotos natürliche Farben.',
            fr: 'Donne des couleurs naturelles aux photos noir et blanc.', ko: '흑백 사진에 자연스러운 색을 입힙니다.', it: 'Dà colori naturali alle foto in bianco e nero.'),
      };
}

class PackFile {
  const PackFile(this.path, this.bytes, this.sha256);
  final String path;
  final int bytes;
  final String sha256;
}

class PackSpec {
  const PackSpec(this.id, this.files);
  final String id;
  final List<PackFile> files;
  int get bytes => files.fold(0, (a, f) => a + f.bytes);
}

enum PackPhase { absent, downloading, verifying, installed, failed }

class PackState {
  const PackState(this.phase, {this.received = 0, this.total = 0, this.error});
  final PackPhase phase;
  final int received;
  final int total;
  /// network | checksum | storage | manifest
  final String? error;
  double get fraction => total <= 0 ? 0 : (received / total).clamp(0.0, 1.0);
}

class PackCancelled implements Exception {
  const PackCancelled();
}

class PackException implements Exception {
  const PackException(this.code, [this.message]);
  final String code;
  final String? message;
  @override
  String toString() => 'PackException($code${message == null ? '' : ': $message'})';
}

/// Decimal megabytes, as iOS shows sizes everywhere (Settings > Storage, the
/// App Store) and as the store listing quotes the packs (88 MB / 62 MB).
String formatMB(int bytes) {
  final mb = bytes / 1000000;
  return mb >= 100 ? '${mb.round()} MB' : '${mb.toStringAsFixed(1)} MB';
}

class PackManager extends ChangeNotifier {
  PackManager._();
  static final PackManager instance = PackManager._();

  static const MethodChannel _native = MethodChannel('photolift/upscale');

  final Map<PackFeature, PackState> _state = {};
  Map<String, PackSpec>? _specs;
  Directory? _root;
  bool _supported = false;
  bool _ready = false;
  HttpClient? _client;
  HttpClientRequest? _request;
  StreamSubscription<List<int>>? _sub;
  /// Completes when the current file's body has been read; cancel() fails it
  /// at once (a cancelled subscription never calls onDone, so without this
  /// the download would sit waiting on its timeout).
  Completer<void>? _done;
  bool _cancel = false;
  PackFeature? _active;

  /// True where the native side can run the packs (iOS with the Core ML
  /// bridge). Android and tests hide the features.
  bool get supported => _supported;
  bool get ready => _ready;

  /// Where the packs are fetched from; tests point it at a local server.
  @visibleForTesting
  String baseUrl = kPackBaseUrl;
  PackFeature? get active => _active;

  PackState state(PackFeature f) => _state[f] ?? const PackState(PackPhase.absent);
  bool installed(PackFeature f) => state(f).phase == PackPhase.installed;
  PackSpec? spec(PackFeature f) => _specs?[f.id];

  @visibleForTesting
  void debugReset({required bool supported, Directory? root, Map<String, PackSpec>? specs}) {
    _supported = supported;
    _root = root;
    _specs = specs;
    _state.clear();
    _ready = true;
  }

  Future<void> init() async {
    if (_ready) return;
    try {
      final caps = await _native.invokeMapMethod<String, dynamic>('capabilities');
      _supported = caps?['packs'] == true;
    } catch (_) {
      _supported = false;
    }
    if (_supported) {
      try {
        final raw = jsonDecode(await rootBundle.loadString('assets/packs/manifest.json')) as Map<String, dynamic>;
        _specs = {
          for (final p in (raw['packs'] as List).cast<Map<String, dynamic>>())
            p['id'] as String: PackSpec(p['id'] as String, [
              for (final f in (p['files'] as List).cast<Map<String, dynamic>>())
                PackFile(f['path'] as String, (f['bytes'] as num).toInt(), f['sha256'] as String),
            ]),
        };
      } catch (e) {
        debugPrint('pack manifest unavailable: $e');
        _supported = false;
      }
    }
    if (_supported) {
      final support = await getApplicationSupportDirectory();
      _root = Directory('${support.path}/packs');
      await _root!.create(recursive: true);
      for (final f in PackFeature.values) {
        if (await _isComplete(f)) _state[f] = const PackState(PackPhase.installed);
      }
      // Leftovers from a download the app was killed in the middle of.
      final staging = Directory('${_root!.path}/.staging');
      if (await staging.exists()) {
        try {
          await staging.delete(recursive: true);
        } catch (_) {}
      }
    }
    _ready = true;
    notifyListeners();
  }

  Directory _packageDir(String id) => Directory('${_root!.path}/$id.mlpackage');

  Future<bool> _isComplete(PackFeature f) async {
    final s = spec(f);
    if (s == null || _root == null) return false;
    final dir = _packageDir(s.id);
    for (final file in s.files) {
      final fl = File('${dir.path}/${file.path}');
      if (!await fl.exists() || await fl.length() != file.bytes) return false;
    }
    return true;
  }

  /// Bytes the installed packs take (the compiled copy roughly doubles it
  /// only for a moment; Core ML's compiled form references the weights).
  Future<int> diskBytes(PackFeature f) async {
    if (_root == null) return 0;
    var total = 0;
    for (final d in [_packageDir(f.id), Directory('${_root!.path}/${f.id}.mlmodelc')]) {
      if (!await d.exists()) continue;
      await for (final e in d.list(recursive: true, followLinks: false)) {
        if (e is File) total += await e.length();
      }
    }
    return total;
  }

  Future<void> remove(PackFeature f) async {
    if (_root == null) return;
    for (final d in [_packageDir(f.id), Directory('${_root!.path}/${f.id}.mlmodelc')]) {
      if (await d.exists()) await d.delete(recursive: true);
    }
    _state[f] = const PackState(PackPhase.absent);
    notifyListeners();
  }

  void cancel() {
    if (_active == null) return;
    _cancel = true;
    final d = _done;
    if (d != null && !d.isCompleted) d.completeError(const PackCancelled());
    _sub?.cancel();
    _request?.abort(const PackCancelled());
    _client?.close(force: true);
  }

  void _set(PackFeature f, PackState s) {
    _state[f] = s;
    notifyListeners();
  }

  /// Downloads, verifies and installs [f]. Throws [PackCancelled] or
  /// [PackException]; on either, nothing partial is left behind.
  Future<void> download(PackFeature f) async {
    if (installed(f)) return;
    if (_active != null) throw const PackException('busy');
    final s = spec(f);
    if (s == null || _root == null) throw const PackException('manifest');
    _active = f;
    _cancel = false;
    final staging = Directory('${_root!.path}/.staging/${s.id}.mlpackage');
    var received = 0;
    _set(f, PackState(PackPhase.downloading, received: 0, total: s.bytes));
    try {
      if (await staging.exists()) await staging.delete(recursive: true);
      await staging.create(recursive: true);
      for (final file in s.files) {
        final dest = File('${staging.path}/${file.path}');
        await dest.parent.create(recursive: true);
        await _fetch(Uri.parse('$baseUrl${s.id}.mlpackage/${file.path.split('/').map(Uri.encodeComponent).join('/')}'),
            dest, file.bytes, (n) {
          received += n;
          _set(f, PackState(PackPhase.downloading, received: received, total: s.bytes));
        });
        if (_cancel) throw const PackCancelled();
      }
      _set(f, PackState(PackPhase.verifying, received: s.bytes, total: s.bytes));
      for (final file in s.files) {
        if (_cancel) throw const PackCancelled();
        final hex = await _native.invokeMethod<String>('sha256', {'path': '${staging.path}/${file.path}'});
        if (hex != file.sha256) throw PackException('checksum', file.path);
      }
      if (_cancel) throw const PackCancelled();
      final dest = _packageDir(s.id);
      if (await dest.exists()) await dest.delete(recursive: true);
      final compiled = Directory('${_root!.path}/${s.id}.mlmodelc');
      if (await compiled.exists()) await compiled.delete(recursive: true);
      await staging.rename(dest.path);
      _set(f, const PackState(PackPhase.installed));
    } catch (e) {
      try {
        if (await staging.exists()) await staging.delete(recursive: true);
      } catch (_) {}
      if (e is PackCancelled || _cancel) {
        _set(f, const PackState(PackPhase.absent));
        throw const PackCancelled();
      }
      final code = e is PackException
          ? e.code
          : e is FileSystemException
              ? 'storage'
              : 'network';
      _set(f, PackState(PackPhase.failed, error: code));
      throw e is PackException ? e : PackException(code, '$e');
    } finally {
      _active = null;
      _request = null;
      _sub = null;
      _client?.close(force: true);
      _client = null;
    }
  }

  Future<void> _fetch(Uri url, File dest, int expected, void Function(int) onBytes) async {
    // Two retries for a dropped connection, resuming where it stopped.
    for (var attempt = 0;; attempt++) {
      if (_cancel) throw const PackCancelled();
      var have = await dest.exists() ? await dest.length() : 0;
      if (have == expected) return;
      if (have > expected) {
        await dest.delete();
        have = 0;
      }
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
      _client = client;
      try {
        final req = await client.getUrl(url);
        _request = req;
        if (have > 0) req.headers.set(HttpHeaders.rangeHeader, 'bytes=$have-');
        final res = await req.close();
        if (_cancel) throw const PackCancelled();
        if (res.statusCode == 200 && have > 0) {
          // Server ignored the range: start this file over.
          onBytes(-have);
          have = 0;
        } else if (res.statusCode != 200 && res.statusCode != 206) {
          throw PackException('network', 'HTTP ${res.statusCode}');
        }
        final sink = dest.openWrite(mode: have > 0 ? FileMode.append : FileMode.write);
        final done = Completer<void>();
        _done = done;
        // No data for 60 s = a stalled connection: retry, resuming.
        Timer? stall;
        void armStall() {
          stall?.cancel();
          stall = Timer(const Duration(seconds: 60), () {
            if (!done.isCompleted) done.completeError(const PackException('network', 'stalled'));
            _sub?.cancel();
          });
        }
        armStall();
        _sub = res.listen((chunk) {
          sink.add(chunk);
          onBytes(chunk.length);
          armStall();
        }, onError: (Object e) {
          if (!done.isCompleted) done.completeError(e);
        }, onDone: () {
          if (!done.isCompleted) done.complete();
        }, cancelOnError: true);
        try {
          await done.future;
        } finally {
          _done = null;
          stall?.cancel();
          await sink.flush();
          await sink.close();
        }
        if (_cancel) throw const PackCancelled();
        final got = await dest.length();
        if (got != expected) throw PackException('network', 'short read $got/$expected');
        return;
      } catch (e) {
        if (_cancel || e is PackCancelled) throw const PackCancelled();
        if (e is PackException && e.code != 'network') rethrow;
        if (attempt >= 2) rethrow;
        await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
      } finally {
        client.close(force: true);
      }
    }
  }
}

/// User-facing text for a failed download.
String describePackError(Object e) {
  final code = e is PackException ? e.code : 'network';
  return switch (code) {
    'checksum' => tr(zh: '下载的文件校验不通过,已删除。请再试一次。', en: 'The downloaded file did not pass the integrity check and was removed. Please try again.', zht: '下載的檔案校驗不通過，已刪除。請再試一次。', ja: 'ダウンロードしたファイルの検証に失敗したため削除しました。もう一度お試しください。', es: 'El archivo descargado no superó la comprobación y se eliminó. Inténtalo de nuevo.', pt: 'O arquivo baixado não passou na verificação e foi removido. Tente de novo.', de: 'Die geladene Datei hat die Prüfung nicht bestanden und wurde entfernt. Bitte erneut versuchen.', fr: 'Le fichier téléchargé n’a pas passé la vérification et a été supprimé. Réessayez.', ko: '다운로드한 파일이 무결성 검사를 통과하지 못해 삭제했습니다. 다시 시도해 주세요.', it: 'Il file scaricato non ha superato il controllo ed è stato eliminato. Riprova.'),
    'storage' => tr(zh: '手机存储空间不足,无法保存模型。', en: 'Not enough free storage on the phone for the model.', zht: '手機儲存空間不足，無法儲存模型。', ja: '端末の空き容量が足りず、モデルを保存できません。', es: 'No hay espacio suficiente en el teléfono para el modelo.', pt: 'Não há espaço livre suficiente no celular para o modelo.', de: 'Nicht genug freier Speicher für das Modell.', fr: 'Espace de stockage insuffisant pour le modèle.', ko: '모델을 저장할 휴대폰 공간이 부족합니다.', it: 'Spazio libero insufficiente sul telefono per il modello.'),
    _ => tr(zh: '下载中断了。请检查网络后重试。', en: 'The download was interrupted. Check your connection and try again.', zht: '下載中斷了。請檢查網路後重試。', ja: 'ダウンロードが中断しました。接続を確認してもう一度お試しください。', es: 'La descarga se interrumpió. Revisa tu conexión e inténtalo de nuevo.', pt: 'O download foi interrompido. Verifique a conexão e tente de novo.', de: 'Der Download wurde unterbrochen. Prüfe die Verbindung und versuche es erneut.', fr: 'Le téléchargement a été interrompu. Vérifiez votre connexion et réessayez.', ko: '다운로드가 중단되었습니다. 연결을 확인하고 다시 시도하세요.', it: 'Il download si è interrotto. Controlla la connessione e riprova.'),
  };
}
