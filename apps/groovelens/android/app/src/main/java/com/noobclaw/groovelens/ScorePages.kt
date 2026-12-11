package com.noobclaw.groovelens

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.*
import kotlin.math.*

@Composable fun ChartPage(lib: Library,pro: Boolean,active: Boolean,paywall: () -> Unit) {
    val song = lib.song; val chart = song.chart
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var playing by remember(song) { mutableStateOf(false) }
    val pos = remember(song) { mutableDoubleStateOf(0.0) }
    val bar by remember(chart) { derivedStateOf { min(chart.bars-1,chart.tick(pos.doubleValue)/48) } }
    val list = rememberLazyListState()
    var editing by remember(song) { mutableIntStateOf(-1) }
    var original by remember(song) { mutableStateOf<Hit?>(null) }
    var piece by remember { mutableStateOf(Piece.Kick) }
    var open by remember { mutableStateOf(false) }
    var ghost by remember { mutableStateOf(false) }
    var exporting by rememberSaveable { mutableStateOf(false) }
    var format by rememberSaveable { mutableStateOf("pdf") }
    var exportId by rememberSaveable { mutableStateOf(song.id) }
    val export = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument(when (format) {
        "pdf" -> "application/pdf"; "mid" -> "audio/midi"; else -> "application/vnd.recordare.musicxml+xml"
    })) { uri ->
        if (uri != null && pro) scope.launch {
            try {
                val source = lib.songs.first { it.id == exportId }
                val title = source.title.ifBlank { context.getString(R.string.demo) }
                withContext(Dispatchers.IO) {
                    requireNotNull(context.contentResolver.openOutputStream(uri,"wt")).use { out ->
                        when (format) {
                            "mid" -> out.write(ScoreExport.midi(source.chart))
                            "musicxml" -> out.write(ScoreExport.musicXml(source.chart,title).toByteArray())
                            else -> writePdf(out,source,title)
                        }
                    }
                }
            } catch (e: CancellationException) { throw e } catch (_: Exception) { lib.message = R.string.failed }
        }
    }
    var launchExport by remember { mutableStateOf(false) }
    LaunchedEffect(launchExport) {
        if (launchExport) {
            launchExport = false
            export.launch((song.title.ifBlank { context.getString(R.string.demo) })+"."+format)
        }
    }
    LaunchedEffect(playing,active,song) {
        if (!active) { playing = false; return@LaunchedEffect }
        if (playing) try {
            val sound = lib.sound(song.id)
            Transport(sound,pos.doubleValue,chart.duration,1.0,Mix.Original).use { player ->
                while (!player.finished && !player.failed) withFrameNanos { pos.doubleValue = player.position }
                if (player.failed) lib.message = R.string.play_fail
            }
            pos.doubleValue = 0.0; playing = false
        } catch (e: CancellationException) { throw e } catch (_: Exception) { lib.message = R.string.play_fail; playing = false }
    }
    LaunchedEffect(bar,playing) { if (playing && bar%2 == 0) list.scrollToItem(bar/2) }
    Column(Modifier.fillMaxSize().padding(14.dp),verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Heading(label(R.string.chart),"4/4  ·  ${chart.bpm.roundToInt()} BPM")
        SongSelector(lib)
        Txt(label(R.string.note_hint),13,muted)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Action(label(if (playing) R.string.pause else R.string.play),Modifier.weight(1f)) { playing = !playing }
            Action(label(R.string.export_chart)+"  ↗",Modifier.weight(1f)) { if (pro) exporting = true else paywall() }
        }
        LazyColumn(state = list,verticalArrangement = Arrangement.spacedBy(8.dp)) {
            items((chart.bars+1)/2) { row ->
                val first = row*2
                val count = min(2,chart.bars-first)
                CardBox {
                    Txt("${first+1}  —  ${first+count}",11,lavender,mono = true)
                    Staff(chart,first,count,{ chart.tick(pos.doubleValue) },Modifier.fillMaxWidth().height(86.dp)
                        .pointerInput(chart,first,count) {
                            fun target(x: Float): Int {
                                val pad = 4.dp.toPx()
                                val width = size.width-2*pad
                                val fraction = ((x-pad-width*.095f)/(width*.88f)).coerceIn(0f,.9999f)
                                return first*48+(fraction*count*48).roundToInt().coerceIn(0,count*48-1)
                            }
                            detectTapGestures(onTap = { playing = false; pos.doubleValue = chart.time(target(it.x)).coerceIn(0.0,chart.duration-.001) },
                                onLongPress = { point ->
                                    playing = false
                                    val tick = target(point.x)
                                    val staff = ((.77f-point.y/size.height)/.058f).roundToInt()
                                    val hit = chart.hits.filter { abs(it.tick-tick)<=1 && abs(it.piece.staff-staff)<=2 }
                                        .minByOrNull { abs(it.tick-tick)*2+abs(it.piece.staff-staff) }
                                    original = hit; editing = hit?.tick ?: tick
                                    piece = hit?.piece ?: Piece.entries.minBy { abs(it.staff-staff) }
                                    open = hit?.open ?: false; ghost = hit?.ghost ?: false
                                })
                        })
                }
            }
        }
    }
    if (editing >= 0) AlertDialog(onDismissRequest = { editing = -1 },title = { Txt(label(if (original == null) R.string.added else R.string.edit),18,bold = true) },
        text = { Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Piece.entries.chunked(2).forEach { parts ->
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) { parts.forEach { p ->
                    Action((if (p == piece) "✓ " else "")+label(pieceNames[p.ordinal]),Modifier.weight(1f)) { piece = p }
                } }
            }
            if (piece == Piece.Hat) Action((if (open) "✓ " else "")+label(R.string.open_hat)) { open = !open }
            Action((if (ghost) "✓ " else "")+label(R.string.ghost)) { ghost = !ghost }
            if (original != null) Action(label(R.string.delete_note)) { lib.edit(original,null); editing = -1 }
        } },confirmButton = { TextButton(onClick = {
            val hit = Hit(editing,piece,if (ghost) 42 else max(65,original?.velocity ?: 96),piece == Piece.Hat && open)
            lib.edit(original,hit); editing = -1
        }) { Txt(label(R.string.save)) } })
    if (exporting) AlertDialog(onDismissRequest = { exporting = false },title = { Txt(label(R.string.export_chart),20) },
        text = { Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf("PDF" to "pdf","MIDI" to "mid","MusicXML" to "musicxml").forEach { (name,ext) ->
                Action(name,Modifier.fillMaxWidth()) { format = ext; exportId = song.id; exporting = false; launchExport = true }
            }
        } },confirmButton = { TextButton(onClick = { exporting = false }) { Txt(label(R.string.cancel)) } })
}
@Composable fun SongSelector(lib: Library) {
    var expanded by remember { mutableStateOf(false) }
    Box {
        Action((lib.song.title.ifBlank { label(R.string.demo) })+"   ⌄",Modifier.fillMaxWidth()) { expanded = true }
        DropdownMenu(expanded,{ expanded = false }) {
            lib.songs.forEach { s -> DropdownMenuItem(text = { Txt(s.title.ifBlank { label(R.string.demo) }) },
                onClick = { lib.selected = s.id; expanded = false }) }
        }
    }
}
@Composable fun FillsPage(lib: Library,pro: Boolean,paywall: () -> Unit,play: (Song,Int) -> Unit) {
    val fills = lib.songs.flatMap { s -> s.chart.fills.map { s to it } }
    LazyColumn(Modifier.fillMaxSize().padding(horizontal = 15.dp),contentPadding = PaddingValues(vertical = 14.dp),verticalArrangement = Arrangement.spacedBy(9.dp)) {
        item { Heading(label(R.string.fills),fills.size.toString()); Txt(label(R.string.fill_hint),13,muted) }
        if (fills.isEmpty()) item { CardBox { Txt(label(R.string.no_fills)) } }
        items(fills.size) { i ->
            val (song,bar) = fills[i]
            CardBox(Modifier.clickable { if (pro || i<3) play(song,bar) else paywall() }) {
                HeadingSmall(song.title.ifBlank { label(R.string.demo) },if (i>=3 && !pro) "Pro" else "↻")
                Txt(label(R.string.fill,bar+1),13,lavender)
                Staff(song.chart,bar,1,{ null },Modifier.fillMaxWidth().height(48.dp))
            }
        }
    }
}
@Composable fun Growth(lib: Library,skin: Int,pro: Boolean,paywall: () -> Unit,select: (Int) -> Unit) {
    val profile = lib.profile
    val lvl = level(profile.xp)
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(15.dp),verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Heading(label(R.string.growth),"🔥 ${profile.streak} ${label(R.string.day)}")
        CardBox {
            Txt("LV $lvl   ·   "+label(titles[(lvl/5).coerceAtMost(9)]),23,lavender,true)
            val start = threshold(lvl); val next = threshold(min(50,lvl+1))
            Txt("${profile.xp} / $next XP",14,muted,true,true)
            LinearProgressIndicator(progress = { if (lvl == 50) 1f else (profile.xp-start).toFloat()/(next-start) },modifier = Modifier.fillMaxWidth())
            Txt(label(R.string.streak_hint),12,muted)
        }
        Heading(label(R.string.skins))
        skinNames.indices.chunked(2).forEach { pair -> Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            pair.forEach { i ->
                val available = pro || lvl >= listOf(1,5,10,15)[i]
                Action((if (i == skin) "✓  " else "")+label(skinNames[i])+(if (!available) " · Pro" else ""),Modifier.weight(1f)) {
                    if (available) select(i) else paywall()
                }
            }
        } }
        Heading(label(R.string.achievements),"16")
        for ((i,name) in achievementNames.withIndex()) {
            val unlocked = when (i) { 14 -> lib.songs.size>=2; 15 -> lib.songs.size>=6; else -> lib.prefs.getBoolean("award$i",false) }
            CardBox { Txt((if (unlocked) "★   " else "☆   ")+label(name),15,if (unlocked) neon[1] else muted) }
        }
    }
}
