package com.noobclaw.groovelens

import java.io.ByteArrayOutputStream
import java.io.DataOutputStream
import kotlin.math.*

object ScoreExport {
    fun vlq(value: Int): ByteArray {
        require(value >= 0)
        var n = value
        val bytes = mutableListOf((n and 127).toByte())
        while (n >= 128) { n = n ushr 7; bytes.add(((n and 127) or 128).toByte()) }
        return bytes.reversed().toByteArray()
    }
    private data class Event(val tick: Int,val priority: Int,val bytes: ByteArray)
    fun midi(chart: Chart): ByteArray {
        val events = mutableListOf<Event>()
        chart.beats.zipWithNext().forEachIndexed { i,(a,b) ->
            val micros = ((b-a)*1_000_000).roundToInt().coerceIn(1,0xffffff)
            events += Event(i*480,0,byteArrayOf(0xff.toByte(),0x51,3,(micros shr 16).toByte(),(micros shr 8).toByte(),micros.toByte()))
        }
        events += Event(0,0,byteArrayOf(0xff.toByte(),0x58,4,4,2,24,8))
        val origin = (chart.beats.first()*chart.bpm*8).roundToInt().coerceAtLeast(0)
        for (hit in chart.hits) {
            val start = origin+hit.tick*40
            events += Event(start,2,byteArrayOf(0x99.toByte(),hit.key.toByte(),hit.velocity.toByte()))
            events += Event(start+30,1,byteArrayOf(0x89.toByte(),hit.key.toByte(),0))
        }
        val track = ByteArrayOutputStream()
        var previous = 0
        for (event in events.sortedWith(compareBy<Event> { it.tick }.thenBy { it.priority })) {
            track.write(vlq(event.tick-previous)); track.write(event.bytes); previous = event.tick
        }
        track.write(byteArrayOf(0,0xff.toByte(),0x2f,0))
        val result = ByteArrayOutputStream()
        DataOutputStream(result).use {
            it.writeBytes("MThd"); it.writeInt(6); it.writeShort(0); it.writeShort(1); it.writeShort(480)
            it.writeBytes("MTrk"); it.writeInt(track.size()); track.writeTo(it)
        }
        return result.toByteArray()
    }
    private fun escape(s: String) = s.replace("&","&amp;").replace("<","&lt;").replace(">","&gt;")
    fun musicXml(chart: Chart,title: String): String = buildString {
        append("""<?xml version="1.0" encoding="UTF-8"?><score-partwise version="4.0"><work><work-title>""")
        append(escape(title)); append("""</work-title></work><part-list><score-part id="P1"><part-name>Drums</part-name>""")
        val keys = (Piece.entries.map { it.midi to it.name } + (46 to "Open hi-hat"))
        for ((key,name) in keys) append("""<score-instrument id="I$key"><instrument-name>$name</instrument-name></score-instrument>""")
        for ((key,_) in keys) append("""<midi-instrument id="I$key"><midi-channel>10</midi-channel><midi-unpitched>${key+1}</midi-unpitched></midi-instrument>""")
        append("""</score-part></part-list><part id="P1">""")
        val bars = chart.hits.groupBy { it.bar }
        for (bar in 0 until chart.bars) {
            append("""<measure number="${bar+1}">""")
            if (bar == 0) append("""<attributes><divisions>12</divisions><time><beats>4</beats><beat-type>4</beat-type></time><clef><sign>percussion</sign><line>2</line></clef></attributes><sound tempo="${chart.bpm}"/>""")
            val groups = bars[bar].orEmpty().groupBy { it.tick % 48 }.toSortedMap()
            val ticks = groups.keys.toList()
            val rest = ticks.firstOrNull() ?: 48
            if (rest > 0) append("<note><rest/><duration>$rest</duration><voice>1</voice></note>")
            for ((index,tick) in ticks.withIndex()) {
                groups.getValue(tick).forEachIndexed { chord,hit ->
                    append("<note>"); if (chord > 0) append("<chord/>")
                    val step = listOf("F","C","G","D","F","A")[hit.piece.ordinal]
                    val octave = if (hit.piece == Piece.Kick) 4 else 5
                    append("<unpitched><display-step>$step</display-step><display-octave>$octave</display-octave></unpitched>")
                    append("""<duration>${(ticks.getOrNull(index+1) ?: 48)-tick}</duration><instrument id="I${hit.key}"/><voice>1</voice>""")
                    val head = when { hit.open -> "circle-x"; hit.piece in listOf(Piece.Hat,Piece.Ride,Piece.Crash) -> "x"; else -> "normal" }
                    append("""<notehead parentheses="${if (hit.ghost) "yes" else "no"}">$head</notehead></note>""")
                }
            }
            append("</measure>")
        }
        append("</part></score-partwise>")
    }
}
