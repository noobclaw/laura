package com.noobclaw.groovelens

import java.util.Arrays
import kotlin.math.*

const val RATE = 22050
private const val N = 2048
private const val HOP = 512

/** In-place radix-2 Cooley–Tukey transform. */
internal fun fft(real: DoubleArray, imag: DoubleArray, inverse: Boolean = false) {
    val n = real.size
    var j = 0
    for (i in 1 until n) {
        var bit = n shr 1
        while (j and bit != 0) { j = j xor bit; bit = bit shr 1 }
        j = j xor bit
        if (i < j) {
            val x = real[i]; real[i] = real[j]; real[j] = x
            val y = imag[i]; imag[i] = imag[j]; imag[j] = y
        }
    }
    var size = 2
    while (size <= n) {
        val angle = (if (inverse) 2 else -2) * PI / size
        val wr = cos(angle); val wi = sin(angle)
        for (base in 0 until n step size) {
            var r = 1.0; var s = 0.0
            for (k in base until base + size / 2) {
                val p = k + size / 2
                val a = real[p] * r - imag[p] * s
                val b = real[p] * s + imag[p] * r
                real[p] = real[k] - a; imag[p] = imag[k] - b
                real[k] += a; imag[k] += b
                val t = r * wr - s * wi
                s = s * wr + r * wi; r = t
            }
        }
        size *= 2
    }
    if (inverse) for (i in real.indices) { real[i] = real[i] / n; imag[i] = imag[i] / n }
}

data class Analysis(val chart: Chart, val drums: ShortArray)

object DrumAnalysis {
    private const val SUB = 0
    private const val LOW = 1
    private const val MID = 2
    private const val HIGH = 3
    private const val AIR = 4

    // Log flux rises on the leading edge of a centered Hann window, about a hop before the attack.
    private fun onsetTime(frame: Double) = (frame + 1) * HOP / RATE

    // Keep only a short spectrogram window in memory, including lookahead for the time median.
    fun analyze(pcm: ShortArray, progress: (Float) -> Unit = {}): Analysis {
        require(pcm.size >= RATE * 2)
        val frames = (pcm.size + HOP - 1) / HOP
        val win = DoubleArray(N) { .5 - .5 * cos(2 * PI * it / N) }
        val ring = 13
        val radius = ring/2
        val re = Array(ring) { DoubleArray(N) }
        val im = Array(ring) { DoubleArray(N) }
        val mag = Array(ring) { DoubleArray(N / 2 + 1) }
        val flux = Array(AIR + 1) { DoubleArray(frames) }
        val energy = Array(flux.size) { DoubleArray(frames) }
        val prev = DoubleArray(N / 2 + 1)
        val accum = DoubleArray(N)
        val drums = ShortArray(pcm.size)
        val tmp = DoubleArray(ring)
        fun load(frame: Int) {
            val slot = Math.floorMod(frame, ring)
            for (k in 0 until N) {
                val idx = frame * HOP - N / 2 + k
                re[slot][k] = (if (idx in pcm.indices) pcm[idx].toDouble() else 0.0) * win[k]
            }
            im[slot].fill(0.0)
            fft(re[slot], im[slot])
            for (k in prev.indices) mag[slot][k] = hypot(re[slot][k], im[slot][k])
        }
        for (f in -radius until radius) load(f)
        for (f in 0 until frames + 2) {
            load(f + radius)
            val slot = f % ring
            for (k in prev.indices) {
                for (i in tmp.indices) tmp[i] = mag[i][k]
                Arrays.sort(tmp)
                val harmonic = tmp[radius]
                for (i in tmp.indices) tmp[i] = mag[slot][(k + i - radius).coerceIn(prev.indices)]
                Arrays.sort(tmp)
                val perc = tmp[radius]
                val mask = perc * perc / (perc * perc + harmonic * harmonic + 1e-10)
                val value = mag[slot][k] * mask
                val hz = k * RATE / N
                val band = when {
                    hz <= 120 -> SUB
                    hz <= 500 -> LOW
                    hz <= 2500 -> MID
                    hz <= 7000 -> HIGH
                    else -> AIR
                }
                val logMagnitude = ln1p(value * (100.0 / 32768))
                if (f < frames && hz >= 30) {
                    flux[band][f] += max(0.0, logMagnitude - prev[k])
                    energy[band][f] += value*value
                }
                prev[k] = logMagnitude
                re[slot][k] *= mask; im[slot][k] *= mask
                if (k in 1 until N / 2) { re[slot][N-k] *= mask; im[slot][N-k] *= mask }
            }
            fft(re[slot], im[slot], true)
            val start = f * HOP - N / 2
            for (k in 0 until N) accum[(k + f * HOP) % N] += re[slot][k] * win[k] / 1.5
            for (k in 0 until HOP) {
                val idx = (k + f * HOP) % N
                if (start + k in pcm.indices) drums[start + k] = accum[idx].roundToInt().coerceIn(-32768,32767).toShort()
                accum[idx] = 0.0
            }
            if (f % 64 == 0) progress(f.toFloat() / frames)
        }
        val novelty = DoubleArray(frames)
        flux.forEach { band ->
            val sorted = band.sortedArray()
            val scale = max(1.0, sorted[(frames * .97).toInt()])
            for (f in band.indices) {
                band[f] = min(4.0, band[f] / scale)
                novelty[f] += band[f]
            }
        }
        val (bpm, beats) = track(novelty)
        val grid = Chart(bpm, pcm.size.toDouble() / RATE, beats, emptyList())
        val notes = mutableMapOf<Pair<Int, Piece>, Hit>()
        val peaks = mutableListOf<Pair<Int,Int>>()
        val scales = energy.map { it.sortedArray()[(frames*.97).toInt()].coerceAtLeast(1.0) }
        for (band in flux.indices) {
            val values = flux[band]
            val minGap = if (band == SUB) 4 else 3
            var last = -8
            for (f in 2 until frames-2) {
                val v = values[f]
                if (v < .12 || (f-2..f+2).any { values[it] > v }) continue
                var sum = 0.0
                val window = max(0,f-8)..min(frames-1,f+8)
                for (at in window) sum += values[at]
                if (v < sum/window.count()+.10) continue
                if (f-last >= minGap) { peaks.add(f to band); last = f }
                else if (v > values[last]) { peaks[peaks.lastIndex] = f to band; last = f }
            }
        }
        peaks.sortBy { it.first }
        var p = 0
        while (p < peaks.size) {
            val f = peaks[p].first
            val onset = DoubleArray(flux.size)
            while (p < peaks.size && peaks[p].first <= f+2) {
                val (frame,band) = peaks[p++]
                onset[band] = max(onset[band],flux[band][frame])
            }
            val attack = DoubleArray(flux.size) { band -> (f..min(f+2,frames-1)).maxOf { energy[band][it] } }
            fun norm(band: Int) = attack[band]/scales[band]
            fun decay(band: Int, after: Double): Double {
                val idx = min(frames-1,f+(after*RATE/HOP).roundToInt())
                return energy[band][idx]/max(1.0,attack[band])
            }
            val tick = grid.tick(onsetTime(f.toDouble()))
            fun emit(piece: Piece,strength: Double,open: Boolean = false) {
                if (grid.time(tick) < grid.duration)
                    notes[tick to piece] = Hit(tick,piece,(strength*108).roundToInt().coerceIn(12,127),open)
            }
            // Normalize for onset strength, but compare simultaneous band powers on the same scale.
            val kick = onset[SUB] > .20 && norm(SUB) > .10 && attack[SUB] > attack[LOW]
            if (kick) emit(Piece.Kick,onset[SUB])
            // Compare power per Hz so broadband snare noise is comparable across unequal bands.
            val bodyRatio = attack[MID]/max(1.0,attack[HIGH]) * 4500/2000
            val snare = onset[HIGH] > .16 && max(onset[LOW],onset[MID]) > .14 && bodyRatio > .38 && decay(HIGH,.15) < .50
            if (snare) emit(Piece.Snare,max(onset[MID],onset[HIGH]))
            else if (!kick && onset[LOW] > .30 && norm(HIGH) < .35*norm(LOW)) emit(Piece.Tom,onset[LOW])
            // A hat over a snare adds a brighter attack with a separate onset or faster air-band decay.
            val airRatio = attack[AIR]/max(1.0,attack[HIGH]) * 4500/(RATE/2-7000)
            val separateCymbal = airRatio > 1.1 &&
                (onset[AIR] > 1.15*onset[HIGH] || 1.1*decay(AIR,.09) < decay(HIGH,.09))
            if (onset[AIR] > .16 && (!snare || separateCymbal)) {
                val shortTail = decay(AIR,.15)
                val longTail = decay(AIR,.39)
                when {
                    norm(AIR) > .55 && longTail > .33 -> emit(Piece.Crash,onset[AIR])
                    shortTail > .36 && longTail > .16 -> emit(Piece.Ride,onset[AIR])
                    else -> emit(Piece.Hat,onset[AIR],shortTail > .18)
                }
            }
        }
        require(notes.isNotEmpty())
        return Analysis(grid.copy(hits = notes.values.sortedBy { it.tick }), drums)
    }

    private fun track(env: DoubleArray): Pair<Double,List<Double>> {
        val fps = RATE.toDouble() / HOP
        val low = (fps * 60 / 185).roundToInt()
        val high = min(env.size / 2, (fps * 60 / 65).roundToInt())
        val corr = DoubleArray(high+2)
        val mean = env.average()
        for (lag in low-1..high+1) {
            var sum = 0.0
            for (i in lag until env.size) sum += (env[i]-mean) * (env[i-lag]-mean)
            corr[lag] = sum / (env.size - lag) * exp(-.5 * (ln(60 * fps / lag / 118) / .65).pow(2))
        }
        val best = (low..high).maxBy { corr[it] }
        val a = corr[best-1]; val b = corr[best]; val c = corr[best+1]
        val lag = best + (if (abs(a - 2*b + c) > 1e-8) (.5*(a-c)/(a-2*b+c)).coerceIn(-.5,.5) else 0.0)
        // Ellis-style dynamic program rewards strong attacks and penalizes departures from the period.
        val deviation = sqrt(env.sumOf { (it-mean).pow(2) }/env.size).coerceAtLeast(1e-8)
        val scores = DoubleArray(env.size)
        val parent = IntArray(env.size) { -1 }
        for (i in env.indices) {
            var score = 0.0
            for (d in (lag*.76).toInt()..min(i,(lag*1.28).toInt())) {
                val candidate = scores[i-d] - 100 * ln(d/lag).pow(2)
                if (candidate > score) { score = candidate; parent[i] = i-d }
            }
            scores[i] = score + (env[i]-mean)/deviation
        }
        var f = (max(0, env.size-1-best)..env.lastIndex).maxBy { scores[it] }
        val path = mutableListOf<Double>()
        while (f >= 0) {
            val delta = if (f > 0 && f < env.lastIndex && env[f] >= max(env[f-1],env[f+1])) {
                val denom = env[f-1]-2*env[f]+env[f+1]
                if (abs(denom)>1e-9) (.5*(env[f-1]-env[f+1])/denom).coerceIn(-.5,.5) else 0.0
            } else 0.0
            path.add(onsetTime(f+delta))
            f = parent[f]
        }
        path.reverse()
        val period = if (path.size >= 3) (path.last()-path.first())/(path.size-1) else lag/fps
        while (path.first() >= period) path.add(0,path.first()-period)
        while (path.size < 2 || path.last() < env.size / fps) path.add(path.last()+period)
        return 60 / period to path
    }
}
