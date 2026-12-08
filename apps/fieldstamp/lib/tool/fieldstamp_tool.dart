import 'package:flutter/material.dart';

import 'sensors.dart';
import 'store.dart';
import 'tool_module.dart';
import 'ui/camera_screen.dart';

/// SiteStamp: an offline GPS field-evidence camera. Everything the shell needs
/// is behind [ToolModule]; the store and sensor hub are created once and shared.
class FieldStampTool extends ToolModule {
  FieldStampTool() {
    store.load();
  }

  final FieldStampStore store = FieldStampStore();
  final SensorHub sensors = SensorHub();

  @override
  Widget buildHome(BuildContext context) => CameraScreen(store: store, sensors: sensors);
}
