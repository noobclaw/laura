package com.laura.cozydays

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // TapTap international build only: TapIapBridge lives in src/tapio and is compiled with -Ptapio=true.
        // Other builds do not have the class and skip this.
        try {
            Class.forName("com.laura.cozydays.TapIapBridge")
                .getConstructor(android.app.Activity::class.java, BinaryMessenger::class.java)
                .newInstance(this, flutterEngine.dartExecutor.binaryMessenger)
        } catch (_: ClassNotFoundException) { }
    }
}
