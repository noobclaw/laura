package com.noobclaw.accord

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.SystemClock
import android.view.WindowManager
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import com.google.android.play.core.review.ReviewManagerFactory
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import java.util.Locale
import kotlinx.serialization.encodeToString

class MainActivity : FragmentActivity() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private lateinit var billing: ProBillingRepository
    private val prefs by lazy { getSharedPreferences("device", MODE_PRIVATE) }
    private var locked by mutableStateOf(false)
    private var lockEnabled by mutableStateOf(false)
    private var authMessage by mutableStateOf("")
    private var promptActive = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        billing = ProBillingRepository(PlayBillingGateway(this), scope, prefs.getBoolean("pro", false),
            { prefs.edit().putBoolean("pro", it).apply() }, SystemClock::elapsedRealtime)
        lockEnabled = prefs.getBoolean("lock", false)
        locked = lockEnabled
        if (lockEnabled) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        val notebook = Notebook(this)
        val lexicon = Lexicon(this)
        val tour = BuildConfig.DEBUG && intent.getBooleanExtra("ui_tour", false)
        val demo = if (tour) intent.getStringExtra("demo_price") else null
        setContent {
            val state by billing.ui.collectAsState()
            val code = notebook.book.language.ifEmpty {
                val locale = Locale.getDefault()
                if (tour) "zh" else if (locale.language == "zh" &&
                    (locale.script == "Hant" || locale.country in listOf("TW","HK","MO"))) "zht" else locale.language
            }
            val words = remember(code) { lexicon.translator(code) }
            CompositionLocalProvider(LocalWords provides words) {
                AtelierTheme(state.pro && notebook.book.noir) {
                    if (locked) {
                        Box(Modifier.fillMaxSize().background(paper).safeDrawingPadding(), contentAlignment = Alignment.Center) {
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Heading(tr("Accord is locked"))
                                Action(tr("Unlock"), { authenticate(words, false) })
                                Small(authMessage)
                            }
                        }
                    } else AtelierApp(notebook, billing, state, demo, tour && intent.getStringExtra("start_screen") == "paywall",
                        lockEnabled, { authenticate(words, true) }, ::review, ::openTerms)
                }
            }
        }
    }
    override fun onResume() { super.onResume(); billing.resume() }
    override fun onStop() { if (lockEnabled) locked = true; super.onStop() }
    override fun onDestroy() { billing.close(); scope.cancel(); super.onDestroy() }

    private fun authenticate(words: (String) -> String, toggle: Boolean) {
        if (promptActive) return
        if (BiometricManager.from(this).canAuthenticate() != BiometricManager.BIOMETRIC_SUCCESS) {
            authMessage = words("Set up biometrics in device settings")
            android.widget.Toast.makeText(this, authMessage, android.widget.Toast.LENGTH_LONG).show()
            return
        }
        val prompt = BiometricPrompt(this, ContextCompat.getMainExecutor(this),
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    promptActive = false
                    if (toggle) {
                        lockEnabled = !lockEnabled
                        prefs.edit().putBoolean("lock", lockEnabled).apply()
                        if (lockEnabled) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    authMessage = ""
                    locked = false
                }
                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    promptActive = false; authMessage = errString.toString()
                }
            })
        promptActive = true
        prompt.authenticate(BiometricPrompt.PromptInfo.Builder().setTitle(words("App Lock"))
            .setNegativeButtonText(words("Cancel")).build())
    }
    private fun review() {
        val manager = ReviewManagerFactory.create(this)
        manager.requestReviewFlow().addOnSuccessListener { if (!isFinishing) manager.launchReviewFlow(this,it) }
    }
    private fun openTerms() {
        val link = Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/intl/en_us/about/play-terms/"))
        runCatching { startActivity(link) }
    }
}

@Composable private fun AtelierApp(lab: Notebook, billing: ProBillingRepository, store: StoreState,
    demo: String?, showPaywall: Boolean, lock: Boolean, toggleLock: () -> Unit, review: () -> Unit, terms: () -> Unit) {
    var route by rememberSaveable { mutableStateOf(if (showPaywall) "Bench/Shop" else "Bench") }
    val page = route.substringAfterLast('/')
    val tab = route.substringBefore('/')
    val tabs = listOf("Bench","Shelf","Maturation diary","Materials")
    fun go(name: String) { route += "/" + name }
    fun back() { route = if ('/' in route) route.substringBeforeLast('/') else "Bench" }
    fun gated(name: String) { go(if (store.pro) name else "Shop") }
    BackHandler(route != "Bench") { back() }
    var lineIndex by rememberSaveable { mutableIntStateOf(-1) }
    var unit by rememberSaveable { mutableIntStateOf(0) }
    var scaleOpen by rememberSaveable { mutableStateOf(false) }
    var scaledSheet by rememberSaveable { mutableStateOf<String?>(null) }
    val icons = listOf(Icons.Outlined.Science, Icons.Outlined.LibraryBooks, Icons.Outlined.HourglassEmpty, Icons.Outlined.Inventory2)
    val book = lab.book
    val f = lab.formula
    val mix = remember(f,book) { FormulaEngine.mix(f.lines,book) }
    Scaffold(containerColor = paper, contentColor = textInk, contentWindowInsets = WindowInsets.safeDrawing,
        bottomBar = {
            if (page in tabs) Column(Modifier.background(card)) {
                if (page == "Bench") Row(Modifier.fillMaxWidth().background(paper).padding(horizontal = 16.dp, vertical = 10.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Action("＋  " + tr("Add material"), { lineIndex = -1; go("Edit line") }, Modifier.weight(0.9f), card, textInk)
                    Action(tr("Open weighing sheet") + "  →", { scaledSheet = null; go("Weigh") }, Modifier.weight(1.5f), enabled = f.lines.isNotEmpty())
                }
                Rule()
                NavigationBar(containerColor = card, tonalElevation = 0.dp) {
                    tabs.forEachIndexed { i, name ->
                        NavigationBarItem(selected = tab == name, onClick = { route = name },
                            icon = { Icon(icons[i],null,Modifier.size(21.dp)) },
                            label = { Text(tr(name),fontSize = 11.sp, lineHeight = 13.sp) },
                            colors = NavigationBarItemDefaults.colors(indicatorColor = kraft, selectedIconColor = ink,
                                selectedTextColor = textInk, unselectedTextColor = muted, unselectedIconColor = muted))
                    }
                }
            }
        }) { pads ->
        Column(Modifier.fillMaxSize().padding(pads).padding(horizontal = 16.dp)) {
            Row(Modifier.fillMaxWidth().heightIn(min = 45.dp), verticalAlignment = Alignment.CenterVertically) {
                if (page !in tabs) IconButton(onClick = { back() }, modifier = Modifier.size(38.dp)) {
                    Icon(Icons.Outlined.ArrowBack,tr("Back"))
                }
                if (page == "Bench") Text("Λ  Accord", fontFamily = serif, fontSize = 23.sp, color = textInk)
                else Heading(tr(page))
                Spacer(Modifier.weight(1f))
                if (page in tabs) {
                    Surface(onClick = { go("Settings") }, color = MaterialTheme.colorScheme.surfaceVariant,
                        shape = RoundedCornerShape(20.dp)) {
                        Text("● " + tr(if (page == "Bench") "Offline atelier" else "Settings"),
                            Modifier.padding(horizontal = 10.dp, vertical = 4.dp),fontSize = 11.sp)
                    }
                } else Text("Λ",fontWeight = FontWeight.Bold,fontSize = 22.sp)
            }
            Rule()
            when (page) {
                "Bench" -> Bench(lab,mix,unit,{unit=it},{scaleOpen=true},{lineIndex=it;go("Edit line")})
                "Shop" -> Paywall(store,demo,billing,{ go("Privacy policy") },terms)
                "Edit line" -> LineEditor(lab,lineIndex,unit,store.pro,{ go("Shop") },{ back() })
                "Weigh" -> {
                    val lines = remember(f, scaledSheet) { scaledSheet?.let { json.decodeFromString<List<Line>>(it) } ?: f.lines }
                    Weigh(lab,lines,store.pro,{back()},review)
                }
                "Shelf" -> Shelf(lab,store.pro,{route="Bench"},{go("Shop")},{gated("Import, export and backup")})
                "Materials" -> Library(lab)
                "Maturation diary" -> Diary(lab,store.pro,{go("Shop")})
                "Import, export and backup" -> if (store.pro) TransferScreen(lab) else Paywall(store,demo,billing,{go("Privacy policy")},terms)
                "Settings" -> Settings(lab,store.pro,lock,toggleLock,review,{go(it)})
                "Privacy policy" -> Privacy()
            }
        }
    }
    if (scaleOpen) ScaleDialog(f, { scaleOpen = false }) { lines ->
        scaledSheet = json.encodeToString(lines)
        scaleOpen = false
        go("Weigh")
    }
}
