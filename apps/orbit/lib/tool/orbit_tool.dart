import 'package:flutter/material.dart';

import 'sensors.dart';
import 'store.dart';
import 'tool_module.dart';
import 'ui/passes_screen.dart';

/// Orbit: offline satellite pass predictions. SGP4 runs on the device against
/// bundled or pasted element sets; nothing is fetched.
class OrbitTool implements ToolModule {
  OrbitTool() {
    store.load();
  }

  final OrbitStore store = OrbitStore();
  final SensorHub sensors = SensorHub();

  @override
  Widget buildHome(BuildContext context) => PassesScreen(store: store, sensors: sensors);

  @override
  List<Widget> buildSettingsItems(BuildContext context) => const [];
}
