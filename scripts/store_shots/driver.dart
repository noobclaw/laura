// Host side of the store-screenshot run (copied into <app>/test_driver/ by
// .github/workflows/store-shots.yml). Each takeScreenshot() in the app's
// integration_test/store_shots_test.dart lands here; we grab the whole
// simulator screen (status bar included, overridden to 9:41) with simctl.
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final out = Platform.environment['SHOT_DIR'] ?? 'shots';
  final sim = Platform.environment['SIM'];
  await integrationDriver(
    onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
      final f = File('$out/$name.png');
      await f.parent.create(recursive: true);
      if (sim != null) {
        final r = await Process.run('xcrun', ['simctl', 'io', sim, 'screenshot', f.path]);
        if (r.exitCode == 0) {
          stdout.writeln('shot $name (simctl)');
          return true;
        }
        stderr.writeln('simctl screenshot failed: ${r.stderr}');
      }
      await f.writeAsBytes(bytes);
      stdout.writeln('shot $name (flutter surface)');
      return true;
    },
  );
}
