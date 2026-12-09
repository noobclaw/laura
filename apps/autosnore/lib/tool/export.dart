import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'models.dart';
import 'ui_common.dart';

/// Hands files to the system share sheet. The end-to-end test swaps in
/// [debugShareOverride] to open the exact files the user would share (the
/// native sheet cannot be dismissed from a test).
@visibleForTesting
Future<void> Function(ShareParams params)? debugShareOverride;

Future<void> shareFiles(ShareParams params) async {
  final o = debugShareOverride;
  if (o != null) return o(params);
  await SharePlus.instance.share(params);
}

/// Build a CSV of one night's events and hand it to the system share sheet.
/// Written to the cache dir (not the sandbox) since it is a transient export;
/// no network is involved — the OS share sheet routes it wherever the user picks.
/// Returns false if the export could not be produced or shared.
Future<bool> shareSessionCsv(SleepSession s) async {
  try {
    final buf = StringBuffer()
      ..writeln('index,start_time,duration_ms,peak_dbfs,avg_dbfs');
    for (int i = 0; i < s.events.length; i++) {
      final e = s.events[i];
      buf.writeln('${i + 1},${formatClock(e.startMs)},${e.durationMs},'
          '${e.peakDb.toStringAsFixed(1)},${e.avgDb.toStringAsFixed(1)}');
    }
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/${s.id}.csv');
    await f.writeAsString(buf.toString(), flush: true);
    await shareFiles(ShareParams(
      files: [XFile(f.path)],
      text: 'AutoSnore ${formatShortDate(s.startMs)}',
    ));
    return true;
  } catch (e) {
    debugPrint('shareSessionCsv failed: $e');
    return false;
  }
}

/// One row per night: the trend view's numbers, for a spreadsheet or a
/// doctor. No audio exists to export.
Future<bool> shareTrendCsv(List<SleepSession> nights) async {
  try {
    final buf = StringBuffer()
      ..writeln('night_start,night_end,listened_min,interrupted_min,events,events_per_hour,snoring_min,snoring_pct,score,sensitivity,ended_early');
    for (final s in nights) {
      String iso(int ms) => DateTime.fromMillisecondsSinceEpoch(ms).toIso8601String().substring(0, 16);
      buf.writeln('${iso(s.startMs)},${iso(s.endMs)},${(s.listenedMs / 60000).round()},'
          '${(s.interruptedMs / 60000).round()},${s.snoreCount},${s.snoreIndexPerHour.toStringAsFixed(2)},'
          '${(s.totalSnoreMs / 60000).toStringAsFixed(1)},${s.snorePercent.toStringAsFixed(1)},${s.score},'
          '${s.sensitivity.toStringAsFixed(2)},${s.endedEarly}');
    }
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/autosnore-trend.csv');
    await f.writeAsString(buf.toString(), flush: true);
    await shareFiles(ShareParams(files: [XFile(f.path)], text: 'AutoSnore'));
    return true;
  } catch (e) {
    debugPrint('shareTrendCsv failed: $e');
    return false;
  }
}
