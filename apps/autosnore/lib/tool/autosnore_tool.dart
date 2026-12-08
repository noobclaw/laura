import 'package:flutter/material.dart';

import 'store.dart';
import 'tool_module.dart';
import 'ui/home_screen.dart';

/// AutoSnore: offline snore recorder. The store is created once and shared
/// across every screen.
class AutoSnoreTool extends ToolModule {
  AutoSnoreTool() {
    store.load();
  }

  final AutoSnoreStore store = AutoSnoreStore();

  @override
  Widget buildHome(BuildContext context) => HomeScreen(store: store);

  @override
  List<Widget> buildSettingsItems(BuildContext context) => const [];
}
