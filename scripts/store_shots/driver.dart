// Host side of the store-screenshot run (copied into <app>/test_driver/ by
// .github/workflows/store-shots.yml). integration_test hands every
// takeScreenshot() image over in one batch after the test finishes, so the
// bytes it captured at the time are the only faithful picture — a simulator
// capture taken here would show the last screen for every name.
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final out = Platform.environment['SHOT_DIR'] ?? 'shots';
  await integrationDriver(
    onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
      final f = File('$out/$name.png');
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes);
      stdout.writeln('shot $name ${bytes.length} bytes');
      return true;
    },
  );
}
