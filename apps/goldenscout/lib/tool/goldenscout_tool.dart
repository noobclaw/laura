import 'package:flutter/material.dart';

import '../core/day_change.dart';
import 'location_store.dart';
import 'sensors.dart';
import 'tool_module.dart';
import 'ui/home_shell.dart';

/// GoldenScout: an offline photography light planner. Sun/Moon almanac is pure
/// device-side math; GPS + magnetometer are local sensors; nothing is uploaded.
class GoldenscoutTool implements ToolModule {
  GoldenscoutTool() {
    store.load();
    dayChange.start();
  }

  final LocationStore store = LocationStore();
  final SensorHub sensors = SensorHub();

  /// "Today" is read at build time; this re-runs the build at midnight and
  /// on foreground-resume on a new day so Today never shows yesterday's light.
  final DayChangeNotifier dayChange = DayChangeNotifier();

  @override
  Widget buildHome(BuildContext context) => HomeShell(store: store, sensors: sensors, dayChange: dayChange);

  @override
  List<Widget> buildSettingsItems(BuildContext context) => const [];
}
