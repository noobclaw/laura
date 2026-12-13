package com.laura.pooldose

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.util.AtomicFile
import android.widget.Toast
import androidx.compose.runtime.*
import com.android.billingclient.api.*
import com.android.billingclient.api.BillingClient.BillingResponseCode.*
import com.google.android.play.core.review.ReviewManagerFactory
import java.io.File
import java.util.Locale

const val sku = "com.laura.pooldose.pro_unlock"
val languages = listOf("en","zh-Hans","zh-Hant","es","de","fr","ja","ko","pt-BR","it")
val languageNames = listOf("English","简体中文","繁體中文","Español","Deutsch","Français","日本語","한국어","Português (Brasil)","Italiano")
private fun initialLanguage(): String {
    val l = Locale.getDefault()
    return when(l.language) {
        "zh" -> if(l.script=="Hant" || l.country in setOf("TW","HK","MO")) languages[2] else languages[1]
        "pt" -> "pt-BR"
        else -> languages.firstOrNull { it==l.language } ?: "en"
    }
}
class Store(val host: Activity) : PurchasesUpdatedListener {
    private val prefs = host.getSharedPreferences("pooldose",Context.MODE_PRIVATE)
    var lang by mutableStateOf(prefs.getString("lang",null) ?: initialLanguage())
    var metric by mutableStateOf(prefs.getBoolean("metric",false))
    var pro by mutableStateOf(prefs.getBoolean("pro",false))
        private set
    var product by mutableStateOf<ProductDetails?>(null)
    var busy by mutableStateOf(false)
    private val contexts = mutableMapOf<String,Context>()
    fun t(key: String): String {
        val id = words[key] ?: return key
        val ctx = contexts.getOrPut(lang) {
            val tag = when(lang) { "zh-Hans" -> "zh-CN"; "zh-Hant" -> "zh-TW"; else -> lang }
            host.createConfigurationContext(Configuration(host.resources.configuration).apply { setLocale(Locale.forLanguageTag(tag)) })
        }
        return ctx.getString(id)
    }
    fun notifyUser(key: String) = Toast.makeText(host,t(key),Toast.LENGTH_LONG).show()
    fun settings(language: String = lang, metricUnits: Boolean = metric) {
        lang=language
        metric=metricUnits
        prefs.edit().putString("lang",lang).putBoolean("metric",metric).apply()
    }
    fun openLink(url: String) {
        runCatching { host.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(url))) }.onFailure { notifyUser("fileerror") }
    }
    fun privacy() = openLink("https://256btc.com/privacy/pooldose/?lang=$lang")

    private val file = AtomicFile(File(host.noBackupFilesDir,"water.json"))
    var damaged = false
    var rows by mutableStateOf(try {
        if(file.baseFile.exists() || File(file.baseFile.path+".bak").exists()) Backup.decode(String(file.readFully(),Charsets.UTF_8))
        else emptyList()
    } catch (_: Exception) {
        damaged=true
        notifyUser("fileerror")
        emptyList()
    })
        private set
    private val example = Water(name=t("backyard"))
    var selected by mutableStateOf(prefs.getString("selected","") ?: "")
    val pool get() = rows.find { it.at==0L && it.id==selected } ?: rows.find { it.at==0L } ?: example.copy(name=t("backyard"))
    val logs get() = rows.count { it.at>0 }
    fun choose(w: Water) {
        selected=w.id
        prefs.edit().putString("selected",selected).apply()
    }
    fun write(next: List<Water>,restore: Boolean=false): Boolean {
        if (damaged && !restore) { notifyUser("fileerror"); return false }
        return try {
            val data=Backup.encode(next).toByteArray()
            val out=file.startWrite()
            try { out.write(data); file.finishWrite(out) } catch (e:Exception) { file.failWrite(out); throw e }
            rows=next
            damaged=false
            true
        } catch (_:Exception) { notifyUser("fileerror"); false }
    }
    fun save(w: Water,log: Boolean): Boolean {
        if (!w.valid) { notifyUser("invalid"); return false }
        val next = listOf(w) + rows.filterNot { it.id==w.id && it.at==0L }
        if (!write(if (log) next+ w.copy(at=System.currentTimeMillis()) else next)) return false
        choose(w)
        if(log) completed()
        return true
    }
    fun completed() {
        val count=prefs.getInt("actions",0)+1
        val now=System.currentTimeMillis()
        prefs.edit().putInt("actions",count).apply()
        if(count<3 || now-prefs.getLong("lastReview",0)<90L*86400000) return
        prefs.edit().putInt("actions",0).putLong("lastReview",now).apply()
        val manager=ReviewManagerFactory.create(host)
        manager.requestReviewFlow().addOnSuccessListener(host) { manager.launchReviewFlow(host,it) }
    }
    private val client=BillingClient.newBuilder(host).setListener(this)
        .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
        .enableAutoServiceReconnection().build()
    private var connecting=false
    fun connect(restore: Boolean=false) {
        if(client.isReady) { query(restore); return }
        if(connecting) { if(restore) notifyUser("pending"); return }
        connecting=true
        client.startConnection(object : BillingClientStateListener {
            override fun onBillingSetupFinished(result: BillingResult) {
                connecting=false
                if(result.responseCode==OK) query(restore) else if(restore) notifyUser("storeerror")
            }
            override fun onBillingServiceDisconnected() { connecting=false }
        })
    }
    private fun query(restore: Boolean) {
        val type=BillingClient.ProductType.INAPP
        val item=QueryProductDetailsParams.Product.newBuilder().setProductId(sku).setProductType(type).build()
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(listOf(item)).build()) { result,data ->
            if(result.responseCode==OK) product=data.productDetailsList.firstOrNull { it.productId==sku }
        }
        client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(type).build()) { result,items ->
            if(result.responseCode==OK) process(items,restore,true) else if(restore) notifyUser("storeerror")
        }
    }
    private fun process(items: List<Purchase>,feedback: Boolean,full: Boolean) {
        val matching=items.filter { sku in it.products && it.packageName==host.packageName }
        val owned=matching.firstOrNull { it.purchaseState==Purchase.PurchaseState.PURCHASED }
        if(owned==null && matching.any { it.purchaseState==Purchase.PurchaseState.PENDING }) {
            if(feedback) notifyUser("pending")
            return
        }
        if(owned!=null || full) {
            pro=owned!=null
            prefs.edit().putBoolean("pro",pro).apply()
            if(feedback) notifyUser(if(pro) "forever" else "notfound")
        }
        if(owned!=null && !owned.isAcknowledged) {
            client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(owned.purchaseToken).build()) {
                if(it.responseCode!=OK) notifyUser("storeerror")
            }
        }
    }
    override fun onPurchasesUpdated(result: BillingResult, purchases: MutableList<Purchase>?) {
        busy=false
        when(result.responseCode) {
            OK -> process(purchases.orEmpty(),true,false)
            ITEM_ALREADY_OWNED -> connect(true)
            USER_CANCELED -> Unit
            else -> notifyUser("storeerror")
        }
    }
    fun buy() {
        if(busy || pro) return
        val details=product
        if(details==null || !client.isReady) { connect(); notifyUser("storeerror"); return }
        val params=BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(details).build()
        busy=true
        val result=client.launchBillingFlow(host,BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(params)).build())
        if(result.responseCode!=OK) {
            busy=false
            if(result.responseCode==ITEM_ALREADY_OWNED) connect(true) else notifyUser("storeerror")
        }
    }
    fun close() = client.endConnection()
}
