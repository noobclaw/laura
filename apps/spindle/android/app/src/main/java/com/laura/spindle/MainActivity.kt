package com.laura.spindle

import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.content.res.Resources
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Typeface
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import androidx.core.view.WindowCompat
import com.google.android.play.core.review.ReviewManagerFactory
import java.io.File
import java.util.Locale
import kotlinx.coroutines.*

val languages = linkedMapOf("zh" to "简体中文", "zht" to "繁體中文", "en" to "English", "ja" to "日本語",
    "ko" to "한국어", "de" to "Deutsch", "fr" to "Français", "es" to "Español", "pt" to "Português", "it" to "Italiano")
private val Words = staticCompositionLocalOf<Resources> { error("Missing resources") }
@Composable fun tr(id: Int) = Words.current.getString(id)
@Composable fun sourceName(source: Source) = if (source.id == DEMO) tr(R.string.demo) else source.name
@Composable fun noticeText(key: String) = when(key) {
    "pending" -> tr(R.string.pending)
    "restored" -> tr(R.string.restored)
    "no_purchase" -> tr(R.string.no_purchase)
    "store_error" -> tr(R.string.store_error)
    "auth_error" -> tr(R.string.auth_error)
    "download_error" -> tr(R.string.download_error)
    "storage_error" -> tr(R.string.storage_error)
    "play_error" -> tr(R.string.play_error)
    else -> tr(R.string.source_error)
}

class MainActivity : ComponentActivity() {
    val app get() = application as SpindleApp
    private val tour get() = BuildConfig.DEBUG && intent.getBooleanExtra("ui_tour", false)
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            val prefs = remember { getSharedPreferences("settings", MODE_PRIVATE) }
            var lang by remember { mutableStateOf(if (tour) "zh" else prefs.getString("language", "").orEmpty()) }
            val resources = remember(lang, androidx.compose.ui.platform.LocalConfiguration.current) {
                val config = Configuration(this.resources.configuration)
                if (lang.isNotEmpty()) config.setLocale(Locale.forLanguageTag(if (lang == "zht") "zh-TW" else lang))
                createConfigurationContext(config).resources
            }
            val dark = isSystemInDarkTheme()
            val scheme = if (dark) darkColorScheme(primary=Color(0xFFD9CF4A), onPrimary=Ink,
                background=Color(0xFF121315), surface=Color(0xFF1C1E21), onSurface=Paper, onBackground=Paper,
                onSurfaceVariant=Color(0xFFBEBEB5), outlineVariant=Color(0xFF43443F), secondary=Color(0xFFE86A4A))
            else lightColorScheme(primary=Brass,onPrimary=Color.White,background=Paper,onBackground=Ink,
                surface=Color.White,onSurface=Ink,onSurfaceVariant=Color(0xFF5E615D),outlineVariant=Hairline,secondary=Signal)
            SideEffect {
                WindowCompat.getInsetsController(window,window.decorView).apply {
                    isAppearanceLightStatusBars = !dark
                    isAppearanceLightNavigationBars = !dark
                }
            }
            CompositionLocalProvider(Words provides resources) {
                MaterialTheme(colorScheme=scheme) {
                    SpindleScreen(this, tour && intent.getStringExtra("start_screen") == "paywall",
                        if (tour) intent.getStringExtra("demo_price") else null, lang) {
                        lang = it
                        prefs.edit().putString("language", it).apply()
                    }
                }
            }
        }
    }
    override fun onResume() {
        super.onResume()
        if (!tour) app.scope.launch { app.billing.refresh() }
    }
    fun review() {
        val manager = ReviewManagerFactory.create(this)
        manager.requestReviewFlow().addOnCompleteListener {
            if (it.isSuccessful && !isFinishing) manager.launchReviewFlow(this, it.result)
            else app.library.notice.value = "store_error"
        }
    }
    fun share(song: Song) {
        val sources = app.library.shelf.value.sources
        fun safe(value: String): String {
            val hosts = sources.filter { !it.folder && it.id != DEMO }.mapNotNull { android.net.Uri.parse(it.location).host }
            return value.takeUnless { v -> hosts.any { v.contains(it,true) } || v.contains("://") ||
                '/' in v || '\\' in v || Regex("""\b(?:\d{1,3}\.){3}\d{1,3}\b""").containsMatchIn(v) }.orEmpty().take(38)
        }
        val dir = File(cacheDir,"share").apply { mkdirs() }
        val file = File(dir,"spindle-card.jpg")
        val bitmap = Bitmap.createBitmap(960,600,Bitmap.Config.ARGB_8888)
        val c = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        c.drawColor(android.graphics.Color.rgb(241,239,232))
        paint.color = android.graphics.Color.rgb(27,28,30)
        c.drawCircle(802f,297f,220f,paint)
        for (i in 1..19) {
            paint.style = Paint.Style.STROKE; paint.strokeWidth = 1.8f; paint.color = android.graphics.Color.DKGRAY
            c.drawCircle(802f,297f,70+i*7f,paint)
        }
        paint.style = Paint.Style.FILL; paint.color = android.graphics.Color.rgb(194,80,47)
        c.drawCircle(802f,297f,65f,paint)
        paint.color = android.graphics.Color.rgb(27,28,30)
        paint.typeface = Typeface.create("sans-serif-condensed",Typeface.BOLD)
        paint.textSize = 88f; c.drawText("SPINDLE",40f,115f,paint)
        c.save(); c.clipRect(40f,145f,575f,560f)
        for ((i,text) in listOf(safe(song.title),safe(song.artist),safe(song.album)).withIndex()) {
            paint.textSize = if (i == 0) 58f else 34f
            if (paint.measureText(text)>528) paint.textSize *= 528/paint.measureText(text)
            c.drawText(text,40f,365f+i*60,paint)
        }
        c.restore()
        file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.JPEG,94,it) }
        bitmap.recycle()
        val uri = FileProvider.getUriForFile(this,"$packageName.cards",file)
        startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("image/jpeg")
            .putExtra(Intent.EXTRA_STREAM,uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),null))
    }
}

@Composable
fun Action(icon: ImageVector, label: String, click: () -> Unit) {
    IconButton(onClick=click) { Icon(icon,label,Modifier.size(22.dp)) }
}
@Composable
fun Heading(text: String) = Text(text,fontSize=21.sp,fontWeight=FontWeight.Black,lineHeight=26.sp)
@Composable
fun Caption(text: String, mono: Boolean = false) = Text(text,color=MaterialTheme.colorScheme.onSurfaceVariant,
    fontSize=12.sp,lineHeight=16.sp,fontFamily=if(mono) FontFamily.Monospace else FontFamily.Default,
    maxLines=2,overflow=TextOverflow.Ellipsis)
@Composable
fun Panel(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    val shape = RoundedCornerShape(13.dp)
    Column(modifier.clip(shape).background(MaterialTheme.colorScheme.surface)
        .border(1.dp,MaterialTheme.colorScheme.outlineVariant,shape).padding(14.dp),content=content)
}
@Composable
fun Rule() = HorizontalDivider(color=MaterialTheme.colorScheme.outlineVariant)

@Composable
private fun SpindleScreen(activity: MainActivity, startPro: Boolean, tourPrice: String?, language: String, setLanguage: (String)->Unit) {
    val app = activity.app
    val lib = app.library
    val shelf by lib.shelf.collectAsState()
    val librarySongs = shelf.songs
    var index by remember { mutableStateOf(LibraryIndex(Demo.shelf.songs)) }
    LaunchedEffect(librarySongs) {
        index = withContext(Dispatchers.Default) { LibraryIndex(librarySongs) }
    }
    val deck by app.transport.state.collectAsState()
    var history by rememberSaveable { mutableStateOf(if(startPro) listOf("home","paywall") else listOf("home")) }
    val screen = history.last()
    val go: (String)->Unit = { if (history.last() != it) history = history + it }
    val back: ()->Unit = { if(history.size>1) history = history.dropLast(1) else history=listOf("home") }
    var keyAlbum by rememberSaveable { mutableStateOf("") }
    var keyArtist by rememberSaveable { mutableStateOf("") }
    var artist by rememberSaveable { mutableStateOf("") }
    var listId by rememberSaveable { mutableStateOf(FAVORITES) }
    val openAlbum: (List<Song>)->Unit = { tracks ->
        tracks.firstOrNull()?.let { keyAlbum=it.albumKey.first; keyArtist=it.albumKey.second; go("album") }
    }
    val selected = shelf.lists.firstOrNull { it.id==listId }
    val message by lib.notice.collectAsState()
    val snackbar = remember { SnackbarHostState() }
    val notice = if(message.isBlank()) "" else noticeText(message)
    LaunchedEffect(message) { if(message.isNotEmpty()) { snackbar.showSnackbar(notice); lib.notice.value="" } }
    BackHandler(history.size>1 || screen!="home", onBack=back)
    val main = screen in listOf("home","search","lists")
    val chrome = main || screen in listOf("album","artist","collection","albums")
    val titles = mapOf("paywall" to R.string.store,"settings" to R.string.settings,"sources" to R.string.sources,
        "privacy" to R.string.privacy,"player" to R.string.now_playing,"offline" to R.string.offline,"albums" to R.string.albums)
    val pageTitle = titles[screen]?.let { tr(it) } ?: when(screen) {
        "album" -> index.albums[keyAlbum to keyArtist]?.firstOrNull()?.album.orEmpty()
        "artist" -> artist
        "collection" -> selected?.name ?: tr(R.string.favorites)
        else -> ""
    }
    Column(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).safeDrawingPadding()) {
        Row(Modifier.fillMaxWidth().heightIn(min=56.dp).padding(horizontal=10.dp),verticalAlignment=Alignment.CenterVertically) {
            if(main) {
                Wordmark("SPINDLE",MaterialTheme.colorScheme.onBackground,Modifier.padding(start=6.dp).size(133.dp,33.dp))
                Spacer(Modifier.weight(1f))
                Action(Icons.Outlined.Storage,tr(R.string.sources)) { go("sources") }
                Action(Icons.Outlined.Share,tr(R.string.share)) { activity.share(deck.song) }
                Action(Icons.Outlined.Settings,tr(R.string.settings)) { go("settings") }
            } else {
                Action(Icons.Outlined.ArrowBack,tr(R.string.close),back)
                Text(pageTitle,Modifier.weight(1f),fontWeight=FontWeight.Bold,fontSize=18.sp,maxLines=1,overflow=TextOverflow.Ellipsis)
                if(screen=="paywall") Caption("Google Play",true)
            }
        }
        Box(Modifier.padding(horizontal=16.dp)) { Rule() }
        Box(Modifier.fillMaxWidth().weight(1f)) {
            when(screen) {
                "home","albums" -> ShelfPage(app,shelf,index,deck,screen=="albums",openAlbum,go)
                "search" -> SearchPage(app,index,openAlbum,{ artist=it; go("artist") },go)
                "lists" -> PlaylistsPage(app,shelf,{listId=it;go("collection")},go)
                "album","artist","collection" -> {
                    val songs = when(screen) {
                        "album" -> index.albums[keyAlbum to keyArtist].orEmpty()
                        "artist" -> index.artists[artist].orEmpty()
                        else -> {
                            val byId = remember(shelf.songs) { shelf.songs.associateBy { it.id } }
                            (selected?.songs ?: shelf.favorites).mapNotNull(byId::get)
                        }
                    }
                    CollectionPage(app,songs,go,if(screen=="collection") listId else null,back)
                }
                "settings","privacy","offline" -> SettingsPage(activity,screen,language,setLanguage,go)
                "sources" -> SourcesPage(app,shelf,go)
                "paywall" -> Paywall(activity,tourPrice,go)
                "player" -> PlayerPage(app,deck,go)
            }
            SnackbarHost(snackbar,Modifier.align(Alignment.BottomCenter))
        }
        if(chrome) {
            MiniPlayer(app,deck) { go("player") }
            Rule()
            Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceAround) {
                listOf(Triple("home",Icons.Outlined.Album,R.string.shelf), Triple("search",Icons.Outlined.Search,R.string.search),
                    Triple("lists",Icons.Outlined.QueueMusic,R.string.playlists)).forEach { (route,icon,label) ->
                    val active = history.first()==route
                    val tint = if(active) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant
                    Column(Modifier.weight(1f).clickable { history=listOf(route) }.padding(vertical=6.dp),
                        horizontalAlignment=Alignment.CenterHorizontally) {
                        Box(Modifier.clip(CircleShape).background(if(active) tint.copy(alpha=.15f) else Color.Transparent)
                            .padding(horizontal=14.dp,vertical=2.dp)) { Icon(icon,null,Modifier.size(20.dp),tint=tint) }
                        Text(tr(label),fontSize=12.sp,color=tint,fontWeight=FontWeight.SemiBold)
                    }
                }
            }
        }
    }
}
