import 'package:flutter/foundation.dart';

import '../core/json_file_store.dart';
import '../core/l10n.dart';
import 'engine/watermark_math.dart';
import 'models.dart';

/// Free tier: every tool works fully on up to this many images per run.
const int kFreeBatchLimit = 3;

/// How many photos the picker lets someone tick. Free users may still pick a
/// few more than they can process (the extras show locked, which is how the
/// limit is explained); Pro is capped only to keep a batch's memory sane.
int pickLimit(PicboxStore store) => store.pro ? 100 : 10;

/// Why a picture beyond the free batch was not processed (also how the
/// result screen recognises those rows).
String freeLimitReason() => tr(
      zh: '免费版每次处理 $kFreeBatchLimit 张。更改选择或解锁 Pro。',
      en: 'The free batch limit is $kFreeBatchLimit. Change selection or unlock Pro.',
      zht: '免費版每次處理 $kFreeBatchLimit 張。請更改選擇或解鎖 Pro。',
      ja: '無料版は1回$kFreeBatchLimit枚までです。選択を変えるか Pro を解除してください。',
      ko: '무료판은 1회 $kFreeBatchLimit장까지입니다. 선택을 바꾸거나 Pro를 잠금 해제하세요.',
      de: 'Gratis sind $kFreeBatchLimit Bilder pro Durchgang. Auswahl ändern oder Pro freischalten.',
      fr: 'La version gratuite traite $kFreeBatchLimit images par lot. Modifiez la sélection ou débloquez Pro.',
      es: 'La versión gratis procesa $kFreeBatchLimit imágenes por lote. Cambia la selección o desbloquea Pro.',
      pt: 'A versão grátis processa $kFreeBatchLimit imagens por lote. Mude a seleção ou desbloqueie o Pro.',
      it: 'La versione gratuita elabora $kFreeBatchLimit immagini per lotto. Cambia selezione o sblocca Pro.',
    );

/// Persistent state: the Pro flag, per-tool remembered settings (Pro) and
/// watermark presets (Pro). One JSON document, atomic writes, never
/// destroyed on a bad read (see core/json_file_store.dart).
class PicboxStore extends ChangeNotifier {
  PicboxStore() {
    current = this;
  }

  /// The app's store (one per process), for the paywall's batch preview.
  static PicboxStore? current;

  final JsonFileStore _file = JsonFileStore('picbox.json');

  bool pro = false;
  bool loaded = false;

  /// Lifetime counter shown on the home hero ("已处理 N 张").
  int processedCount = 0;

  /// Bytes before/after for each image of the last finished batch (the
  /// home "Last batch" bars). Persisted; only sizes, never names or paths.
  final List<(int, int)> lastBatch = [];

  /// The last batch's results, this session only (outputs are temporary
  /// until saved), so the home can reopen them.
  List<JobResult>? lastResults;

  /// The tool that made [lastBatch]. Persisted with it: without it the home
  /// card after a restart reported a crop or a watermark as bytes saved.
  ToolKind? lastKind;

  /// Remembered tool settings, keyed by tool name. Only written for Pro;
  /// the free tier starts every tool from defaults.
  final Map<String, Map<String, dynamic>> settings = {};

  /// Saved watermark presets (Pro).
  final List<WatermarkPreset> presets = [];

  Future<void> load() async {
    if (loaded) return;
    // StoreKit can replay a purchase before this read finishes; a Pro flag
    // that arrived early must survive the load and get written afterwards.
    final earlyPro = pro;
    try {
      final j = await _file.read();
      if (j != null) {
        pro = earlyPro || j['pro'] == true;
        processedCount = (j['processedCount'] as num?)?.toInt() ?? 0;
        final lb = j['lastBatch'];
        if (lb is List) {
          for (final e in lb) {
            if (e is List && e.length == 2 && e[0] is num && e[1] is num) {
              lastBatch.add(((e[0] as num).toInt(), (e[1] as num).toInt()));
            }
          }
        }
        // What the last batch did, so the home card after a restart still
        // describes a crop as a crop (not as "−X MB").
        final lk = j['lastKind'];
        if (lk is String) {
          for (final k in ToolKind.values) {
            if (k.name == lk) lastKind = k;
          }
        }
        final s = j['settings'];
        if (s is Map) {
          s.forEach((k, v) {
            if (k is String && v is Map) {
              settings[k] = Map<String, dynamic>.from(v);
            }
          });
        }
        final p = j['presets'];
        if (p is List) {
          for (final e in p) {
            if (e is Map) {
              presets.add(WatermarkPreset.fromJson(Map<String, dynamic>.from(e)));
            }
          }
        }
      }
    } catch (e) {
      debugPrint('picbox store load failed: $e');
    }
    loaded = true;
    if (earlyPro) _save();
    notifyListeners();
  }

  void _save() {
    if (!loaded) return; // never clobber the file before the first read
    _file.write({
      'version': 1,
      'pro': pro,
      'processedCount': processedCount,
      'lastBatch': [for (final (a, b) in lastBatch) [a, b]],
      'lastKind': lastKind?.name,
      'settings': settings,
      'presets': presets.map((p) => p.toJson()).toList(),
    });
  }

  void unlockPro() {
    if (pro) return;
    pro = true;
    _save();
    notifyListeners();
  }

  void addProcessed(int n) {
    if (n <= 0) return;
    processedCount += n;
    _save();
    notifyListeners();
  }

  /// Remember [json] for [tool]. No-op on the free tier.
  /// Photos picked on the home screen before a tool was chosen; the next
  /// tool screen takes them.
  List<SourceImage> _pending = const [];
  void setPendingImages(List<SourceImage> images) => _pending = List.of(images);
  List<SourceImage> takePendingImages() {
    final p = _pending;
    _pending = const [];
    return p;
  }

  /// The temporary outputs were deleted: the last results can't be reopened
  /// (the sizes and the tool that made them stay for the home card).
  void forgetLastResults() {
    lastResults = null;
    notifyListeners();
  }

  void setLastBatch(ToolKind kind, List<JobResult> results) {
    final ok = results.where((r) => r.ok && r.outputBytes != null).toList();
    if (ok.isEmpty) return;
    lastBatch
      ..clear()
      ..addAll([for (final r in ok) (r.source.bytes, r.outputBytes!)]);
    lastResults = results;
    lastKind = kind;
    _save();
    notifyListeners();
  }

  void rememberSettings(String tool, Map<String, dynamic> json) {
    if (!pro) return;
    settings[tool] = json;
    _save();
  }

  Map<String, dynamic>? settingsFor(String tool) => pro ? settings[tool] : null;

  void addPreset(WatermarkPreset p) {
    presets.removeWhere((e) => e.name == p.name);
    presets.insert(0, p);
    _save();
    notifyListeners();
  }

  void removePreset(String name) {
    presets.removeWhere((e) => e.name == name);
    _save();
    notifyListeners();
  }
}

class WatermarkPreset {
  const WatermarkPreset({required this.name, required this.spec});
  final String name;
  final WatermarkSpec spec;

  Map<String, dynamic> toJson() => {'name': name, 'spec': spec.toJson()};

  static WatermarkPreset fromJson(Map<String, dynamic> j) => WatermarkPreset(
        name: j['name'] as String? ?? '',
        spec: WatermarkSpec.fromJson(
            Map<String, dynamic>.from(j['spec'] as Map? ?? const {})),
      );
}
