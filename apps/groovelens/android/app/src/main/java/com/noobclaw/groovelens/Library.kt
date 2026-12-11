package com.noobclaw.groovelens

import android.app.Application
import android.content.SharedPreferences
import android.net.Uri
import android.provider.OpenableColumns
import android.util.AtomicFile
import androidx.compose.runtime.*
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.*
import java.io.*
import java.time.LocalDate
import java.time.temporal.IsoFields
import java.util.UUID
import kotlin.math.*

data class Song(val id: String, val title: String, val chart: Chart)
private fun saveChart(file: File, song: Song) {
    val atomic = AtomicFile(file)
    val output = atomic.startWrite()
    try {
        val data = DataOutputStream(output.buffered())
        with(data) {
            writeInt(1); writeUTF(song.title)
            writeDouble(song.chart.bpm); writeDouble(song.chart.duration)
            writeInt(song.chart.beats.size); song.chart.beats.forEach(::writeDouble)
            writeInt(song.chart.hits.size)
            song.chart.hits.forEach { writeInt(it.tick); writeByte(it.piece.ordinal); writeByte(it.velocity); writeBoolean(it.open) }
            flush()
        }
        atomic.finishWrite(output)
    } catch (e: Exception) { atomic.failWrite(output); throw e }
}
private fun readSong(folder: File): Song = DataInputStream(AtomicFile(File(folder,"score")).openRead().buffered()).use { data ->
    with(data) {
        require(readInt() == 1)
        val title = readUTF()
        val bpm = readDouble(); val duration = readDouble()
        val beats = List(readInt()) { readDouble() }
        val notes = List(readInt()) { Hit(readInt(),Piece.entries[readUnsignedByte()],readUnsignedByte(),readBoolean()) }
        Song(folder.name,title,Chart(bpm,duration,beats,notes))
    }
}

class Library(app: Application) : AndroidViewModel(app) {
    val prefs: SharedPreferences = app.getSharedPreferences("studio",0)
    private val root = File(app.filesDir,"library").apply { mkdirs() }
    private val demo = Song("demo","",Chart.demo())
    val songs = mutableStateListOf(demo)
    var selected by mutableStateOf("demo")
    val song get() = songs.firstOrNull { it.id == selected } ?: demo
    private val demoSound by lazy { Sound.demo(demo.chart) }
    val profile = Profile(prefs)
    var loading by mutableStateOf(true)
        private set
    var processing by mutableStateOf(false)
        private set
    var progress by mutableFloatStateOf(0f)
        private set
    var recording by mutableStateOf(false)
        private set
    @Volatile private var captureActive = false
    var message by mutableIntStateOf(0)
    private val quota = ImportQuota { songs.count { it.id != "demo" } }
    init {
        viewModelScope.launch {
            val stored = withContext(Dispatchers.IO) {
                root.listFiles().orEmpty().filter { it.isDirectory }.mapNotNull {
                    if (it.name.startsWith(".")) { it.deleteRecursively(); null }
                    else runCatching { readSong(it) }.getOrNull()
                }
            }
            stored.forEach { if (it.id == "demo") songs[0] = it else songs.add(it) }
            loading = false
        }
    }
    suspend fun sound(id: String): Sound = withContext(Dispatchers.IO) {
        if (id == "demo") demoSound else Sound(readPcm(File(root,"$id/mix")),readPcm(File(root,"$id/drums")))
    }
    fun stopRecording() { captureActive = false }
    fun import(uri: Uri?, recordingName: String, pro: Boolean): Boolean {
        if (processing || loading) return true
        if (!quota.begin(pro)) return false
        processing = true
        progress = 0f
        captureActive = uri == null
        recording = captureActive
        val id = UUID.randomUUID().toString()
        val staging = File(root,".$id")
        viewModelScope.launch {
            try {
                val song = withContext(Dispatchers.IO) {
                    check(staging.mkdir())
                    val context = getApplication<Application>()
                    val title = uri?.let {
                        context.contentResolver.query(it,arrayOf(OpenableColumns.DISPLAY_NAME),null,null,null)?.use { cursor ->
                            if (cursor.moveToFirst()) cursor.getString(0) else null
                        }
                    } ?: recordingName
                    val mix = File(staging,"mix")
                    if (uri != null) NativeAudio.decode(context,uri,mix)
                    else NativeAudio.capture(mix,{ captureActive })
                    withContext(Dispatchers.Main) { recording = false }
                    require(mix.length() >= RATE*2L*8) { "short" }
                    val result = DrumAnalysis.analyze(readPcm(mix)) { value ->
                        viewModelScope.launch { progress = value }
                    }
                    writePcm(File(staging,"drums"),result.drums)
                    val ready = Song(id,title,result.chart)
                    saveChart(File(staging,"score"),ready)
                    check(staging.renameTo(File(root,id)))
                    ready
                }
                songs.add(song)
                selected = id
            } catch (e: Exception) {
                message = when (e.message) { "short" -> R.string.too_short; "duration" -> R.string.limit; else -> R.string.failed }
            } finally {
                captureActive = false; recording = false
                staging.deleteRecursively(); quota.finish(); processing = false
            }
        }
        return true
    }
    fun edit(before: Hit?, after: Hit?) {
        val old = song
        val hits = old.chart.hits.filterNot { it == before || after != null && it.tick == after.tick && it.piece == after.piece }
        val changed = old.copy(chart = old.chart.copy(hits = (hits + listOfNotNull(after)).sortedBy { it.tick }))
        try {
            File(root,old.id).mkdirs()
            saveChart(File(root,"${old.id}/score"),changed)
            songs[songs.indexOf(old)] = changed
        } catch (_: IOException) { message = R.string.failed }
    }
    override fun onCleared() { stopRecording(); super.onCleared() }
}

val achievementNames = listOf(R.string.first_clear,R.string.first_s,R.string.combo50,R.string.combo100,R.string.combo250,
    R.string.streak3,R.string.streak7,R.string.streak30,R.string.full_speed,R.string.real_kit,R.string.fill_master,
    R.string.level10,R.string.level25,R.string.hours10,R.string.first_chart,R.string.five_charts)
val titles = listOf(R.string.garage,R.string.cadet,R.string.keeper,R.string.hunter,R.string.boss,R.string.session,
    R.string.tour,R.string.expert,R.string.architect,R.string.legend)
class Profile(private val prefs: SharedPreferences) {
    var revision by mutableIntStateOf(0)
        private set
    val xp get() = prefs.getInt("xp",0)
    private fun week(day: LocalDate) = "${day.get(IsoFields.WEEK_BASED_YEAR)}-${day.get(IsoFields.WEEK_OF_WEEK_BASED_YEAR)}"
    val streak: Int get() {
        val today = LocalDate.now()
        val gap = today.toEpochDay()-prefs.getLong("lastDay",-100)
        return if (gap <= 1 || gap == 2L && prefs.getString("rest","") != week(today.minusDays(1))) prefs.getInt("streak",0) else 0
    }
    fun quests(): List<Int> = if (prefs.getString("date","") == LocalDate.now().toString())
        (0..2).map { prefs.getInt("quest$it",0) } else listOf(0,0,0)
    fun record(song: Song, judge: Judge, speed: Double, seconds: Int, kit: Boolean, fill: Boolean): Int {
        val edit = prefs.edit()
        val today = LocalDate.now()
        val day = today.toEpochDay()
        val gap = day-prefs.getLong("lastDay",-100)
        val streakNow = if (gap == 0L) streak else streak+1
        if (gap == 2L && streak > 0) edit.putString("rest",week(today.minusDays(1)))
        edit.putLong("lastDay",day).putInt("streak",streakNow)
        val bestKey = "best_${song.id}"
        val accuracy = (judge.accuracy*1000).roundToInt()
        var gain = judge.xp(speed,!prefs.contains(bestKey))
        edit.putInt(bestKey,max(accuracy,prefs.getInt(bestKey,-1)))
        val old = quests()
        val next = listOf(old[0]+seconds,max(old[1],judge.best),max(old[2],accuracy))
        edit.putString("date",today.toString())
        next.forEachIndexed { i, value ->
            edit.putInt("quest$i",value)
            val goal = listOf(600,50,900)[i]
            if (value >= goal && old[i] < goal) gain += listOf(80,120,150)[i]
        }
        val total = prefs.getInt("seconds",0)+seconds
        val fills = prefs.getInt("fills",0)+if (fill && accuracy >= 800) 1 else 0
        val lvl = level(xp+gain)
        val flags = listOf(true,accuracy>=950,judge.best>=50,judge.best>=100,judge.best>=250,streakNow>=3,
            streakNow>=7,streakNow>=30,speed>=.999 && accuracy>=880,kit,fills>=10,lvl>=10,lvl>=25,total>=36000)
        flags.forEachIndexed { i, ok -> if (ok) edit.putBoolean("award$i",true) }
        edit.putInt("xp",xp+gain).putInt("seconds",total).putInt("fills",fills).apply()
        revision++
        return gain
    }
}
