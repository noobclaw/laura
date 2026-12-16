package com.laura.reefledger

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.graphics.*
import android.graphics.pdf.PdfDocument
import android.net.Uri
import android.os.Bundle
import android.util.AtomicFile
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.*
import androidx.core.content.FileProvider
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.*
import kotlinx.serialization.encodeToString
import java.io.File
import java.text.SimpleDateFormat
import java.util.Locale

val languages = linkedMapOf("en" to "English", "zh-Hans" to "简体中文", "es" to "Español", "de" to "Deutsch",
    "fr" to "Français", "ja" to "日本語", "ko" to "한국어", "pt" to "Português", "it" to "Italiano", "zh-Hant" to "繁體中文")
fun fmt(n: Double) = String.format(Locale.US, "%.4f", n).trimEnd('0').trimEnd('.')
fun date(time: Long, pattern: String = "MMM d, yyyy HH:mm"): String =
    SimpleDateFormat(pattern, Locale.getDefault()).format(java.util.Date(time))

class MainActivity : ComponentActivity() {
    private val disk by lazy { AtomicFile(File(noBackupFilesDir, "ledger.json")) }
    private val settings by lazy { getSharedPreferences("settings", 0) }
    var language by mutableStateOf("en")
    var book by mutableStateOf(Ledger(emptyList()))
    var tab by mutableIntStateOf(0)
    var showPro by mutableStateOf(false)
    var busy by mutableStateOf(true)
    var failed by mutableStateOf(false)
    var previewEncrypted by mutableStateOf(false)
    var preview by mutableStateOf<Ledger?>(null)
    var passwordAction by mutableStateOf("")
    private var input: Uri? = null
    lateinit var store: Store
    private var local: Context? = null
    private val openCsv = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) loadPreview(uri, null)
    }
    private val openJson = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) { input = uri; passwordAction = "restore" }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        selectLanguage(settings.getString("locale", null) ?: when (Locale.getDefault().language) {
            "zh" -> if (Locale.getDefault().country in listOf("TW","HK","MO")) "zh-Hant" else "zh-Hans"
            else -> Locale.getDefault().language.takeIf { it in languages } ?: "en"
        })
        store = Store(this, ::toast)
        setContent { ReefApp(this) }
        lifecycleScope.launch {
            try {
                book = withContext(Dispatchers.IO) {
                    if (disk.baseFile.exists() || File(disk.baseFile.path + ".bak").exists())
                        codec.decodeFromString<Ledger>(disk.readFully().decodeToString(throwOnInvalidSequence = true)).checked()
                    else Ledger.seed(System.currentTimeMillis()).also { persist(it) }
                }
            } catch (_: Exception) { failed = true }
            finally { busy = false }
        }
    }
    override fun onResume() {
        super.onResume()
        store.connect()
    }
    override fun onDestroy() {
        store.close()
        super.onDestroy()
    }

    fun selectLanguage(tag: String) {
        val config = android.content.res.Configuration(resources.configuration)
        config.setLocale(Locale.forLanguageTag(tag))
        local = createConfigurationContext(config)
        language = tag
        settings.edit().putString("locale", tag).apply()
    }
    @android.annotation.SuppressLint("DiscouragedApi")
    fun tr(key: String): String {
        val res = local!!.resources
        val id = res.getIdentifier("rl_" + key.lowercase(), "string", packageName)
        return if (id == 0) key else res.getString(id)
    }
    fun toast(key: String) = Toast.makeText(this, tr(key), Toast.LENGTH_LONG).show()
    private fun persist(next: Ledger) {
        val out = disk.startWrite()
        try {
            out.write(codec.encodeToString(next.checked()).toByteArray())
            disk.finishWrite(out)
        } catch (e: Exception) { disk.failWrite(out); throw e }
    }
    private fun task(block: suspend () -> Unit) {
        if (busy) return
        busy = true
        lifecycleScope.launch {
            try {
                block()
            } catch (e: CancellationException) {
                throw e
            } catch (_: Exception) {
                toast("error")
            } finally {
                busy = false
            }
        }
    }
    fun save(next: Ledger, done: () -> Unit = {}) = task {
        withContext(Dispatchers.IO) { persist(next) }
        book = next
        failed = false
        done()
        toast("saved")
    }
    fun transfer(action: String, tank: Tank? = null) {
        if (action != "pdf" && !store.pro) { showPro = true; return }
        when (action) {
            "csvIn" -> openCsv.launch(arrayOf("*/*"))
            "restore" -> openJson.launch(arrayOf("*/*"))
            "backup" -> passwordAction = action
            "csvOut" -> share("csv","text/csv") { it.writeText(Csv.export(book)) }
            "pdf" -> share("pdf", "application/pdf") { pdf(it, requireNotNull(tank)) }
        }
    }
    fun password(pass: String) {
        if (!store.pro) return
        if (passwordAction == "backup") share("json","application/json") { it.writeText(Backup.export(book, pass)) }
        else input?.let { loadPreview(it, pass) }
        passwordAction = ""
        input = null
    }
    private fun loadPreview(uri: Uri, pass: String?) = task {
        if (!store.pro) return@task
        previewEncrypted = pass != null
        preview = withContext(Dispatchers.IO) {
            val text = requireNotNull(contentResolver.openInputStream(uri)).bufferedReader().use { reader ->
                val buf = CharArray(8192)
                buildString {
                    while (true) {
                        val n = reader.read(buf)
                        if (n < 0) break
                        require(length + n <= 32 * 1024 * 1024)
                        append(buf, 0, n)
                    }
                }
            }
            if (pass == null) Csv.preview(text) else Backup.preview(text, pass)
        }
    }
    private fun share(ext: String, mime: String, writer: (File) -> Unit) = task {
        val file = withContext(Dispatchers.IO) {
            val dir = File(cacheDir,"sheets").apply { mkdirs() }
            dir.listFiles()?.filter { it.lastModified() < System.currentTimeMillis()-DAY }?.forEach { it.delete() }
            File(dir, "ReefLedger-" + System.currentTimeMillis() + "." + ext).also(writer)
        }
        val uri = FileProvider.getUriForFile(this, "$packageName.sheets", file)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = mime
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri(file.name, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(Intent.createChooser(intent, "ReefLedger"))
    }
    fun summary(t: Tank): List<String> = buildList {
        add(t.name)
        add(tr("volume") + "  " + fmt(t.display("volume", t.volume)) + " " + t.unit("volume"))
        gear.forEachIndexed { i,k -> add(tr(k) + "  " + t.hardware[i].ifBlank { "—" }) }
        parameters.forEach { k ->
            val e = book.entries.asReversed().filter { it.tank == t.id && k in it.values }.maxByOrNull { it.time }
            val value = e?.let { fmt(t.display(k, it.values.getValue(k))) + " " + t.unit(k) + "    " + date(it.time) +
                if (it.sample) " · " + tr("sample") else "" } ?: "—"
            add(tr(k) + "  " + value)
        }
        book.entries.filter { it.tank == t.id && it.kind != "tests" }.sortedByDescending { it.time }.take(5).forEach {
            add(date(it.time) + "   " + tr(it.kind) + " " + (it.values["%"]?.let { n -> fmt(n)+"%" } ?: "") +
                " " + it.note + if (it.sample) " · " + tr("sample") else "")
        }
    }
    private fun pdf(file: File, tank: Tank) {
        val doc = PdfDocument()
        try {
            val page = doc.startPage(PdfDocument.PageInfo.Builder(595,842,1).create())
            try {
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.rgb(8,20,33); textSize = 26f }
                page.canvas.drawText("ReefLedger",36f,54f,paint)
                paint.textSize = 14f
                summary(tank).forEachIndexed { i, line ->
                    paint.color = if (i == 0) Color.rgb(8,115,110) else Color.rgb(8,20,33)
                    val clipped = android.text.TextUtils.ellipsize(line, android.text.TextPaint(paint), 520f, android.text.TextUtils.TruncateAt.END)
                    page.canvas.drawText(clipped.toString(),36f,94f + i*36f,paint)
                }
            } finally { doc.finishPage(page) }
            file.outputStream().use { doc.writeTo(it) }
        } finally { doc.close() }
    }
}
