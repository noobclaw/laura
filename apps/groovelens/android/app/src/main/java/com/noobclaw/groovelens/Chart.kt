package com.noobclaw.groovelens

import kotlin.math.*

enum class Piece(val label: String, val midi: Int, val staff: Int) {
    Kick("KD", 36, 1), Snare("SN", 38, 5), Hat("HH", 42, 9),
    Tom("TM", 45, 6), Ride("RD", 51, 8), Crash("CR", 49, 10)
}

data class Hit(val tick: Int, val piece: Piece, val velocity: Int = 96, val open: Boolean = false) {
    val bar get() = tick / 48
    val ghost get() = velocity < 52
    val key get() = if (piece == Piece.Hat && open) 46 else piece.midi
}

data class Chart(val bpm: Double, val duration: Double, val beats: List<Double>, val hits: List<Hit>) {
    fun time(tick: Int): Double {
        val beat = (tick / 12).coerceIn(0, beats.lastIndex - 1)
        return beats[beat] + (tick / 12.0 - beat) * (beats[beat + 1] - beats[beat])
    }
    fun tick(seconds: Double): Int {
        val found = beats.binarySearch(seconds)
        val beat = (if (found < 0) -found - 2 else found).coerceIn(0, beats.lastIndex - 1)
        return (12 * (beat + (seconds - beats[beat]) / (beats[beat + 1] - beats[beat]))).roundToInt().coerceAtLeast(0)
    }
    val bars get() = max(1, (tick(duration - .001) + 47) / 48)
    val fills: List<Int> by lazy {
        val measures = hits.groupBy { it.bar }
        val density = measures.values.map { it.size }.sorted()
        val median = density.getOrNull(density.size / 2) ?: 0
        measures.keys.sorted().filter { bar ->
            val notes = measures.getValue(bar)
            notes.size >= median * 1.3 && notes.size >= 6 ||
                notes.count { it.piece == Piece.Tom || it.piece == Piece.Snare } >= 6
        }
    }
    companion object {
        fun demo(bars: Int = 118): Chart {
            val period = 60.0 / 124
            val beatCount = bars * 4
            val beats = (0..(beatCount+1)).map { it * period }
            val hits = buildList {
                for (beat in 0 until beatCount) {
                    add(Hit(beat * 12, if (beat % 2 == 0) Piece.Kick else Piece.Snare))
                    add(Hit(beat * 12, if (beat % 8 == 0) Piece.Crash else Piece.Hat, 78))
                    add(Hit(beat * 12 + 6, if (beat % 4 == 2) Piece.Ride else Piece.Hat, 70, beat % 4 == 3))
                    if (beat % 16 >= 12) {
                        add(Hit(beat * 12 + 3, Piece.Tom))
                        add(Hit(beat * 12 + 9, Piece.Snare, 48))
                    }
                }
            }
            return Chart(124.0, period * beatCount, beats, hits.sortedBy { it.tick })
        }
    }
}

enum class Verdict(val points: Double, val xp: Int) {
    Perfect(1.0, 3), Great(.75, 2), Good(.4, 1), Miss(0.0, 0);
    companion object {
        fun at(ms: Int) = when (abs(ms)) {
            in 0..35 -> Perfect
            in 36..70 -> Great
            in 71..120 -> Good
            else -> Miss
        }
    }
}
fun grade(accuracy: Double) = when {
    accuracy >= .95 -> "S"
    accuracy >= .88 -> "A"
    accuracy >= .75 -> "B"
    accuracy >= .60 -> "C"
    else -> "D"
}
fun threshold(level: Int) = (1 until level).sumOf { (100 * it.toDouble().pow(1.4)).toInt() }
fun level(xp: Int) = (1..50).last { xp >= threshold(it) }

class Judge(chart: Chart, start: Double, end: Double) {
    val notes = chart.hits.filter { chart.time(it.tick) >= start && chart.time(it.tick) < end }
    private val times = notes.map { (chart.time(it.tick) * 1000).roundToInt() }
    val results = arrayOfNulls<Verdict>(notes.size)
    val offsets = IntArray(notes.size)
    var combo = 0
        private set
    var best = 0
        private set
    private var next = 0
    private var points = 0.0
    val accuracy get() = points / max(1, notes.size)
    fun sweep(ms: Int): Boolean {
        var missed = false
        while (next < times.size && times[next] < ms - 120) {
            if (results[next] == null) {
                results[next] = Verdict.Miss
                combo = 0
                missed = true
            }
            next++
        }
        return missed
    }
    fun strike(piece: Piece?, ms: Int): Verdict? {
        sweep(ms)
        var i = next
        var nearest = -1
        while (i < times.size && times[i] <= ms + 120) {
            if (results[i] == null && (piece == null || piece == notes[i].piece) &&
                (nearest < 0 || abs(times[i] - ms) < abs(times[nearest] - ms))) nearest = i
            i++
        }
        if (nearest < 0) return null
        val delta = ms - times[nearest]
        val result = Verdict.at(delta)
        for (j in next until i) {
            if (j == nearest || piece == null && results[j] == null && abs(times[j] - times[nearest]) < 12) {
                results[j] = result
                offsets[j] = delta
                points += result.points
                combo++
            }
        }
        best = max(best, combo)
        return result
    }
    fun xp(speed: Double, first: Boolean): Int = max(5,
        (results.sumOf { it?.xp ?: 0 } * (.5 + .5 * speed)).toInt() +
            (accuracy * 100).toInt() + if (first && accuracy >= .6) 50 else 0)
}

// Only committed charts consume quota. A reservation disappears on process death.
class ImportQuota(private val used: () -> Int) {
    private var reserved = false
    @Synchronized fun begin(pro: Boolean): Boolean {
        if (reserved || !pro && used() >= 3) return false
        reserved = true
        return true
    }
    @Synchronized fun finish() { reserved = false }
}
