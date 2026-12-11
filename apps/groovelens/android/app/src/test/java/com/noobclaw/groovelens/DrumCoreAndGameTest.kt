package com.noobclaw.groovelens

import java.io.ByteArrayInputStream
import java.io.DataInputStream
import javax.xml.parsers.DocumentBuilderFactory
import org.junit.Assert.*
import org.junit.Test
import kotlin.math.*

class DrumCoreAndGameTest {
    @Test fun fftRoundTripAndFrequencyBin() {
        val original = DoubleArray(1024) { sin(2*PI*18*it/1024) }
        val re = original.copyOf(); val im = DoubleArray(re.size)
        fft(re,im)
        assertEquals(512.0,hypot(re[18],im[18]),1e-7)
        fft(re,im,true)
        assertArrayEquals(original,re,1e-9)
    }
    @Test fun harmonicPercussiveSeparationAndBeatTracking() {
        val samples = ShortArray(RATE*12) { (4500*sin(2*PI*440*it/RATE)).toInt().toShort() }
        val truth = (1..22).map { it*.5 }
        for (time in truth) {
            val start = (time*RATE).toInt()
            for (i in 0 until 600) samples[start+i] = (samples[start+i]+15000*sin(i*.9)*exp(-i/85.0)).toInt().toShort()
        }
        val result = DrumAnalysis.analyze(samples)
        assertEquals(samples.size,result.drums.size)
        assertEquals(120.0,result.chart.bpm,2.0)
        val times = result.chart.hits.map { result.chart.time(it.tick) }
        assertTrue("clicks must survive quantization",truth.count { t -> times.any { abs(it-t)<.055 } } >= truth.size*.85)
        fun energy(start: Int,count: Int) = (start until start+count).sumOf { result.drums[it].toDouble().pow(2) }/count
        assertTrue(energy(RATE,250) > energy(RATE+RATE/4,250)*4)
        assertTrue(result.chart.beats.zipWithNext().all { it.second>it.first })
    }
    @Test fun rockMixAt112BpmPreservesKickSnareAndEighthNotes() {
        val period = 60.0/112
        val beats = (0..34).map { .5+it*period }
        val truth = buildList {
            for (i in 0 until 32) {
                add(Hit(i*12,if (i%2 == 0) Piece.Kick else Piece.Snare))
                add(Hit(i*12,Piece.Hat,68)); add(Hit(i*12+6,Piece.Hat,68))
            }
        }
        val source = Chart(112.0,beats.last(),beats,truth)
        val drums = DrumSynth.render(source)
        val mix = ShortArray(drums.size) { i ->
            val t = i.toDouble()/RATE
            (drums[i] + 1400*(sin(2*PI*220*t)+sin(2*PI*277.2*t)+sin(2*PI*329.6*t))).toInt().coerceIn(-32768,32767).toShort()
        }
        val chart = DrumAnalysis.analyze(mix).chart
        assertEquals(112.0,chart.bpm,2.0)
        for ((piece,minimum) in listOf(Piece.Kick to .7,Piece.Snare to .6,Piece.Hat to .5)) {
            val reference = truth.filter { it.piece == piece }.map { source.time(it.tick) }
            val detected = chart.hits.filter { it.piece == piece }.map { chart.time(it.tick) }.toMutableList()
            val count = detected.size
            var matched = 0
            for (expected in reference) {
                val nearest = detected.minByOrNull { abs(it-expected) } ?: continue
                if (abs(nearest-expected) <= .05) { matched++; detected.remove(nearest) }
            }
            val f1 = 2.0*matched/(reference.size+count)
            assertTrue("$piece F1 = $f1",f1 > minimum)
        }
    }
    @Test fun silentInputFailsWithoutBuildingAnEmptyChart() {
        assertThrows(IllegalArgumentException::class.java) { DrumAnalysis.analyze(ShortArray(RATE*2)) }
    }
    @Test fun tickGridTripletsAndFillDensity() {
        val chart = Chart.demo(32)
        assertEquals(32,chart.bars)
        assertEquals(listOf(3,7,11,15,19,23,27,31),chart.fills)
        for (tick in 0 until chart.bars*48) {
            assertEquals(tick,chart.tick(chart.time(tick)))
            assertEquals(tick,chart.tick(chart.time(tick)+.008))
        }
        assertTrue(chart.hits.zipWithNext().all { it.first.tick<=it.second.tick })
        assertEquals(chart.hits.size,chart.hits.distinctBy { it.piece to it.tick }.size)
        assertEquals(.5/3,Chart(120.0,2.0,listOf(0.0,.5,1.0),emptyList()).time(4),1e-9)
    }
    @Test fun inclusiveWindowsChordsAndMissSweep() {
        for (sign in listOf(-1,1)) {
            for ((ms,result) in listOf(35 to Verdict.Perfect,36 to Verdict.Great,70 to Verdict.Great,71 to Verdict.Good,120 to Verdict.Good,121 to Verdict.Miss))
                assertEquals(result,Verdict.at(sign*ms))
        }
        val chart = Chart(120.0,2.0,(0..4).map { it*.5 },listOf(Hit(0,Piece.Kick),Hit(0,Piece.Hat),Hit(12,Piece.Snare),Hit(24,Piece.Ride)))
        val tap = Judge(chart,0.0,2.0)
        assertNull(tap.strike(Piece.Snare,0))
        assertEquals(Verdict.Perfect,tap.strike(Piece.Kick,0))
        assertNull(tap.strike(Piece.Kick,0))
        assertEquals(Verdict.Great,tap.strike(Piece.Snare,440))
        assertEquals(-60,tap.offsets[2])
        assertTrue(tap.sweep(1121))
        assertEquals(0,tap.combo)
        assertEquals(1.75/4,tap.accuracy,1e-9)
        val kit = Judge(chart,0.0,2.0)
        assertEquals(Verdict.Perfect,kit.strike(null,0)); assertEquals(2,kit.best)
        assertEquals(Verdict.Good,kit.strike(null,600))
        assertEquals(grade(.60),grade(kit.accuracy))
    }
    @Test fun gradesAndCumulativeLevelCurve() {
        assertEquals(listOf("S","A","B","C","D"),listOf(.95,.88,.75,.60,.599).map(::grade))
        assertEquals(0,threshold(1)); assertEquals(100,threshold(2)); assertEquals(363,threshold(3))
        for (n in 2..50) {
            assertEquals(n,level(threshold(n)))
            assertEquals(n-1,level(threshold(n)-1))
        }
        assertEquals(50,level(Int.MAX_VALUE))
        val chart = Chart.demo()
        val judge = Judge(chart,0.0,chart.duration)
        chart.hits.forEach { judge.strike(it.piece,(chart.time(it.tick)*1000).roundToInt()) }
        assertEquals(1.0,judge.accuracy,1e-9)
        assertEquals(chart.hits.size*3+150,judge.xp(1.0,true))
    }
    @Test fun midiAndMusicXmlAreReadableAndPreserveChords() {
        val chart = Chart.demo()
        assertArrayEquals(byteArrayOf(0x81.toByte(),0),ScoreExport.vlq(128))
        assertArrayEquals(byteArrayOf(0xff.toByte(),0x7f),ScoreExport.vlq(16383))
        val input = DataInputStream(ByteArrayInputStream(ScoreExport.midi(chart)))
        assertEquals(0x4d546864,input.readInt()); assertEquals(6,input.readInt())
        assertEquals(0,input.readUnsignedShort()); assertEquals(1,input.readUnsignedShort())
        assertEquals(480,input.readUnsignedShort()); assertEquals(0x4d54726b,input.readInt())
        assertEquals(input.readInt(),input.available())
        val keys = mutableListOf<Int>()
        var end = false
        while (input.available() > 0) {
            while (input.readUnsignedByte() and 128 != 0) { /* delta time */ }
            when (val status = input.readUnsignedByte()) {
                0x99 -> { keys += input.readUnsignedByte(); assertTrue(input.readUnsignedByte() in 1..127) }
                0x89 -> { input.readUnsignedByte(); assertEquals(0,input.readUnsignedByte()) }
                0xff -> {
                    val type = input.readUnsignedByte()
                    end = type == 0x2f
                    val length = input.readUnsignedByte()
                    assertEquals(length,input.skipBytes(length))
                    if (end) assertEquals(0,input.available())
                }
                else -> fail("Unexpected MIDI status $status")
            }
        }
        assertTrue(end); assertEquals(chart.hits.size,keys.size)
        assertEquals(chart.hits.map { it.key }.toSet(),keys.toSet())
        val xml = ScoreExport.musicXml(chart,"Echo & <kit>")
        val doc = DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(xml.byteInputStream())
        assertEquals("score-partwise",doc.documentElement.nodeName)
        assertEquals("Echo & <kit>",doc.getElementsByTagName("work-title").item(0).textContent)
        assertEquals(chart.bars,doc.getElementsByTagName("measure").length)
        assertEquals(chart.hits.size,doc.getElementsByTagName("unpitched").length)
        assertTrue(doc.getElementsByTagName("chord").length>0)
    }
    @Test fun threeCommittedImportsWithRefundOnFailure() {
        var used = 0
        val quota = ImportQuota { used }
        assertTrue(quota.begin(false)); assertFalse(quota.begin(false))
        quota.finish() // Decoder failure before the atomic directory rename.
        repeat(3) { assertTrue(quota.begin(false)); used++; quota.finish() }
        assertFalse(quota.begin(false))
        assertTrue(quota.begin(true)); quota.finish()
    }
}
