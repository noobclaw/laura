import 'package:flutter/material.dart';

import 'store.dart';
import 'tool_module.dart';
import 'ui/home_screen.dart';

/// The stacker: home explains the job in one line and starts it; everything
/// else is behind the flow.
class AstropileTool extends ToolModule {
  AstropileTool();

  final AstroStore store = AstroStore();

  @override
  Widget buildHome(BuildContext context) => HomeScreen(store: store);
}
