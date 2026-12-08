import 'package:flutter/material.dart';

import '../core/day_change.dart';
import 'home_screen.dart';
import 'job_runner.dart';
import 'store.dart';
import 'tool_module.dart';

/// PhotoLift: on-device Real-ESRGAN upscaling for old photos.
class PhotoLiftTool extends ToolModule {
  PhotoLiftTool() {
    runner = LiftJobRunner(store);
    store.load();
    // The free allowance is per local day: re-render the quota card when the
    // day changes under an open app (midnight, or resume on a later day).
    _dayChange
      ..addListener(store.dayChanged)
      ..start();
  }

  final PhotoLiftStore store = PhotoLiftStore();
  late final LiftJobRunner runner;
  final DayChangeNotifier _dayChange = DayChangeNotifier();

  @override
  Widget buildHome(BuildContext context) => HomeScreen(store: store, runner: runner);

}
