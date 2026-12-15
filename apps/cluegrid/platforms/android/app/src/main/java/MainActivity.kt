package com.laura.cluegrid

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.util.Base64
import android.view.HapticFeedbackConstants
import android.webkit.*
import androidx.core.content.FileProvider
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

class MainActivity : Activity() {
    private lateinit var view: WebView
    private lateinit var store: Store
    private var ready = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        store = Store(this)
        view = WebView(this)
        view.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            allowFileAccess = false
            allowContentAccess = false
        }
        view.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(v: WebView, r: WebResourceRequest) = true
        }
        view.addJavascriptInterface(Bridge(), "ClueNative")
        setContentView(view)
        view.loadUrl("file:///android_asset/index.html")
    }

    fun emit(kind: String, data: JSONObject = JSONObject()) = runOnUiThread {
        if (!isDestroyed) view.evaluateJavascript("window.clueReceive?.("+data.put("type",kind)+")", null)
    }
    fun prices(items: Map<String,String>) = emit("prices",JSONObject().put("prices",JSONObject(items)))
    fun grant(id: String, token: String) = emit("grant", JSONObject().put("id",id).put("token",token))
    fun error() = emit("error")

    private inner class Bridge {
        @JavascriptInterface
        fun postMessage(text: String) {
            val m = JSONObject(text)
            runOnUiThread {
                when (m.optString("type")) {
                    "catalog" -> { ready=true; store.catalog() }
                    "buy" -> store.buy(m.getString("id"))
                    "restore" -> store.restore()
                    "finish" -> store.finish(m.getString("token"))
                    "review" -> store.review()
                    "open" -> {
                        val uri=Uri.parse(m.getString("url"))
                        if (uri.scheme in listOf("https","mailto")) {
                            runCatching { startActivity(Intent(Intent.ACTION_VIEW,uri)) }.onFailure { error() }
                        }
                    }
                    "haptic" -> view.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                    "share" -> share(m.getString("png"))
                    "time" -> Thread {
                        runCatching {
                            val req = URL("https://256btc.com/privacy/cluegrid/").openConnection() as HttpURLConnection
                            req.requestMethod="HEAD"
                            req.useCaches=false
                            req.connectTimeout=5000
                            req.readTimeout=5000
                            if (req.responseCode==200 && req.date>0) emit("time",JSONObject().put("ms",req.date))
                            req.disconnect()
                        }
                    }.start()
                }
            }
        }
    }

    private fun share(png: String) {
        val folder = File(cacheDir,"cards").apply { mkdirs() }
        val image = File(folder,"ClueGrid.png")
        image.writeBytes(Base64.decode(png.substringAfter(','), Base64.DEFAULT))
        val uri = FileProvider.getUriForFile(this,"$packageName.cards",image)
        val intent = Intent(Intent.ACTION_SEND).setType("image/png")
            .putExtra(Intent.EXTRA_STREAM,uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        startActivity(Intent.createChooser(intent,null))
    }

    override fun onPause() {
        emit("pause")
        view.onPause()
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        view.onResume()
        if (ready) { emit("resume"); store.restore() }
    }

    override fun onDestroy() {
        store.close()
        view.destroy()
        super.onDestroy()
    }
}
