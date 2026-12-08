import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show FileImage;
import 'package:path_provider/path_provider.dart';

import '../core/json_file_store.dart';
import 'engine/asterism.dart';
import 'engine/stack.dart';
import 'models.dart';

/// Frames per stack on the free tier. Six is a real burst — enough to halve
/// the noise and to see every part of the app work — not a teaser.
const int kFreeFrameLimit = 6;

/// Frames per stack with Pro. Above ~32 the returns are small and the
/// scratch-disk footprint stops being reasonable on a phone.
const int kProFrameLimit = 32;

/// Written price, shown only until the store answers with the real one.
const String kProFallbackPrice = r'$3.99';

/// Persistent state: the Pro flag, the lifetime counter and the remembered
/// stacking settings (Pro). One JSON document, atomic writes.
class AstroStore extends ChangeNotifier {
  AstroStore();

  final JsonFileStore _file = JsonFileStore('astropile.json');

  bool pro = false;
  bool loaded = false;

  /// Lifetime number of finished stacks, shown on the home hero.
  int stackedCount = 0;

  StackMode mode = StackMode.mean;
  WorkScale scale = WorkScale.full;

  /// The most recent stack, kept for the home screen: a preview image plus
  /// the per-frame residual strip. Null until the first stack finishes.
  LastStack? last;

  int get frameLimit => pro ? kProFrameLimit : kFreeFrameLimit;

  Future<void> load() async {
    if (loaded) return;
    var storedPro = false;
    try {
      final j = await _file.read();
      // StoreKit replays purchases at launch, and that callback can land
      // *during* the read above. Sampling the in-memory flag afterwards is
      // what keeps such a replay from being overwritten by the file — the
      // other order silently drops a restored purchase.
      final earlyPro = pro;
      if (j != null) {
        storedPro = j['pro'] == true;
        pro = earlyPro || storedPro;
        stackedCount = (j['stackedCount'] as num?)?.toInt() ?? 0;
        final l = j['last'];
        if (l is Map<String, dynamic>) {
          // Only the file name is stored: the app container's absolute path
          // can change when iOS updates the app.
          final dir = (await getApplicationDocumentsDirectory()).path;
          last = LastStack.fromJson(l, dir);
        }
        if (pro) {
          mode = StackMode.values.firstWhere(
            (m) => m.name == j['mode'],
            // A file written by an older build, or a hand-edited one: fall
            // back rather than throw on a name that no longer exists.
            orElse: () => StackMode.mean,
          );
          scale = j['scale'] == 'half' ? WorkScale.half : WorkScale.full;
        }
      }
    } catch (e) {
      debugPrint('astropile store load failed: $e');
    }
    loaded = true;
    if (pro && !storedPro) _save();
    notifyListeners();
  }

  void _save() {
    if (!loaded) return; // never clobber the file before the first read
    _file.write({
      'version': 1,
      'pro': pro,
      'stackedCount': stackedCount,
      'mode': mode.name,
      'scale': scale.name,
      if (last != null) 'last': last!.toJson(),
    });
  }

  /// Keep [png] (the toned preview) and the run's figures for the home screen.
  Future<void> recordLast(Uint8List png, StackOutcome outcome) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/last_stack.png');
      await f.writeAsBytes(png, flush: true);
      await FileImage(f).evict(); // same path every time: drop the old picture
      last = LastStack(
        imagePath: f.path,
        savedAt: DateTime.now(),
        mode: outcome.mode,
        width: outcome.width,
        height: outcome.height,
        frames: [
          for (final r in outcome.reports)
            (rms: r.rmsPixels, ok: r.ok, unaligned: r.unaligned),
        ],
      );
      _save();
      notifyListeners();
    } catch (e) {
      debugPrint('last stack not kept: $e');
    }
  }

  void unlockPro() {
    if (pro) return;
    pro = true;
    _save();
    notifyListeners();
  }

  void addStacked() {
    stackedCount++;
    _save();
    notifyListeners();
  }

  /// Median and kappa-sigma are the Pro half of the split; a free user who
  /// somehow holds one of them still gets mean, so the gate cannot be
  /// bypassed by a stale settings file. Star trails is free — the free frame
  /// cap already limits how long an arc it can draw.
  StackSettings get settings => StackSettings(
        mode: !mode.needsPro || pro ? mode : StackMode.mean,
        scale: scale,
      );

  /// Dark/flat calibration is a Pro feature; the same stale-file reasoning
  /// applies, so the run asks here rather than trusting the screen.
  bool get canCalibrate => pro;

  void setMode(StackMode m) {
    if (mode == m) return;
    mode = m;
    if (pro) _save();
    notifyListeners();
  }

  void setScale(WorkScale s) {
    if (scale == s) return;
    scale = s;
    if (pro) _save();
    notifyListeners();
  }
}

/// What the home screen shows about the latest stack.
class LastStack {
  LastStack({
    required this.imagePath,
    required this.savedAt,
    required this.mode,
    required this.width,
    required this.height,
    required this.frames,
  });

  final String imagePath;
  final DateTime savedAt;
  final StackMode mode;
  final int width;
  final int height;
  final List<({double rms, bool ok, bool unaligned})> frames;

  int get used => frames.where((f) => f.ok).length;
  int get dropped => frames.length - used;

  /// Enough of a report for [ResidualBars]; names are not kept.
  List<FrameReport> get reports => [
        for (var i = 0; i < frames.length; i++)
          FrameReport(
            frameId: '$i',
            name: '',
            rmsPixels: frames[i].rms,
            unaligned: frames[i].unaligned,
            failure: frames[i].ok ? null : AlignFailure.values.first,
          ),
      ];

  Map<String, dynamic> toJson() => {
        'file': imagePath.split(Platform.pathSeparator).last,
        'at': savedAt.toIso8601String(),
        'mode': mode.name,
        'w': width,
        'h': height,
        'frames': [
          for (final f in frames) [f.rms, f.ok, f.unaligned],
        ],
      };

  static LastStack? fromJson(Map<String, dynamic> j, String dir) {
    try {
      final file = j['file'] as String? ?? (j['path'] as String).split('/').last;
      return LastStack(
        imagePath: '$dir/$file',
        savedAt: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
        mode: StackMode.values.firstWhere((m) => m.name == j['mode'], orElse: () => StackMode.mean),
        width: (j['w'] as num?)?.toInt() ?? 0,
        height: (j['h'] as num?)?.toInt() ?? 0,
        frames: [
          for (final f in (j['frames'] as List<dynamic>? ?? const []))
            if (f is List && f.length == 3)
              (rms: (f[0] as num).toDouble(), ok: f[1] == true, unaligned: f[2] == true),
        ],
      );
    } catch (_) {
      return null;
    }
  }
}
