package com.laura.rootpass

import android.content.SharedPreferences
import android.content.res.Configuration
import android.os.Bundle
import android.os.SystemClock
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*
import androidx.core.view.WindowCompat
import com.laura.rootpass.billing.*
import com.laura.rootpass.core.Lengths
import kotlinx.coroutines.*
import java.util.Locale

class Workshop(private val prefs: SharedPreferences) {
    private val values = mutableStateMapOf<String, String>().apply {
        prefs.all.forEach { (key, value) -> if (value is String) put(key, value) }
    }
    fun get(key: String, default: String = "") = values[key] ?: default
    fun put(key: String, value: String) { values[key] = value; prefs.edit().putString(key, value).apply() }
    fun clear(key: String) { values.remove(key); prefs.edit().remove(key).apply() }
    fun has(key: String) = key in values
    fun number(key: String, default: Double) = get(key).toDoubleOrNull() ?: default
    val precision get() = get("precision", "64").toInt()
    val metric get() = get("metric") == "1"
    fun length(n: Double) = if (metric) Lengths.mm(n) else Lengths.format(n, precision)
}

class MainActivity : ComponentActivity() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private lateinit var gateway: PlayBillingGateway
    private lateinit var billing: ProBillingRepository
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val prefs = getSharedPreferences("workshop", MODE_PRIVATE)
        val store = Workshop(prefs)
        gateway = PlayBillingGateway(this)
        billing = ProBillingRepository(gateway, object : Entitlement {
            override var unlocked: Boolean
                get() = prefs.getBoolean("pro", false)
                set(value) { prefs.edit().putBoolean("pro", value).apply() }
        }, scope, SystemClock::elapsedRealtime)
        val tour = intent.getBooleanExtra("ui_tour", false)
        val demoPrice = if (tour) intent.getStringExtra("demo_price") else null
        val startPro = tour && intent.getStringExtra("start_screen") == "paywall"
        setContent {
            val deviceLocale = resources.configuration.locales[0]
            val language = store.get("language", if (tour) "zh" else deviceLocale.toLanguageTag())
            val context = remember(language, resources.configuration) {
                val locale = Locale.forLanguageTag(when (language) { "zht" -> "zh-Hant"; "zh" -> "zh-Hans"; else -> language })
                createConfigurationContext(Configuration(resources.configuration).apply { setLocale(locale) })
            }
            CompositionLocalProvider(LocalContext provides context) {
                RootApp(this, store, billing, startPro, demoPrice)
            }
        }
    }
    override fun onResume() { super.onResume(); billing.resume() }
    override fun onDestroy() { scope.cancel(); gateway.close(); super.onDestroy() }
}

@Composable
private fun RootApp(activity: MainActivity, w: Workshop, repo: ProBillingRepository, startPro: Boolean, demo: String?) {
    val b by repo.state.collectAsState()
    val dark = isSystemInDarkTheme()
    var screen by rememberSaveable { mutableStateOf(if (startPro) "paywall" else "") }
    var returnTo by rememberSaveable { mutableStateOf("") }
    var policyBack by rememberSaveable { mutableStateOf("") }
    var tab by rememberSaveable { mutableIntStateOf(0) }
    fun pro() { returnTo = screen; screen = "paywall" }
    fun back() { screen = when (screen) { "privacy" -> policyBack; "paywall" -> returnTo; else -> "" } }
    BackHandler(screen.isNotEmpty()) { back() }
    val palette = if (dark) darkColorScheme(primary = Sky, background = Color(0xFF101417), surface = Color(0xFF20262B),
        onSurfaceVariant = Color(0xFFB9C6CF), outlineVariant = Color(0xFF414C54)) else lightColorScheme(
        primary = Blue, background = Color(0xFFEEF1F3), surface = Color.White, onBackground = Ink,
        onSurface = Ink, onSurfaceVariant = Color(0xFF505E66), outlineVariant = Color(0xFFD3DADF))
    SideEffect {
        WindowCompat.getInsetsController(activity.window, activity.window.decorView).apply {
            isAppearanceLightStatusBars = !dark && screen != "paywall"
            isAppearanceLightNavigationBars = !dark
        }
    }
    MaterialTheme(colorScheme = palette) {
        CompositionLocalProvider(LocalContentColor provides palette.onBackground, LocalGlove provides (b.pro && w.get("glove") == "1")) {
            Column(Modifier.fillMaxSize().background(if (screen == "paywall") Ink else palette.background)
                .windowInsetsPadding(WindowInsets.statusBars).background(palette.background)
                .navigationBarsPadding().imePadding()) {
                when (screen) {
                    "paywall" -> Paywall(b, demo, repo, { back() }, { policyBack = screen; screen = "privacy" }, activity)
                    "privacy" -> Privacy(activity) { back() }
                    "settings" -> Settings(activity, w, b.pro, { back() }, { pro() }, { policyBack = screen; screen = "privacy" })
                    else -> {
                        Row(Modifier.fillMaxWidth().heightIn(min = 60.dp).padding(horizontal = 16.dp),
                            verticalAlignment = Alignment.CenterVertically) {
                            Mark("logo", 32.dp, Blue)
                            Spacer(Modifier.width(8.dp))
                            Text("Rootpass", fontSize = 30.sp, fontWeight = FontWeight.Black)
                            Spacer(Modifier.width(12.dp))
                            Text("管匠", color = palette.onSurfaceVariant, fontWeight = FontWeight.Bold)
                            Spacer(Modifier.weight(1f))
                            IconButton(onClick = { screen = "settings" }, modifier = Modifier.size(target())) {
                                Mark("gear", 24.dp, palette.onSurface, t(R.string.settings))
                            }
                        }
                        Box(Modifier.weight(1f)) {
                            when (tab) {
                                0 -> Workbench(w, b.pro, { tab = 1 }, { pro() }, { tab = 3 })
                                1 -> Templates(activity, w, b.pro) { pro() }
                                2 -> PipeTable(w, b.pro) { pro() }
                                3 -> Jobs(activity, w, b.pro) { pro() }
                            }
                        }
                        NavigationBar(containerColor = palette.surface, windowInsets = WindowInsets(0, 0, 0, 0)) {
                            listOf(R.string.calc, R.string.templates, R.string.data, R.string.jobs).forEachIndexed { i, label ->
                                NavigationBarItem(selected = tab == i, onClick = { tab = i }, icon = {
                                    Mark(listOf("calc", "pdf", "book", "case")[i], 20.dp, LocalContentColor.current)
                                }, label = { Text(t(label)) }, colors = NavigationBarItemDefaults.colors(
                                    indicatorColor = Color(0xFFDEEEF8), selectedIconColor = Blue))
                            }
                        }
                    }
                }
            }
            b.notice?.let {
                val msg = when (it) {
                    Notice.UNLOCKED -> R.string.unlocked
                    Notice.RESTORED -> R.string.restored
                    Notice.CANCELED -> R.string.canceled
                    Notice.PENDING -> R.string.pending
                    Notice.EMPTY -> R.string.empty_restore
                    Notice.ERROR -> R.string.failed
                    Notice.TIMEOUT -> R.string.timeout
                }
                AlertDialog(onDismissRequest = repo::dismiss, text = { Text(t(msg)) }, confirmButton = {
                    TextButton(onClick = repo::dismiss) { Text(t(R.string.done)) }
                })
            }
        }
    }
}
