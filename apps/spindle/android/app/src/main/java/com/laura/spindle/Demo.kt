package com.laura.spindle

import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin

object Demo {
    private val titles = listOf("Low Water", "Amber Field", "Slipstream", "Afterglow", "Still Water", "Blue Hour", "Night Ferry", "First Light")
    val shelf: Shelf by lazy {
        val songs = titles.mapIndexed { i, title ->
            val album = if (i < 4) "Tidal Forms" else "Blue Hour"
            val artist = if (i < 4) "Mira Lin" else "North Room"
            Song(DEMO, "$artist/$album/$title.wav", "$i.wav", artist, album, title, i % 4 + 1,
                duration = 20_000, added = (8 - i).toLong(), tagged = true)
        }
        Shelf(listOf(Source(DEMO, "Demo shelf", "")), songs)
    }

    @Synchronized
    fun file(root: File, song: Song): File {
        val dir = File(root, "demo").apply { mkdirs() }
        val target = File(dir, song.location)
        if (target.isFile) return target
        val rate = 22050
        val frames = rate * 20
        val out = ByteBuffer.allocate(44 + frames * 2).order(ByteOrder.LITTLE_ENDIAN)
        out.put("RIFF".toByteArray()).putInt(36 + frames * 2).put("WAVEfmt ".toByteArray())
        out.putInt(16).putShort(1).putShort(1).putInt(rate).putInt(rate * 2).putShort(2).putShort(16)
        out.put("data".toByteArray()).putInt(frames * 2)
        val index = song.location.substringBefore('.').toInt()
        val notes = intArrayOf(0, 3, 7, 10, 7, 14, 10, 3)
        val roots = intArrayOf(0, 5, 2, 7)
        for (i in 0 until frames) {
            val t = i.toDouble() / rate
            val beat = (t / 0.5).toInt()
            val phase = t % 0.5
            val rootHz = 110.0 * 2.0.pow((index + roots[(beat / 8) % 4]) / 12.0)
            val melody = 2 * PI * rootHz * 2 * 2.0.pow(notes[beat % 8] / 12.0) * phase
            val bass = sin(2 * PI * rootHz * (t % 4.0)) * exp(-2 * (t % 1.0))
            val voice = (sin(melody) + 0.25 * sin(2 * melody)) * exp(-5 * phase)
            val envelope = min(1.0, phase * 90) * min(1.0, (20 - t) * 2)
            out.putShort(((voice * 7500 + bass * 4500) * envelope).toInt().toShort())
        }
        val tmp = File(dir, target.name + ".part")
        tmp.writeBytes(out.array())
        check(tmp.renameTo(target))
        return target
    }
}
