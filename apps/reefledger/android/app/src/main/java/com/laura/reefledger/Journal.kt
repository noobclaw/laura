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

import android.app.DatePickerDialog
import android.app.TimePickerDialog
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.PathEffect
import java.util.Calendar
import kotlin.math.abs

class LogState {
    var selected by mutableStateOf(emptySet<String>())
    var mode by mutableIntStateOf(0)
    var at by mutableStateOf<Long?>(null)
    val fields = mutableStateMapOf<String, String>()
    fun clear() { fields.clear(); at = null; selected = emptySet() }
}

@Composable
fun MainActivity.Log(state: LogState) {
    var pending by remember { mutableStateOf<Session?>(null) }
    val current = book.tanks.filter { it.id in state.selected }.ifEmpty { book.tanks.take(1) }
    val kind = modes[state.mode]
    fun commit(result: Session) = save(result.next) { pending = null; state.clear() }
    Title(tr("log"))
    if (current.isEmpty()) { Action(tr("add")) { tab = 0 }; return }
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(tr("session") + " · " + current.size, Modifier.weight(1f), fontWeight = FontWeight.Bold)
        TextButton({
            val c = Calendar.getInstance().apply { timeInMillis = state.at ?: System.currentTimeMillis() }
            DatePickerDialog(this@Log, { _, y, m, d ->
                TimePickerDialog(this@Log, { _, h, min ->
                    c.set(y,m,d,h,min,0)
                    state.at = c.timeInMillis
                }, c.get(Calendar.HOUR_OF_DAY), c.get(Calendar.MINUTE), true).show()
            }, c.get(Calendar.YEAR), c.get(Calendar.MONTH), c.get(Calendar.DAY_OF_MONTH)).show()
        }) { Text(date(state.at ?: System.currentTimeMillis(),"MMM d · HH:mm") + " ▾") }
    }
    Chips(book.tanks.map { it.name }, { book.tanks[it] in current }) { i ->
        val id = book.tanks[i].id
        val ids = current.map { it.id }.toSet()
        state.selected = when {
            !store.pro -> setOf(id)
            id !in ids -> ids + id
            ids.size > 1 -> ids - id
            else -> ids
        }
    }
    if (!store.pro) TextButton({ showPro = true }) { Text(tr("batch")+" · Pro", color = gold) }
    Chips(modes.map { tr(it) }, { state.mode == it }) { state.mode = it }
    val keys = when (state.mode) { 0 -> parameters; 1 -> listOf("%"); else -> emptyList() }
    fun field(t: Tank, k: String) = listOf(t.id, kind,k,t.unit(k)).joinToString("/")
    Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        current.forEach { t ->
            Column(Modifier.width(if (current.size == 1) 320.dp else 265.dp)) {
                Panel {
                    Text(t.name, fontWeight = FontWeight.Bold,color = aqua)
                    keys.forEachIndexed { i,k ->
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(when (k) {
                                "temp" -> Icons.Default.Thermostat
                                "salt","%" -> Icons.Default.WaterDrop
                                else -> Icons.Default.Science
                            },null,Modifier.padding(end = 8.dp),tint = colors[i%5])
                            val id = field(t,k)
                            Field(if (k == "%") tr("water")+" %" else tr(k)+" "+t.unit(k),state.fields[id].orEmpty(),true) {
                                state.fields[id] = it
                            }
                        }
                    }
                    val note = field(t,"note")
                    Field(tr("note") + if (keys.isEmpty()) " *" else "",state.fields[note].orEmpty()) { state.fields[note] = it }
                }
            }
        }
    }
    Text("✓  " + tr("guard") + " · 15 min",color = aqua,fontSize = 13.sp)
    Action(tr("saveSession")) {
        val drafts = current.map { t -> Draft(t.id, keys.associateWith { state.fields[field(t,it)].orEmpty() },
            state.fields[field(t,"note")].orEmpty()) }
        runCatching { book.session(drafts,kind,state.at ?: System.currentTimeMillis(),store.pro) }
            .onSuccess { if (it.duplicates.isEmpty()) commit(it) else pending = it }
            .onFailure { toast("invalid") }
    }
    pending?.let { Confirm(tr("warning"),it.duplicates.joinToString("\n"),{ pending = null }) { commit(it) } }
}

@Composable
fun MainActivity.Trends() {
    var tankId by remember { mutableStateOf("") }
    var range by remember { mutableIntStateOf(1) }
    var limit by remember { mutableIntStateOf(10) }
    var deleting by remember { mutableStateOf<Entry?>(null) }
    val t = book.tanks.firstOrNull { it.id == tankId } ?: book.tanks.firstOrNull()
    Title(tr("trends"))
    if (t != null) {
        Chips(book.tanks.map { it.name },{ book.tanks[it].id == t.id }) { tankId = book.tanks[it].id; limit = 10 }
        Chips(listOf("7D","30D","90D","1Y",tr("all")), { range == it }) { range = it; limit = 10 }
        val data = remember(book,t.id,range) {
            val days = listOf(7,30,90,365,0)[range]
            val start = if (days == 0) 0 else System.currentTimeMillis() - days * DAY
            book.entries.filter { it.tank == t.id && it.time >= start }.sortedBy { it.time }
        }
        key(t.id,range,book) { Plot(t,data) }
    } else Action(tr("add")) { tab = 0 }
    Text(tr("data"),fontWeight = FontWeight.Bold,fontSize = 18.sp)
    Panel {
        listOf("csvOut","csvIn","backup","restore","pdf").forEach { k ->
            if (k != "pdf" || t != null) {
                Row(Modifier.fillMaxWidth().clickable { transfer(k,t) }.padding(vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Icon(when (k) {
                        "csvOut" -> Icons.Default.Download
                        "csvIn" -> Icons.Default.Upload
                        "pdf" -> Icons.Default.PictureAsPdf
                        else -> Icons.Default.Lock
                    },null,tint = aqua)
                    Text(tr(k),Modifier.padding(start = 12.dp).weight(1f))
                    if (k != "pdf" && !store.pro) Text("Pro",color = gold,fontSize = 13.sp)
                    Icon(Icons.Default.ChevronRight,null,tint = muted)
                }
            }
        }
    }
    if (t == null) return
    Text(tr("history"), fontWeight = FontWeight.Bold)
    val all = remember(book,t.id) { book.entries.filter { it.tank == t.id }.sortedByDescending { it.time } }
    all.take(limit).forEach { e ->
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(date(e.time) + " · " + tr(e.kind) + if (e.sample) " · " + tr("sample") else "", color = muted, fontSize = 13.sp)
                Text(describe(e,t))
            }
            IconButton({ deleting = e }) { Icon(Icons.Default.DeleteOutline,tr("delete"),tint = muted) }
        }
        HorizontalDivider(color = stroke)
    }
    if (limit < all.size) TextButton({ limit += 20 }) { Text(tr("more")) }
    deleting?.let { e -> Confirm(tr("delete")+"?", describe(e,t), { deleting = null }) {
        save(book.copy(entries = book.entries - e)) { deleting = null }
    } }
}

fun MainActivity.describe(e: Entry,t: Tank) = (e.values.map { (k,v) ->
    if (k == "%") fmt(v)+"%" else tr(k)+" "+fmt(t.display(k,v))+" "+t.unit(k)
} + e.note).filter { it.isNotBlank() }.joinToString(" · ")

@Composable
fun MainActivity.Plot(t: Tank, data: List<Entry>) {
    var first by remember { mutableStateOf("Alk") }
    var second by remember { mutableStateOf("PO4") }
    var cursor by remember { mutableStateOf<Long?>(null) }
    val events = data.filter { it.kind != "tests" }
    val start = data.firstOrNull()?.time ?: 0L
    val end = data.lastOrNull()?.time ?: 1L
    val span = (end - start).coerceAtLeast(1L)
    fun x(time: Long) = if (start == end) .5f else (time-start).toFloat()/span
    val lines = listOf(first,second)
    val series = lines.map { k -> data.mapNotNull { e -> e.values[k]?.let { e.time to t.display(k,it) } } }
    val inks = listOf(aqua,coral)
    Panel {
        Row {
            lines.forEachIndexed { i,k ->
                var expanded by remember { mutableStateOf(false) }
                val value = series[i].lastOrNull { it.first <= (cursor ?: end) }?.second
                Column(Modifier.weight(1f).clickable { expanded = true }) {
                    Text(tr(k)+" ▾",color = inks[i])
                    Text((value?.let { fmt(it) } ?: "—")+" "+t.unit(k),fontSize = 21.sp,fontWeight = FontWeight.Bold)
                    DropdownMenu(expanded,{ expanded = false }) {
                        parameters.filter { it !in lines }.forEach { option ->
                            DropdownMenuItem({ Text(tr(option)) },{ if (i == 0) first = option else second = option; expanded = false })
                        }
                    }
                }
            }
        }
        if (data.isEmpty()) Text(tr("empty"),color = muted)
        else {
            val bounds = series.map { s -> (s.minOfOrNull { it.second } ?: 0.0) to (s.maxOfOrNull { it.second } ?: 0.0) }
            Row(Modifier.fillMaxWidth(),horizontalArrangement = Arrangement.SpaceBetween) {
                bounds.forEachIndexed { i,b -> Text(if (series[i].isEmpty()) "—" else fmt(b.second),color = inks[i],fontSize = 12.sp) }
            }
            Canvas(Modifier.fillMaxWidth().height(170.dp).padding(5.dp).pointerInput(data) {
                detectTapGestures { pos ->
                    val time = start + (pos.x / size.width * span).toLong()
                    cursor = data.minByOrNull { abs(it.time-time) }?.time
                }
            }) {
                for (j in 0..4) drawLine(stroke,Offset(0f,size.height*j/4),Offset(size.width,size.height*j/4),2f)
                events.forEach { e ->
                    val xx = x(e.time)*size.width
                    drawLine(eventColor(e),Offset(xx,0f),Offset(xx,size.height),3f,pathEffect = PathEffect.dashPathEffect(floatArrayOf(9f,8f)))
                }
                series.forEachIndexed { i,s ->
                    val (lo,hi) = bounds[i]
                    var previous: Offset? = null
                    s.forEach { (time,v) ->
                        val y = if (lo == hi) .5f else ((hi-v)/(hi-lo)).toFloat()
                        val p = Offset(x(time)*size.width,y*size.height)
                        previous?.let { drawLine(inks[i],it,p,2.dp.toPx()) }
                        drawCircle(inks[i],if (time == cursor || time == s.last().first) 4.dp.toPx() else 1.5.dp.toPx(),p)
                        previous = p
                    }
                }
                cursor?.let { val xx = x(it)*size.width; drawLine(Color.White,Offset(xx,0f),Offset(xx,size.height),2f) }
            }
            Row(Modifier.fillMaxWidth(),horizontalArrangement = Arrangement.SpaceBetween) {
                bounds.forEachIndexed { i,b -> Text(if (series[i].isEmpty()) "—" else fmt(b.first),color = inks[i],fontSize = 12.sp) }
            }
            Row(Modifier.fillMaxWidth(),horizontalArrangement = Arrangement.SpaceBetween) {
                Text(date(start,"MMM d"),color = muted)
                Text(date(cursor ?: end,"MMM d HH:mm"),color = aqua)
            }
            events.sortedBy { abs(it.time - (cursor ?: end)) }.take(3).forEach { e ->
                Text("●  " + date(e.time,"MMM d") + " · " + tr(e.kind)+" " + describe(e,t),
                    Modifier.clickable { cursor = e.time }, color = eventColor(e),fontSize = 14.sp)
            }
        }
    }
}
fun eventColor(e: Entry) = when (e.kind) { "water" -> gold; "addition" -> blue; else -> purple }
