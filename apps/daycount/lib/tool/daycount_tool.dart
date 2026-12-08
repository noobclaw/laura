import 'package:flutter/material.dart';

import '../core/day_change.dart';
import '../core/l10n.dart';
import 'store.dart';
import 'tool_module.dart';
import 'ui/home_screen.dart';
import 'widget_bridge.dart';

/// 倒数日 Daybird — offline countdown & anniversary tracker.
class DaycountTool extends ToolModule {
  DaycountTool() {
    // Every "N days" on screen is computed from DateTime.now() at build
    // time; without this an app left open overnight kept yesterday's numbers
    // and never told the home-screen widget to re-render either.
    dayChange
      ..start()
      ..addListener(() {
        store.touch();
        // Re-push, not just re-render: which days the widget shows is chosen
        // at push time, so a passed one-off day must make way.
        WidgetBridge.push(store.events);
      });
    // Label templates are written in the app language; switching it must
    // reach the widget too.
    AppLanguage.override.addListener(() => WidgetBridge.push(store.events));
  }

  final EventStore store = EventStore()..load();
  final DayChangeNotifier dayChange = DayChangeNotifier();

  @override
  Widget buildHome(BuildContext context) => HomeScreen(store: store);
}
