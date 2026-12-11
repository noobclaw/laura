package com.noobclaw.groovelens

import kotlin.math.*
import kotlin.random.Random

/** The sample library is synthesized on-device and shared by the touch pads and demo arrangement. */
object DrumSynth {
    private fun voice(piece: Piece,open: Boolean): ShortArray {
        val duration = when (piece) {
            Piece.Kick -> .26; Piece.Snare -> .19; Piece.Hat -> if (open) .27 else .055
            Piece.Tom -> .32; Piece.Ride -> .49; Piece.Crash -> 1.1
        }
        val random = Random(124+piece.ordinal)
        var previous = 0.0
        var phase = 0.0
        return ShortArray((duration*RATE).toInt()) { i ->
            val t = i.toDouble()/RATE
            val noise = random.nextDouble(-1.0,1.0)
            val high = noise-previous
            previous = noise
            val sample = when (piece) {
                Piece.Kick -> { phase += 2*PI*(45+90*exp(-t*30))/RATE; .88*sin(phase)*exp(-t*14) }
                Piece.Snare -> .45*noise*exp(-t*22)+.35*sin(2*PI*190*t)*exp(-t*30)
                Piece.Hat -> .22*high*exp(-t*(if (open) 16 else 90))
                Piece.Tom -> { phase += 2*PI*(110+40*exp(-t*20))/RATE; .6*sin(phase)*exp(-t*10)+.08*noise*exp(-t*40) }
                Piece.Ride -> .14*high*exp(-t*8)+.08*sin(2*PI*3300*t)*exp(-t*6)
                Piece.Crash -> .32*high*exp(-t*3)
            }
            (sample*22500).roundToInt().toShort()
        }
    }
    val voices by lazy { Piece.entries.associateWith { voice(it,false) } }
    private val openHat by lazy { voice(Piece.Hat,true) }
    fun render(chart: Chart): ShortArray {
        val result = ShortArray((chart.duration*RATE).roundToInt())
        for (hit in chart.hits) {
            val start = (chart.time(hit.tick)*RATE).roundToInt().coerceAtLeast(0)
            val sample = if (hit.open && hit.piece == Piece.Hat) openHat else voices.getValue(hit.piece)
            for (i in 0 until min(result.size-start,sample.size)) {
                val mixed = result[start+i]+sample[i]*hit.velocity/100
                result[start+i] = mixed.coerceIn(-32768,32767).toShort()
            }
        }
        return result
    }
}
