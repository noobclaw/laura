package com.noobclaw.groovelens

import android.Manifest
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.content.res.Resources
import android.net.Uri
import android.os.Bundle
import android.provider.Settings
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.LocalActivityResultRegistryOwner
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.lifecycle.lifecycleScope
import com.google.android.play.core.review.ReviewManagerFactory
import kotlinx.coroutines.*
import java.util.Locale
import kotlin.math.*

const val PRIVACY_URL = "https://256btc.com/privacy/groovelens/"
class MainActivity : ComponentActivity() {
    private val library by viewModels<Library>()
    private lateinit var gateway: PlayBilling
    private lateinit var billing: ProBillingRepository
    var active by mutableStateOf(false)
        private set
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        gateway = PlayBilling(this)
        val prefs = library.prefs
        billing = ProBillingRepository(gateway,lifecycleScope,prefs.getBoolean("pro",false)) { prefs.edit().putBoolean("pro",it).apply() }
        gateway.disconnected = { lifecycleScope.launch { delay(1000); if (active) { billing.refreshPrice(); billing.reconcile() } } }
        // Extras are honored only by the debug APK used in the emulator smoke test.
        val tour = BuildConfig.DEBUG && intent.getBooleanExtra("ui_tour",false)
        val demoPrice = if (tour) intent.getStringExtra("demo_price") else null
        setContent {
            var language by remember { mutableStateOf(prefs.getString("lang","").orEmpty()) }
            val base = LocalConfiguration.current
            val localized = remember(language,base,tour) {
                val requested = if (language.isBlank()) base.locales[0] else Locale.forLanguageTag(language)
                val locale = when {
                    tour -> Locale.SIMPLIFIED_CHINESE
                    requested.language == "zh" -> if (requested.script == "Hant" || requested.country in listOf("TW","HK","MO")) {
                        Locale.forLanguageTag("zh-Hant")
                    } else {
                        Locale.SIMPLIFIED_CHINESE
                    }
                    requested.language == "pt" -> Locale.forLanguageTag("pt-BR")
                    else -> Locale.forLanguageTag(requested.language)
                }
                val cfg = Configuration(base)
                cfg.setLocale(locale)
                val configContext = createConfigurationContext(cfg)
                object : ContextWrapper(this@MainActivity) {
                    override fun getResources(): Resources = configContext.resources
                }
            }
            CompositionLocalProvider(
                LocalContext provides localized,
                LocalConfiguration provides localized.resources.configuration,
                LocalActivityResultRegistryOwner provides this@MainActivity,
                LocalOnBackPressedDispatcherOwner provides this@MainActivity
            ) {
                MaterialTheme(colorScheme = darkColorScheme(primary = lavender,background = midnight,surface = panel)) {
                    Studio(this,library,billing,tour,demoPrice,
                        tour && intent.getStringExtra("start_screen") == "paywall",language) {
                        language = it; prefs.edit().putString("lang",it).apply()
                    }
                }
            }
        }
    }
    override fun onResume() {
        super.onResume(); active = true
        billing.reconcile(); billing.refreshPrice()
    }
    override fun onPause() { active = false; library.stopRecording(); super.onPause() }
    override fun onDestroy() { gateway.close(); super.onDestroy() }
    fun rate() {
        val manager = ReviewManagerFactory.create(this)
        manager.requestReviewFlow().addOnCompleteListener {
            if (it.isSuccessful) manager.launchReviewFlow(this,it.result) else library.message = R.string.try_again
        }
    }
    fun open(uri: String) {
        runCatching { startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(uri))) }.onFailure { library.message = R.string.try_again }
    }
}

@Composable private fun Studio(activity: MainActivity,lib: Library,billing: ProBillingRepository,tour: Boolean,demoPrice: String?,
    startPro: Boolean,language: String,onLanguage: (String) -> Unit) {
    val store by billing.state.collectAsState()
    var tab by rememberSaveable { mutableIntStateOf(0) }
    var page by rememberSaveable { mutableStateOf(if (startPro) "paywall" else "") }
    var previous by rememberSaveable { mutableStateOf("") }
    var dialog by rememberSaveable { mutableStateOf("") }
    var kit by rememberSaveable { mutableStateOf(false) }
    var fill by rememberSaveable { mutableIntStateOf(-1) }
    var micAction by rememberSaveable { mutableStateOf("") }
    var mirror by remember { mutableStateOf(lib.prefs.getBoolean("mirror",false)) }
    var skin by remember { mutableIntStateOf(lib.prefs.getInt("skin",0)) }
    fun paywall() { previous = page; page = "paywall" }
    fun back() { page = if (page == "paywall") previous else if (page == "cal") "settings" else "" }
    val name = label(R.string.recording)
    fun capture() { if (!lib.import(null,name,store.pro)) paywall() }
    fun granted() {
        when (micAction) { "record" -> capture(); "kit" -> { kit = true; fill = -1; page = "stage" } }
    }
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { if (it) granted() else dialog = "denied" }
    fun microphone(action: String) {
        micAction = action
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) granted()
        else permission.launch(Manifest.permission.RECORD_AUDIO)
    }
    val pick = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null && !lib.import(uri,name,store.pro)) paywall()
    }
    fun beginImport(index: Int) {
        if (lib.processing || lib.loading) return
        if (!store.pro && lib.songs.size > 3) { paywall(); return }
        if (index == 2) microphone("record") else pick.launch(arrayOf(if (index == 0) "audio/*" else "video/*"))
    }
    BackHandler(page.isNotEmpty() || tab != 0) { if (page.isNotEmpty()) back() else tab = 0 }
    DisposableEffect(page,activity) {
        val window = activity.window
        val original = window.attributes.preferredDisplayModeId
        val stage = page == "stage"
        if (stage) {
            @Suppress("DEPRECATION")
            val display = activity.windowManager.defaultDisplay
            val current = display.mode
            val fastest = display.supportedModes.filter { it.physicalWidth == current.physicalWidth &&
                it.physicalHeight == current.physicalHeight && it.refreshRate <= 121f }.maxByOrNull { it.refreshRate }
            if (fastest != null) window.attributes = window.attributes.apply { preferredDisplayModeId = fastest.modeId }
        }
        onDispose { if (stage) window.attributes = window.attributes.apply { preferredDisplayModeId = original } }
    }
    val activeSkin = if (store.pro || level(lib.profile.xp) >= listOf(1,5,10,15)[skin]) skin else 0
    Column(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(midnight,Color(0xFF120A2E)))).safeDrawingPadding()) {
        when (page) {
            "paywall" -> Paywall(store,demoPrice,::back,{ billing.buy() },{ billing.reconcile(true) },
                { billing.refreshPrice() },{ dialog = "privacy" },{ activity.open("https://play.google.com/about/play-terms/") })
            "settings" -> SettingsPage(language,onLanguage,mirror,{ mirror = it; lib.prefs.edit().putBoolean("mirror",it).apply() },
                { page = "cal" },{ activity.rate() },{ dialog = "privacy" },::paywall,::back)
            "cal" -> Calibration(lib.prefs,activity.active,::back)
            "stage" -> GameScreen(lib,kit,fill,mirror,activeSkin,store.pro,activity.active,::paywall,::back)
            "songs" -> {
                Top(label(R.string.my_library),::back)
                Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp),verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    lib.songs.forEach { song -> SongRow(lib,song,false) { lib.selected = song.id; page = "" } }
                }
            }
            else -> {
                Box(Modifier.weight(1f)) {
                    when (tab) {
                        0 -> Home(lib,tour,mirror,activeSkin,activity.active,store.pro,{ page = "settings" },{ page = "songs" },::beginImport,
                            { mode -> when (mode) {
                                0 -> { kit = false; fill = -1; page = "stage" }
                                1 -> if (store.pro) microphone("kit") else paywall()
                                else -> tab = 1
                            } })
                        1 -> ChartPage(lib,store.pro,activity.active,::paywall)
                        2 -> FillsPage(lib,store.pro,::paywall) { song,bar ->
                            lib.selected = song.id; kit = false; fill = bar; page = "stage"
                        }
                        3 -> Growth(lib,activeSkin,store.pro,::paywall) { skin = it; lib.prefs.edit().putInt("skin",it).apply() }
                    }
                }
                Row(Modifier.fillMaxWidth().background(Color(0xFF100C20)).padding(top = 5.dp,bottom = 4.dp)) {
                    val tabs = listOf(R.string.library,R.string.chart,R.string.fills,R.string.growth)
                    tabs.forEachIndexed { i,res ->
                        Column(Modifier.weight(1f).clickable { tab = i }.heightIn(min = 52.dp),horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center) {
                            Box(Modifier.background(if (tab == i) panelLight else Color.Transparent,RoundedCornerShape(20.dp)).padding(horizontal = 15.dp)) {
                                Txt(listOf("Ⅲ","♫","⠿","⌁")[i],19,if (tab == i) lavender else muted,true)
                            }
                            Txt(label(res),12,if (tab == i) lavender else muted)
                        }
                    }
                }
            }
        }
    }
    if (lib.message != 0 || dialog.isNotEmpty()) {
        val denied = dialog == "denied"
        val privacy = dialog == "privacy"
        fun dismiss() { dialog = ""; lib.message = 0 }
        AlertDialog(onDismissRequest = ::dismiss,title = { Txt(label(if (privacy) R.string.privacy else if (denied) R.string.microphone else R.string.app_name),20,bold = true) },
            text = { Txt(label(if (denied) R.string.denied else if (privacy) R.string.policy_text else lib.message)) },
            confirmButton = { TextButton(onClick = ::dismiss) { Txt(label(R.string.ok)) } },
            dismissButton = { if (denied || privacy) TextButton(onClick = {
                if (denied) activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,Uri.parse("package:${activity.packageName}")))
                if (privacy) activity.open(PRIVACY_URL)
                dismiss()
            }) { Txt(if (denied) label(R.string.open_settings) else "256btc.com ↗",14,lavender) } })
    }
}

@Composable fun Top(title: String,back: () -> Unit) {
    Row(Modifier.fillMaxWidth().padding(horizontal = 14.dp,vertical = 4.dp),verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        val desc = label(R.string.back)
        Box(Modifier.size(48.dp).semantics { contentDescription = desc }.clickable(onClick = back),contentAlignment = Alignment.Center) {
            Box(Modifier.size(34.dp).glass(24),contentAlignment = Alignment.Center) { Txt("‹",24) }
        }
        Txt(title,18,bold = true)
    }
}
@Composable fun SongRow(lib: Library,song: Song,tour: Boolean,click: () -> Unit) {
    val best = lib.prefs.getInt("best_${song.id}",if (tour) 964 else -1)
    Row(Modifier.fillMaxWidth().glass().clickable(onClick = click).padding(10.dp),
        verticalAlignment = Alignment.CenterVertically,horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Cover(Modifier.size(54.dp))
        Column(Modifier.weight(1f)) {
            Txt(if (song.id == "demo") label(R.string.demo) else song.title,19,bold = true)
            val sec = song.chart.duration.toInt()
            Txt("${song.chart.bpm.roundToInt()} BPM  ·  ${sec/60}:%02d".format(sec%60),12,muted,mono = true)
        }
        if (best >= 0) {
            Txt(grade(best/1000.0),20,neon[1],true)
            Txt("${best/10.0}%",13,bold = true)
        } else Txt("♫",20,lavender)
    }
}
@Composable private fun Home(lib: Library,tour: Boolean,mirror: Boolean,skin: Int,active: Boolean,pro: Boolean,
    settings: () -> Unit,all: () -> Unit,beginImport: (Int) -> Unit,mode: (Int) -> Unit) {
    val chart = lib.song.chart
    val previewStart = if (lib.song.id == "demo") 60.0/124*13.4 else 0.0
    val clock = remember(chart) { mutableDoubleStateOf(previewStart) }
    LaunchedEffect(chart,active,tour) {
        if (active && !tour) {
            var start = -1L
            while (true) withFrameNanos { if (start < 0) start = it; clock.doubleValue = (previewStart+(it-start)/1e9)%chart.duration }
        }
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 15.dp,vertical = 8.dp),
        verticalArrangement = Arrangement.spacedBy(13.dp)) {
        Row(Modifier.fillMaxWidth().heightIn(min = 50.dp),verticalAlignment = Alignment.CenterVertically,horizontalArrangement = Arrangement.spacedBy(7.dp)) {
            Logo(); Box(Modifier.weight(1f)) { Txt("Groovelens",25,bold = true) }
            Box(Modifier.glass(24).clickable(onClick = settings).padding(horizontal = 9.dp,vertical = 5.dp)) {
                Txt("LV ${if (tour) 12 else level(lib.profile.xp)}  │ 🔥 ${if (tour) 7 else lib.profile.streak} ${label(R.string.day)}",12,lavender,true,true)
            }
            val desc = label(R.string.settings)
            Box(Modifier.semantics { contentDescription = desc }.clickable(onClick = settings).padding(3.dp)) { Txt("⚙",18,muted) }
        }
        Column(Modifier.fillMaxWidth().glass(20,Color(0xFF1B1331)).padding(9.dp),verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(Modifier.padding(5.dp),verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.weight(1f)) { Txt(label(R.string.stage),21,bold = true) }
                Box(Modifier.glass(14,panelLight).padding(horizontal = 10.dp,vertical = 3.dp)) { Txt("• ${chart.bpm.roundToInt()} BPM",11,lavender,true,true) }
            }
            Highway(chart,{ clock.doubleValue },mirror,skin,Modifier.fillMaxWidth().aspectRatio(2.14f).clickable { mode(0) })
            val bar by remember(chart) { derivedStateOf { chart.tick(clock.doubleValue)/48 } }
            Staff(chart,bar,1,{ chart.tick(clock.doubleValue) },Modifier.fillMaxWidth().height(50.dp).clickable { mode(2) })
            Row(Modifier.fillMaxWidth().glass(13,midnight).padding(3.dp)) {
                listOf(R.string.tap,R.string.kit,R.string.chart).forEachIndexed { i,res ->
                    Box(Modifier.weight(1f).heightIn(min = 48.dp).clip(RoundedCornerShape(10.dp))
                        .background(if (i == 0) Color(0xFF403158) else Color.Transparent).clickable { mode(i) },contentAlignment = Alignment.Center) { Txt(label(res),14,bold = i == 0) }
                }
            }
        }
        Heading(label(R.string.offline_import),if (pro) "Pro" else "${label(R.string.free)}  ${if (tour) 2 else (4-lib.songs.size).coerceAtLeast(0)}/3")
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            listOf(R.string.import_audio,R.string.video,R.string.microphone).forEachIndexed { i,res ->
                Column(Modifier.weight(1f).glass().clickable { beginImport(i) }.heightIn(min = 76.dp).padding(3.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,verticalArrangement = Arrangement.Center) {
                    Glyph(i, listOf(lavender,neon[2],Color(0xFFFF99DC))[i],Modifier.size(25.dp))
                    Spacer(Modifier.height(7.dp)); Txt(label(res),14,bold = true)
                }
            }
        }
        if (lib.processing) CardBox {
            Txt(label(if (lib.recording) R.string.recording else R.string.processing))
            if (lib.recording) Action(label(R.string.stop_recording)) { lib.stopRecording() }
            else LinearProgressIndicator(progress = { lib.progress },modifier = Modifier.fillMaxWidth())
        }
        Heading(label(R.string.my_library),label(R.string.view_all)+"  ›",all)
        SongRow(lib,lib.song,tour) { all() }
        Heading(label(R.string.daily))
        val goals = listOf(600,50,900)
        val values = lib.profile.quests()
        listOf(label(R.string.practice_minutes,10),label(R.string.combo_goal,50),label(R.string.section_goal,90)).forEachIndexed { i,title ->
            Row(Modifier.fillMaxWidth().glass().padding(12.dp),verticalAlignment = Alignment.CenterVertically,horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Box(Modifier.size(39.dp).glass(12,panelLight),contentAlignment = Alignment.Center) { Txt(listOf("♩","◎","☆")[i],22,lavender) }
                Column(Modifier.weight(1f),verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    val value = if (tour && i == 0) 360 else min(goals[i],values[i])
                    val units = listOf(60,1,10)[i]
                    HeadingSmall(title,"${value/units}/${goals[i]/units}")
                    LinearProgressIndicator(progress = { value.toFloat()/goals[i] },modifier = Modifier.fillMaxWidth().height(4.dp),color = lavender,trackColor = edge)
                }
            }
        }
    }
}
@Composable fun HeadingSmall(title: String,tail: String) {
    Row(verticalAlignment = Alignment.CenterVertically) { Box(Modifier.weight(1f)) { Txt(title,15,bold = true) }; Txt(tail,12,lavender) }
}
