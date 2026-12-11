package com.noobclaw.groovelens

import android.content.SharedPreferences
import android.media.AudioManager
import android.media.ToneGenerator
import androidx.compose.animation.core.animateIntAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.*
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.*
import kotlin.math.*

@Composable fun GameScreen(lib: Library,kit: Boolean,fill: Int,mirror: Boolean,skin: Int,pro: Boolean,active: Boolean,
    paywall: () -> Unit,back: () -> Unit) {
    val song = lib.song
    val chart = song.chart
    var a by remember(song,fill) { mutableIntStateOf(if (fill < 0) 0 else max(0,fill-1)) }
    var b by remember(song,fill) { mutableIntStateOf(if (fill < 0) chart.bars else min(chart.bars,fill+1)) }
    val start = max(0.0,if (a == 0) 0.0 else chart.time(a*48))
    val end = min(chart.duration,chart.time(b*48))
    var repeat by remember { mutableStateOf(fill >= 0) }
    var ladder by remember { mutableStateOf(false) }
    var speed by remember { mutableIntStateOf(100) }
    var mix by remember { mutableStateOf(if (kit) Mix.Backing else Mix.Original) }
    var generation by remember { mutableIntStateOf(0) }
    var playing by remember { mutableStateOf(true) }
    var complete by remember { mutableStateOf(false) }
    var gained by remember { mutableIntStateOf(0) }
    var practice by remember(a,b,generation) { mutableDoubleStateOf(0.0) }
    val judge = remember(song,a,b,generation) { Judge(chart,start,end) }
    val position = remember(song,a,b,generation) { mutableDoubleStateOf(start) }
    var event by remember(judge) { mutableStateOf<Verdict?>(null) }
    var combo by remember(judge) { mutableIntStateOf(0) }
    var flash by remember(judge) { mutableStateOf<Pair<Int,Double>?>(null) }
    var settings by remember { mutableStateOf(false) }
    var sound by remember(song.id) { mutableStateOf<Sound?>(null) }
    var player by remember { mutableStateOf<Transport?>(null) }
    var pads by remember { mutableStateOf<PadBank?>(null) }
    DisposableEffect(kit,active,complete) {
        val bank = if (!kit && active && !complete) runCatching { PadBank() }.getOrNull() else null
        pads = bank
        onDispose { pads = null; bank?.close() }
    }
    val latency = lib.prefs.getInt("latency",0)
    fun strike(piece: Piece?,captureNanos: Long = System.nanoTime()) {
        val track = player ?: return
        if (piece != null && !kit) { pads?.strike(piece); flash = piece.ordinal to track.position }
        val delayMs = if (kit) latency + (System.nanoTime()-captureNanos)/1_000_000.0 else 0.0
        val at = track.position
        val result = judge.strike(piece,((at*1000)-delayMs*speed/100).roundToInt()) ?: return
        event = result; combo = judge.combo; flash = (piece?.ordinal ?: 1) to at
    }
    LaunchedEffect(song.id) {
        try { sound = lib.sound(song.id) } catch (e: CancellationException) { throw e }
        catch (_: Exception) { lib.message = R.string.play_fail; playing = false }
    }
    LaunchedEffect(active) { if (!active) playing = false }
    LaunchedEffect(sound,playing,active,speed,mix,judge,complete) {
        val audio = sound ?: return@LaunchedEffect
        if (!playing || !active || complete) return@LaunchedEffect
        val track = try { Transport(audio,position.doubleValue,end,speed/100.0,mix) }
        catch (_: Exception) { lib.message = R.string.play_fail; playing = false; return@LaunchedEffect }
        player = track
        val started = System.nanoTime()
        var ended = false
        try {
            coroutineScope {
                val microphone = if (kit) launch(Dispatchers.IO) {
                    val job = currentCoroutineContext().job
                    try {
                        NativeAudio.capture(null,{ job.isActive }) { stamp ->
                            launch(Dispatchers.Main) { if (player === track) strike(null,stamp) }
                        }
                    } catch (e: Exception) {
                        if (job.isActive) withContext(Dispatchers.Main) { playing = false; lib.message = R.string.mic_fail }
                    }
                } else null
                try {
                    while (!track.finished && !track.failed) withFrameNanos {
                        position.doubleValue = track.position
                        if (judge.sweep((track.position*1000).toInt()-if (kit) max(0,latency) else 0)) {
                            event = Verdict.Miss; combo = judge.combo
                        }
                    }
                    ended = !track.failed
                    if (track.failed) { lib.message = R.string.play_fail; playing = false }
                } finally { microphone?.cancel() }
            }
        } finally {
            position.doubleValue = track.position
            if (player === track) player = null
            track.close()
            practice += (System.nanoTime()-started)/1e9
        }
        if (ended) {
            judge.sweep(Int.MAX_VALUE)
            gained = lib.profile.record(song,judge,speed/100.0,practice.toInt(),kit,fill>=0)
            if (repeat) {
                if (ladder && judge.accuracy >= .8) speed = min(100,speed+5)
                generation++
            } else { complete = true; playing = false }
        }
    }
    fun restart() { complete = false; generation++; playing = true }
    if (complete) {
        Top(label(R.string.results),back)
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp),horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(14.dp)) {
            WaveBadge(Modifier.fillMaxWidth().height(100.dp))
            Txt(grade(judge.accuracy),76,neon[1],true)
            Txt("${label(R.string.accuracy)}  ${(judge.accuracy*1000).roundToInt()/10.0}%   ·   ${label(R.string.combo)}  ${judge.best}",16)
            CardBox {
                Verdict.entries.forEachIndexed { i,v -> HeadingSmall(label(verdictIds[i]),judge.results.count { it == v }.toString()) }
            }
            CardBox {
                Heading(label(R.string.timing))
                val bars = judge.notes.indices.groupBy { judge.notes[it].bar }
                for (row in bars.keys.chunked(8)) Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    for (bar in row) {
                        val ns = bars.getValue(bar).filter { judge.results[it] != Verdict.Miss && judge.results[it] != null }
                        val mean = ns.map { judge.offsets[it] }.average()
                        val color = when { mean.isNaN() -> edge; mean < -10 -> neon[2]; mean > 10 -> neon[0]; else -> neon[4] }
                        Box(Modifier.weight(1f).background(color.copy(.22f)).padding(3.dp),contentAlignment = Alignment.Center) {
                            Txt(if (mean.isNaN()) "–" else "%+d".format(mean.roundToInt()),10,color)
                        }
                    }
                }
                Txt("${label(R.string.early)} −  /  + ${label(R.string.late)}   ·   ms",12,muted)
            }
            var roll by remember { mutableStateOf(false) }
            LaunchedEffect(Unit) { roll = true }
            val total by animateIntAsState(if (roll) lib.profile.xp else lib.profile.xp-gained,tween(1100),label = "XP")
            Txt("LV ${level(total)}   ·   $total XP  (+$gained)",20,lavender,true)
            Action(label(R.string.again),Modifier.fillMaxWidth()) { restart() }
            Action(label(R.string.done),Modifier.fillMaxWidth(),back)
        }
        return
    }
    Top(if (song.id == "demo") label(R.string.demo) else song.title,back)
    Column(Modifier.fillMaxSize().padding(horizontal = 12.dp,vertical = 6.dp),verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(Modifier.fillMaxWidth(),verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { Txt(if (kit) label(R.string.kit) else label(R.string.tap),17,bold = true) }
            Txt("$speed%   ·   ${chart.bpm.roundToInt()} BPM",13,lavender,true,true)
        }
        Highway(chart,{ position.doubleValue },mirror,skin,Modifier.fillMaxWidth().weight(1f)) {
            flash?.let { it.first to position.doubleValue-it.second }
        }
        val bar by remember(chart,position) { derivedStateOf { (chart.tick(position.doubleValue)/48).coerceIn(0,chart.bars-1) } }
        Staff(chart,bar,1,{ chart.tick(position.doubleValue) },Modifier.fillMaxWidth().height(65.dp))
        HeadingSmall(event?.let { label(verdictIds[it.ordinal]) } ?: "♫","${label(R.string.combo)} ×$combo")
        if (kit) Txt(label(R.string.kit_hint),12,muted)
        Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
            for (lane in 0..5) {
                val piece = Piece.entries[if (mirror) 5-lane else lane]
                val title = label(pieceNames[piece.ordinal])
                val hit by rememberUpdatedState({ strike(piece) })
                Box(Modifier.weight(1f).heightIn(min = 65.dp).glass(12,neon[piece.ordinal].copy(.19f))
                    .semantics { contentDescription = title; onClick { hit(); true } }
                    .pointerInput(piece) { awaitEachGesture { awaitFirstDown().consume(); if (!kit) hit() } },
                    contentAlignment = Alignment.Center) { Txt(piece.label,18,neon[piece.ordinal],true,true) }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Action(label(if (playing) R.string.pause else R.string.play),Modifier.weight(1f)) { playing = !playing }
            Action("A–B  ·  $speed%",Modifier.weight(1f)) { playing = false; settings = true }
            if (repeat) Action("■",Modifier.weight(.5f)) { repeat = false }
        }
    }
    if (settings) AlertDialog(onDismissRequest = { settings = false },title = { Txt(label(R.string.speed),21,bold = true) },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement = Arrangement.spacedBy(8.dp)) {
                HeadingSmall(label(R.string.speed),"$speed%")
                Slider(value = speed.toFloat(),onValueChange = { speed = it.roundToInt() },valueRange = 50f..100f,steps = 9)
                for (m in Mix.entries) Action((if (m == mix) "✓ " else "")+label(listOf(R.string.mix,R.string.backing,R.string.drums)[m.ordinal]),
                    Modifier.fillMaxWidth()) { mix = m }
                HeadingSmall("A–B","${a+1} — $b / ${chart.bars}")
                if (chart.bars > 1) {
                    Slider(a.toFloat(),{ a = it.roundToInt().coerceAtMost(b-1) },valueRange = 0f..(chart.bars-1f))
                    Slider(b.toFloat(),{ b = it.roundToInt().coerceAtLeast(a+1) },valueRange = 1f..chart.bars.toFloat())
                }
                Action((if (repeat) "✓ " else "")+label(R.string.loop),Modifier.fillMaxWidth()) { repeat = !repeat }
                Action((if (ladder) "✓ " else "")+"+5% · "+label(R.string.trainer),Modifier.fillMaxWidth()) {
                    if (!pro) paywall() else { ladder = !ladder; if (ladder) { repeat = true; speed = min(speed,75) } }
                }
            }
        },confirmButton = { TextButton(onClick = { settings = false; playing = true }) { Txt(label(R.string.play)) } })
}
private val verdictIds = listOf(R.string.perfect,R.string.great,R.string.good,R.string.miss)

@Composable fun Calibration(prefs: SharedPreferences,active: Boolean,back: () -> Unit) {
    var run by remember { mutableIntStateOf(0) }
    var beat by remember { mutableIntStateOf(0) }
    var running by remember { mutableStateOf(false) }
    val stamps = remember { mutableListOf<Long>() }
    val offsets = remember { mutableStateMapOf<Int,Int>() }
    var latency by remember { mutableIntStateOf(prefs.getInt("latency",0)) }
    var failed by remember { mutableStateOf(false) }
    LaunchedEffect(run,active) {
        if (run == 0 || !active) { running = false; return@LaunchedEffect }
        val tone = ToneGenerator(AudioManager.STREAM_MUSIC,75)
        try {
            running = true; failed = false; stamps.clear(); offsets.clear()
            repeat(8) { index ->
                stamps += System.nanoTime(); beat = index+1
                tone.startTone(ToneGenerator.TONE_PROP_BEEP,60)
                delay(600)
            }
            if (offsets.size >= 5) {
                latency = offsets.values.sorted()[offsets.size/2]
                prefs.edit().putInt("latency",latency).apply()
            } else failed = true
        } finally { running = false; tone.release() }
    }
    Top(label(R.string.calibrate),back)
    Column(Modifier.fillMaxWidth().padding(20.dp),verticalArrangement = Arrangement.spacedBy(15.dp)) {
        Txt(label(R.string.cal_hint),16,muted)
        Txt("$latency ms",30,lavender,true)
        if (failed) Txt(label(R.string.cal_retry))
        Action(if (running) "♫  $beat / 8" else label(R.string.play),Modifier.fillMaxWidth().height(160.dp)) {
            if (!running) run++ else if (stamps.isNotEmpty()) {
                val elapsed = ((System.nanoTime()-stamps.last())/1_000_000L).toInt()
                val index = if (elapsed > 300) stamps.size else stamps.lastIndex
                val delta = if (elapsed > 300) elapsed-600 else elapsed
                if (index < 8 && abs(delta)<=250) offsets[index] = delta
            }
        }
        Action(label(R.string.reset)) { latency = 0; prefs.edit().putInt("latency",0).apply() }
    }
}
