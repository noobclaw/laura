package com.laura.spinmower

import android.content.Intent
import android.net.Uri
import android.util.Base64
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // Android shell helpers for lib/main.dart: the result card goes to the system share sheet,
        // and the rate button opens the store page in the browser or store app.
        MethodChannel(messenger, "com.laura.spinmower/android").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "share" -> result.success(share(call.argument<String>("png") ?: "", call.argument<String>("text") ?: ""))
                    "openUrl" -> {
                        val url = call.argument<String>("url") ?: ""
                        if (!url.startsWith("https://")) { result.success(false); return@setMethodCallHandler }
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Throwable) {
                result.success(false)
            }
        }
        // TapTap international build only: TapIapBridge lives in src/tapio and is compiled with -Ptapio=true.
        // Other builds do not have the class and skip this.
        try {
            Class.forName("com.laura.spinmower.TapIapBridge")
                .getConstructor(android.app.Activity::class.java, BinaryMessenger::class.java)
                .newInstance(this, messenger)
        } catch (_: ClassNotFoundException) { }
    }

    private fun share(pngBase64: String, text: String): Boolean {
        if (pngBase64.isEmpty() || pngBase64.length > 24_000_000) return false
        val dir = File(cacheDir, "share").apply { mkdirs() }
        val file = File(dir, "spin-mower.png")
        file.writeBytes(Base64.decode(pngBase64, Base64.DEFAULT))
        val uri = FileProvider.getUriForFile(this, "$packageName.share", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            if (text.isNotEmpty()) putExtra(Intent.EXTRA_TEXT, text)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(Intent.createChooser(send, null).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
        return true
    }
}
