package com.laura.kilnkeep

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.widget.Toast
import androidx.compose.runtime.*
import com.android.billingclient.api.*
import com.android.billingclient.api.BillingClient.BillingResponseCode.*
import java.util.Locale

const val sku = "com.laura.kilnkeep.pro_unlock"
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
    private val prefs = host.getSharedPreferences("kilnkeep",Context.MODE_PRIVATE)
    var lang by mutableStateOf(prefs.getString("lang",null) ?: initialLanguage())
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
    fun settings(language: String = lang) {
        lang=language
        prefs.edit().putString("lang",lang).apply()
    }
    fun openLink(url: String) {
        runCatching { host.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(url))) }.onFailure { notifyUser("fileerror") }
    }
    fun privacy() = openLink("https://256btc.com/privacy/kilnkeep/?lang=$lang")


    val vault = Vault(host.noBackupFilesDir)
    var damaged by mutableStateOf(false)
    var rows by mutableStateOf(try {
        vault.load()
    } catch (_: Exception) {
        damaged = true
        emptyList<Record>()
    })
        private set
    var page by mutableStateOf("pieces")
    var pay by mutableStateOf(false)
    var editing by mutableStateOf<Record?>(null)
    var recipeID by mutableStateOf("")
    var draft by mutableStateOf<Record?>(null)
    var working by mutableStateOf(false)
    val pieces get() = rows.filter { it.kind == "piece" }
    val recipes get() = rows.filter { it.kind == "recipe" }
    val recipe: Record get() {
        val selected = draft ?: recipes.find { it.id == recipeID } ?: recipes.firstOrNull()
        if (selected != null) return selected
        val keys = listOf("syenite","borate","silica","kaolin","rutile","iron","cobalt")
        return blue.copy(materials=blue.materials.mapIndexed { n,m -> m.copy(name=t(keys[n])) })
    }
    val gallery get() = pieces.ifEmpty {
        examples.map { row ->
            val item = row.copy(name=t(row.art))
            when (item.art) {
                "mug" -> item.copy(base=t("celadon"),dip=t("oat"))
                "vase" -> item.copy(clay=t("stoneware"),base=t("honey"))
                "pot" -> item.copy(base=t("satin"))
                else -> item
            }
        }
    }
    fun premium(action: () -> Unit) {
        if (pro) action() else pay = true
    }
    fun edit(row: Record) {
        if (row.kind == "log" && !pro || row.kind == "piece" && pieces.size >= 12 &&
            !pro && pieces.none { it.id == row.id }) pay = true
        else editing = row
    }
    fun save(row: Record) {
        if (!row.valid) { notifyUser("invalid"); return }
        if (!pro && (row.kind != "piece" || pieces.size >= 12 && pieces.none { it.id == row.id })) {
            pay = true
            return
        }
        if (write(listOf(row) + rows.filterNot { it.id == row.id })) {
            if (row.kind == "recipe") { draft=null; recipeID = row.id }
            editing = null
        }
    }
    fun write(next: List<Record>, replace: Boolean = false): Boolean {
        if (damaged && !replace) { notifyUser("fileerror"); return false }
        return try {
            vault.commit(next)
            for (hash in rows.hashes() - next.hashes()) vault.photo(hash).delete()
            rows = next
            damaged = false
            true
        } catch (_: Exception) { notifyUser("fileerror"); false }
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
