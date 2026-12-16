package com.laura.reefledger

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.text.input.*
import androidx.compose.ui.window.Dialog
import kotlinx.coroutines.launch

val navy = Color(0xFF081421)
val lagoon = Color(0xFF0F2236)
val teal = Color(0xFF14B8A6)
val aqua = Color(0xFF3EE3CD)
val coral = Color(0xFFFB7185)
val gold = Color(0xFFFBBF24)
val purple = Color(0xFFB69BFF)
val blue = Color(0xFF69BAFF)
val muted = Color(0xFFA0B6C9)
val stroke = Color(0xFF21394E)
val round = RoundedCornerShape(20.dp)
val tabs = listOf("tanks","log","trends")
val tabIcons = listOf(Icons.Default.Water, Icons.Default.MenuBook, Icons.Default.ShowChart)
val colors = listOf(aqua,blue,purple,gold,coral)

@Composable
fun Panel(body: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth().clip(round).background(lagoon).border(1.dp,stroke,round).padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp), content = body)
}

@Composable
fun MainActivity.Title(text: String, end: @Composable RowScope.() -> Unit = {}) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(text, Modifier.weight(1f), fontWeight = FontWeight.ExtraBold, fontSize = 32.sp)
        TextButton({ showPro = true }, colors = ButtonDefaults.textButtonColors(
            containerColor = gold.copy(alpha = .12f), contentColor = gold
        )) {
            Icon(Icons.Default.Settings, tr("language"), Modifier.size(18.dp))
            Spacer(Modifier.width(6.dp))
            Text("Pro", fontWeight = FontWeight.Bold)
        }
        end()
    }
}
@Composable
fun Action(text: String, color: Color = teal, onClick: () -> Unit) {
    Button(onClick, Modifier.fillMaxWidth().heightIn(min = 52.dp), shape = RoundedCornerShape(15.dp),
        colors = ButtonDefaults.buttonColors(containerColor = color, contentColor = navy)) {
        Text(text, fontSize = 17.sp, fontWeight = FontWeight.Bold)
    }
}
@Composable
fun MainActivity.Confirm(title: String, body: String, dismiss: () -> Unit, confirm: () -> Unit) {
    AlertDialog(onDismissRequest = dismiss, title = { Text(title) },
        text = { Text(body, Modifier.verticalScroll(rememberScrollState())) },
        confirmButton = { TextButton(onClick = confirm) { Text(tr(if (title == tr("deleteAll") || title == tr("clear") || title.startsWith(tr("delete"))) "delete" else "save")) } },
        dismissButton = { TextButton(onClick = dismiss) { Text(tr("cancel")) } })
}

@Composable
fun Field(label: String, value: String, decimal: Boolean = false, secret: Boolean = false, update: (String) -> Unit) {
    OutlinedTextField(value, update, Modifier.fillMaxWidth(), singleLine = true,
        label = { Text(label) }, shape = RoundedCornerShape(12.dp),
        keyboardOptions = KeyboardOptions(keyboardType = when {
            secret -> KeyboardType.Password
            decimal -> KeyboardType.Decimal
            else -> KeyboardType.Text
        }), visualTransformation = if (secret) PasswordVisualTransformation() else VisualTransformation.None)
}

@Composable
fun Chips(options: List<String>, selected: (Int) -> Boolean, click: (Int) -> Unit) {
    Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(7.dp)) {
        options.forEachIndexed { i, s ->
            FilterChip(selected(i), { click(i) }, label = { Text(s) },
                colors = FilterChipDefaults.filterChipColors(selectedContainerColor = teal.copy(.2f), selectedLabelColor = aqua))
        }
    }
}

@Composable
fun ReefApp(host: MainActivity) = with(host) {
    MaterialTheme(colorScheme = darkColorScheme(primary = aqua, background = navy, surface = lagoon,
        onSurface = Color.White, outline = stroke, onSurfaceVariant = muted)) {
        val log = remember { LogState() }
        key(language) {
            Scaffold(containerColor = navy, bottomBar = {
                NavigationBar(containerColor = Color(0xFF0A1929)) {
                    tabs.forEachIndexed { i, key ->
                        NavigationBarItem(tab == i, { tab = i }, icon = { Icon(tabIcons[i], null) },
                            label = { Text(tr(key), fontSize = 11.sp) },
                            colors = NavigationBarItemDefaults.colors(selectedIconColor = aqua, selectedTextColor = aqua,
                                indicatorColor = navy, unselectedIconColor = muted, unselectedTextColor = muted))
                    }
                }
            }) { pad ->
                Box(Modifier.fillMaxSize().padding(pad).imePadding(), contentAlignment = Alignment.TopCenter) {
                    key(tab) {
                        Column(Modifier.widthIn(max = 680.dp).fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
                            verticalArrangement = Arrangement.spacedBy(14.dp)) {
                            if (failed) {
                                Title(tr(tabs[tab]))
                                Text(tr("error"), color = coral)
                                Action(tr("restore")) { transfer("restore") }
                            } else when (tab) {
                                0 -> Tanks()
                                1 -> Log(log)
                                2 -> Trends()
                            }
                        }
                    }
                    if (busy) LinearProgressIndicator(Modifier.fillMaxWidth())
                }
            }
            preview?.let { candidate ->
                val format = if (previewEncrypted) "✓ SHA-256 · AES-256-GCM" else "CSV"
                Confirm(tr("restore"), format + "\n\n" + candidate.tanks.joinToString("\n") { t ->
                    t.name + " · " + candidate.entries.count { it.tank == t.id } + " " + tr("log")
                } + "\n\n" + tr("replace"), { preview = null }) {
                    if (store.pro) save(candidate) { log.clear(); preview = null; tab = 0 }
                    else { preview = null; showPro = true }
                }
            }
            if (passwordAction.isNotEmpty()) {
                var pass by remember { mutableStateOf("") }
                AlertDialog(onDismissRequest = { passwordAction = "" }, title = { Text(tr(passwordAction)) },
                    text = { Field(tr("pass"), pass, secret = true) { pass = it } },
                    confirmButton = { TextButton({ password(pass) }, enabled = pass.codePointCount(0,pass.length) >= 8) { Text(tr(passwordAction)) } },
                    dismissButton = { TextButton({ passwordAction = "" }) { Text(tr("cancel")) } })
            }
        }
        if (showPro) ProSheet()
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MainActivity.ProSheet() {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val scope = rememberCoroutineScope()
    ModalBottomSheet(
        onDismissRequest = { showPro = false },
        sheetState = sheetState,
        containerColor = navy,
        contentColor = Color.White,
        dragHandle = null
    ) {
        Box(Modifier.fillMaxWidth()) {
            BottomSheetDefaults.DragHandle(Modifier.align(Alignment.Center))
            IconButton({
                scope.launch {
                    sheetState.hide()
                    if (!sheetState.isVisible) showPro = false
                }
            }, Modifier.align(Alignment.CenterEnd)) {
                Icon(Icons.Default.Close, "Close", tint = gold)
            }
        }
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)) {
            key(language) { Pro() }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun MainActivity.Tanks() {
    var edit by remember { mutableStateOf<Tank?>(null) }
    var clear by remember { mutableStateOf(false) }
    val create = { if (canAdd(book.tanks.size, store.pro)) edit = Tank() else showPro = true }
    Title(tr("tanks")) {
        FilledIconButton(create) { Icon(Icons.Default.Add, tr("add")) }
    }
    if (book.tanks.isEmpty() && !busy) Action(tr("add"), onClick = create)
    book.tanks.forEachIndexed { index,t ->
        Column(Modifier.fillMaxWidth().clip(round).background(lagoon).border(1.dp, stroke,round).clickable { edit = t }) {
            Box(Modifier.fillMaxWidth().aspectRatio(3.4f)) {
                Image(painterResource(if (index % 2 == 0) R.drawable.reef0 else R.drawable.reef1), null,
                    Modifier.matchParentSize(), contentScale = ContentScale.Crop)
                Box(Modifier.matchParentSize().background(Brush.verticalGradient(listOf(Color.Transparent, navy.copy(.94f)))))
                Row(Modifier.align(Alignment.BottomStart).padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(t.name, Modifier.weight(1f), fontSize = 21.sp, fontWeight = FontWeight.Bold, maxLines = 2)
                    if (book.entries.any { it.tank == t.id && it.sample }) Text(tr("sample"), color = gold, fontSize = 11.sp)
                    Icon(Icons.Default.ChevronRight, tr("edit"))
                }
            }
            Column(Modifier.padding(horizontal = 14.dp, vertical = 10.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                val salinity = book.latest(t.id, "salt")
                val values = listOf(fmt(t.display("volume", t.volume)) + " " + t.unit("volume") + " · " + t.unit("temp"),
                    if (salinity == null) t.unit("salt") else if (t.useSG) fmt(sg(salinity)) + " SG / " + fmt(salinity) + " ppt"
                    else fmt(salinity) + " ppt / " + fmt(sg(salinity)) + " SG") + t.hardware
                val symbols = listOf(Icons.Default.ViewInAr, Icons.Default.WaterDrop, Icons.Default.WbSunny,
                    Icons.Default.FilterAlt, Icons.Default.Sync, Icons.Default.Science)
                (listOf("volume","salt") + gear).chunked(2).forEachIndexed { i, keys ->
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        keys.forEachIndexed { j, k ->
                            Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically) {
                                Icon(symbols[i*2+j],null,Modifier.size(18.dp),tint = aqua)
                                Column(Modifier.padding(start = 7.dp)) {
                                    Text(tr(k), color = muted, fontSize = 12.sp, lineHeight = 15.sp)
                                    Text(values[i*2+j].ifBlank { "—" }, fontSize = 13.sp, lineHeight = 16.sp, fontWeight = FontWeight.SemiBold)
                                }
                            }
                        }
                    }
                }
                HorizontalDivider(color = stroke)
                FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                    parameters.slice(2..6).forEachIndexed { i,k ->
                        val color = colors[i]
                        Row(Modifier.clip(round).background(color.copy(.09f)).border(1.dp,color.copy(.24f),round).padding(9.dp,4.dp)) {
                            Text("$k ",color = color,fontSize = 13.sp)
                            Text(book.latest(t.id,k)?.let { fmt(it) + if (i == 0) " dKH" else "" } ?: "—",fontSize = 13.sp)
                        }
                    }
                }
            }
        }
    }
    if (book.entries.any { it.sample }) TextButton({ clear = true }) { Text(tr("clear")) }
    if (clear) Confirm(tr("clear"), tr("delete")+"?", { clear = false }) {
        save(book.copy(entries = book.entries.filterNot { it.sample })) { clear = false }
    }
    edit?.let { Editor(it) { edit = null } }
}

@Composable
fun MainActivity.Editor(initial: Tank, close: () -> Unit) {
    var t by remember { mutableStateOf(initial) }
    var volume by remember { mutableStateOf(if (t.volume > 0) fmt(t.display("volume",t.volume)) else "") }
    var dirty by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf(false) }
    val existing = book.tanks.any { it.id == t.id }
    fun updated() = if (dirty) t.copy(volume = t.canonical("volume", number(volume))) else t
    Dialog(onDismissRequest = close) {
        Column(Modifier.clip(round).background(lagoon).verticalScroll(rememberScrollState()).padding(16.dp)) {
            Text(tr(if (existing) "edit" else "add"),fontSize = 22.sp,fontWeight = FontWeight.Bold)
            Field(tr("name"),t.name) { t = t.copy(name = it) }
            Field(tr("volume")+" · "+t.unit("volume"), volume, true) { volume = it; dirty = true }
            Chips(listOf("gal","L","SG","ppt","°F","°C"), { when (it) {
                0 -> t.gal; 1 -> !t.gal; 2 -> t.useSG; 3 -> !t.useSG; 4 -> t.fahrenheit; else -> !t.fahrenheit
            } }) { i ->
                if (i < 2) {
                    runCatching {
                        t = (if (volume.isBlank()) t.copy(volume = 0.0) else updated()).copy(gal = i == 0)
                        volume = if (t.volume > 0) fmt(t.display("volume",t.volume)) else ""
                        dirty = false
                    }.onFailure { toast("invalid") }
                } else if (i < 4) t = t.copy(useSG = i == 2)
                else t = t.copy(fahrenheit = i == 4)
            }
            gear.forEachIndexed { i, key -> Field(tr(key), t.hardware[i]) { value ->
                t = t.copy(hardware = t.hardware.toMutableList().apply { set(i, value) })
            } }
            Spacer(Modifier.height(12.dp))
            Action(tr("save")) {
                runCatching { book.put(updated().copy(name = t.name.trim()), store.pro) }
                    .onSuccess { save(it, close) }.onFailure { toast("invalid") }
            }
            Row {
                TextButton(close) { Text(tr("cancel")) }
                if (existing) TextButton({ deleting = true }) { Text(tr("delete"), color = coral) }
            }
        }
    }
    if (deleting) Confirm(tr("deleteAll"), t.name, { deleting = false }) { save(book.remove(t.id),close) }
}

@Composable
fun MainActivity.Pro() {
    Box(Modifier.fillMaxWidth().aspectRatio(1.5f)) {
        Image(painterResource(R.drawable.reef2),null, Modifier.matchParentSize(), contentScale = ContentScale.FillBounds)
        Row(Modifier.align(Alignment.BottomCenter)) {
            Text("ReefLedger ",fontSize = 29.sp,fontWeight = FontWeight.ExtraBold)
            Text("Pro",color = gold,fontSize = 29.sp,fontWeight = FontWeight.ExtraBold)
        }
    }
    Column(Modifier.fillMaxWidth(),horizontalAlignment = Alignment.CenterHorizontally) {
        Text(tr("zero"),color = muted)
        Text(if (store.pro) "✓ Pro" else store.price,fontSize = 40.sp,fontWeight = FontWeight.ExtraBold)
        Text(tr("once"),color = gold)
    }
    Panel {
        listOf("features","tanks","log","offline","batch","csvOut","csvIn","backup").forEachIndexed { i,k ->
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(tr(k), Modifier.weight(1.7f),fontSize = 14.sp)
                Text(when (i) { 0 -> tr("free"); 1 -> "2"; 2,3 -> "✓"; else -> "—" },Modifier.weight(.8f),color = muted)
                Text(when (i) { 0 -> "Pro"; 1 -> tr("unlimited"); else -> "✓" },Modifier.weight(1f),color = gold)
            }
            if (i < 7) HorizontalDivider(color = stroke)
        }
    }
    if (!store.pro) Action(tr("unlock"), gold) { store.connect("buy") }
    TextButton({ store.connect("restore") },Modifier.fillMaxWidth()) { Text(tr("purchases"),color = gold) }
    Text(tr("language"))
    Chips(languages.values.toList(), { languages.keys.elementAt(it) == language }) { selectLanguage(languages.keys.elementAt(it)) }
    TextButton({
        runCatching { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://256btc.com/privacy/reefledger/#$language"))) }
            .onFailure { toast("error") }
    }) { Text(tr("privacy")+" ↗") }
}
