package com.laura.lathewise

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.*
import androidx.core.view.WindowCompat
import kotlinx.coroutines.flow.collect
import java.lang.ref.WeakReference
import org.json.JSONObject

val Graphite=Color(0xff14191c)
val Chalk=Color(0xffedf3f0)
val Mint=Color(0xff54dfca)
val Amber=Color(0xfff4b04a)
val Mono=FontFamily.Monospace
val Shape=RoundedCornerShape(9.dp)
val languages=linkedMapOf("zh" to "简体中文","zht" to "繁體中文","en" to "English","ja" to "日本語","ko" to "한국어",
    "de" to "Deutsch","fr" to "Français","es" to "Español","pt" to "Português","it" to "Italiano")
class Words(context: Context,language: String) {
    private val words=JSONObject(context.assets.open("words/$language.json").bufferedReader().use { it.readText() })
    operator fun invoke(key: String) = words.optString(key,key)
}
val LocalWords=staticCompositionLocalOf<Words> { error("Language missing") }
val LocalShop=staticCompositionLocalOf<WorkshopStore> { error("Workshop missing") }
val cs: ColorScheme @Composable get() = MaterialTheme.colorScheme

class MainActivity : ComponentActivity() {
    private val app get() = application as LathewiseApp
    override fun onResume() {
        super.onResume()
        app.play.activity=WeakReference(this)
        app.billing.resume()
    }
    override fun onDestroy() {
        app.release(this)
        super.onDestroy()
    }
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        app.openBilling()
        enableEdgeToEdge()
        val shop=app.workshop
        val paywall=intent.getStringExtra("start_screen")=="paywall"
        val demo=if(paywall && intent.getBooleanExtra("ui_tour",false)) intent.getStringExtra("demo_price") else null
        setContent {
            val lang=shop["language","zh"].takeIf { it in languages } ?: "zh"
            val words=remember(lang) { Words(this,lang) }
            val dark=isSystemInDarkTheme()
            val colors=if(dark) darkColorScheme(primary=Color(0xff34d1be),onPrimary=Color(0xff082822),
                background=Color(0xff101517),surface=Color(0xff1c2427),onSurface=Chalk,onBackground=Chalk,
                surfaceVariant=Color(0xff273633),onSurfaceVariant=Color(0xffbdcfc8),outlineVariant=Color(0xff40504b))
            else lightColorScheme(primary=Color(0xff006e61),onPrimary=Color.White,background=Color(0xfff7f9f5),
                surface=Color(0xfff7f9f5),onSurface=Color(0xff182d29),onBackground=Color(0xff182d29),
                surfaceVariant=Color(0xffe5ece5),onSurfaceVariant=Color(0xff51655e),outlineVariant=Color(0xffcbd8ce))
            MaterialTheme(colorScheme=colors) {
                CompositionLocalProvider(LocalWords provides words, LocalShop provides shop) {
                    Root(paywall,demo,dark)
                }
            }
        }
    }

    @Composable
    private fun Root(startPro: Boolean,demo: String?,dark: Boolean) {
        val words=LocalWords.current
        val repo=app.billing
        val pro by repo.isPro.collectAsState()
        val tabs=listOf("Profile","Threads","Tools","Jobs")
        var tab by rememberSaveable { mutableIntStateOf(0) }
        var page by rememberSaveable { mutableStateOf(if(startPro) "paywall" else "") }
        var returnPage by rememberSaveable { mutableStateOf("") }
        var privacyParent by rememberSaveable { mutableStateOf("") }
        val openPro={ returnPage=page; page="paywall" }
        val back={
            page=when(page) { "privacy" -> privacyParent; "paywall" -> returnPage; else -> "" }
        }
        BackHandler(page.isNotEmpty()) { back() }
        LaunchedEffect(words,repo) {
            repo.notices.collect {
                val key=when(it) {
                    Notice.UNLOCKED -> "Lathewise Pro is unlocked"
                    Notice.RESTORED -> "Pro restored. Welcome back!"
                    Notice.CANCELED -> "Purchase canceled"
                    Notice.WAITING -> "Waiting for payment confirmation…"
                    Notice.EMPTY -> "No purchase found for this Google Play account"
                    Notice.TIMEOUT -> "Restore timed out. Please retry."
                    Notice.FAILURE -> "Purchase failed. Please retry."
                    Notice.UNAVAILABLE -> "Google Play unavailable"
                }
                Toast.makeText(this@MainActivity,words(key),Toast.LENGTH_LONG).show()
                if(it in listOf(Notice.UNLOCKED,Notice.RESTORED) && page=="paywall") back()
            }
        }
        val home=page.isEmpty() && tab==0
        SideEffect {
            WindowCompat.getInsetsController(window,window.decorView).apply {
                isAppearanceLightStatusBars=!home && !dark
                isAppearanceLightNavigationBars=!dark
            }
        }
        Surface(modifier=Modifier.fillMaxSize(),color=cs.background) {
            Column(Modifier.windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal))) {
                Spacer(Modifier.fillMaxWidth().background(if(home) Graphite else cs.background).windowInsetsTopHeight(WindowInsets.statusBars))
                Box(Modifier.weight(1f)) {
                    when(page) {
                        "paywall" -> Paywall(repo,demo,back,{ privacyParent=page; page="privacy" })
                        "settings" -> Settings(this@MainActivity,pro,back,openPro,{ privacyParent=page; page="privacy" })
                        "privacy" -> Privacy(back)
                        "program" -> ProgramPage(back)
                        else -> when(tab) {
                            0 -> Workbench(pro,openPro,{ page="settings" },{ page="program" })
                            1 -> ThreadPage(pro,openPro)
                            2 -> ToolPage()
                            else -> JobsPage { tab=if(it=="Profile") 0 else 1 }
                        }
                    }
                }
                if(page.isEmpty()) NavigationBar(containerColor=cs.surface,tonalElevation=0.dp,windowInsets=WindowInsets(0,0,0,0)) {
                    tabs.forEachIndexed { i,key ->
                        NavigationBarItem(tab==i,{ tab=i },icon={ Glyph(i,if(tab==i) cs.primary else cs.onSurfaceVariant) },
                            label={ Text(words(key),maxLines=1,fontSize=12.sp) },
                            colors=NavigationBarItemDefaults.colors(indicatorColor=cs.primary.copy(alpha=0.12f)))
                    }
                }
                Spacer(Modifier.windowInsetsBottomHeight(WindowInsets.navigationBars))
            }
        }
    }
}

@Composable fun Heading(key: String) { Text(LocalWords.current(key),fontWeight=FontWeight.Bold,fontSize=19.sp) }
@Composable fun Bar(key: String,back: ()->Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min=56.dp).padding(horizontal=8.dp),verticalAlignment=Alignment.CenterVertically) {
        TextButton(onClick=back) { Text("←",fontSize=25.sp) }; Heading(key); Spacer(Modifier.weight(1f)); Brand(cs.primary)
        Spacer(Modifier.width(8.dp))
    }
}
@Composable fun Primary(label: String,action: ()->Unit,enabled: Boolean=true,busy: Boolean=false,arrow: Boolean=false) {
    Button(action,Modifier.fillMaxWidth().heightIn(min=53.dp),enabled=enabled,shape=Shape,
        colors=ButtonDefaults.buttonColors(disabledContainerColor=if(busy) cs.primary else cs.onSurface.copy(alpha=0.12f),
            disabledContentColor=if(busy) cs.onPrimary else cs.onSurface.copy(alpha=0.38f))) {
        Box(Modifier.fillMaxWidth(),contentAlignment=Alignment.Center) {
            Text(label,Modifier.padding(horizontal=if(arrow || busy) 18.dp else 0.dp),fontSize=18.sp,fontWeight=FontWeight.Bold)
            if(busy) CircularProgressIndicator(Modifier.align(Alignment.CenterEnd).size(18.dp),color=cs.onPrimary,strokeWidth=2.dp)
            else if(arrow) Text("→",Modifier.align(Alignment.CenterEnd),fontSize=21.sp)
        }
    }
}
@Composable fun Pick(label: String,items: List<String>,current: String,onPick: (String)->Unit) {
    var open by remember { mutableStateOf(false) }
    val t=LocalWords.current
    OutlinedButton({ open=true },Modifier.fillMaxWidth(),shape=Shape) {
        Text(t(label),Modifier.weight(1f)); Text(t(current)+"  ▾")
    }
    if(open) AlertDialog(onDismissRequest={open=false},title={Heading(label)},text={
        Column(Modifier.verticalScroll(rememberScrollState())) {
            items.forEach { TextButton({onPick(it);open=false},Modifier.fillMaxWidth()) { Text(t(it)) } }
        }
    },confirmButton={TextButton({open=false}) { Text(t("Close")) }})
}
@Composable fun Field(label: String,value: String,onChange: (String)->Unit) {
    OutlinedTextField(value,onChange,Modifier.fillMaxWidth(),singleLine=true,label={Text(LocalWords.current(label))})
}
fun Context.web(url: String) {
    runCatching { startActivity(Intent(Intent.ACTION_VIEW,Uri.parse(url))) }
}
