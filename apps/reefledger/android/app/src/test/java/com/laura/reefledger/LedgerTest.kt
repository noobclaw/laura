package com.laura.reefledger

import org.junit.Assert.*
import org.junit.Test

class LedgerTest {
    private val time = 1700000000000L
    private val seed = Ledger.seed(time)
    private val book = Ledger(seed.tanks)
    private val a = book.tanks[0]
    private val b = book.tanks[1]
    private val alk = Draft(a.id,mapOf("Alk" to "8,4"))
    private val ca = Draft(b.id,mapOf("Ca" to "430"))
    private val saved = book.session(listOf(alk,ca),"tests",time,true).next

    @Test fun bottomNavigationHasThreeTabs() {
        assertEquals(listOf("tanks", "log", "trends"), tabs)
        assertEquals(tabs.size, tabIcons.size)
    }
    @Test fun twoFreeTanksAndGating() {
        assertEquals(listOf("75g Mixed Reef","20g Frag Tank"),seed.tanks.map { it.name })
        assertTrue(seed.checked().entries.all { it.sample })
        val c = Tank(name="New",volume=10.0)
        assertThrows(IllegalArgumentException::class.java) { book.put(c,false) }
        assertEquals(3,book.put(c,true).tanks.size)
        assertEquals(2,book.remove(b.id).put(c,false).tanks.size)
        assertEquals(2,book.put(a.copy(name="Edited"),false).tanks.size)
        assertThrows(IllegalArgumentException::class.java) { book.session(listOf(alk,ca),"tests",time,false) }
    }
    @Test fun atomicBatch() {
        assertEquals(2,saved.entries.size)
        assertTrue(saved.entries.all { it.time == time })
        assertEquals(8.4,saved.latest(a.id,"Alk")!!,0.0)
        assertNull(saved.latest(b.id,"Alk"))
        assertEquals(430.0,saved.latest(b.id,"Ca")!!,0.0)
        assertThrows(IllegalArgumentException::class.java) { book.session(listOf(alk,ca.copy(fields=mapOf("pH" to "15"))),"tests",time,true) }
        assertTrue(book.entries.isEmpty())
    }
    @Test fun duplicateWindow() {
        fun warn(d: Draft, delta: Long) = saved.session(listOf(d),"tests",time+delta,false).duplicates
        assertEquals(1,warn(alk,899999).size)
        assertEquals(1,warn(alk,-899999).size)
        assertTrue(warn(alk,900000).isEmpty())
        assertTrue(warn(alk.copy(tank=b.id),0).isEmpty())
        assertTrue(warn(ca.copy(tank=a.id),0).isEmpty())
    }
    @Test fun allParametersMixedUnitsAndConfirmedDuplicate() {
        val metric = b.copy(useSG = false, fahrenheit = false, gal = false)
        val raw = listOf("1.026","77","8.4","430","1340","4.2","0.04","8.2")
        val fields = parameters.zip(raw).toMap()
        val drafts = listOf(Draft(a.id,fields),Draft(b.id,fields + mapOf("salt" to "35","temp" to "25")))
        val batch = book.put(metric,false).session(drafts,"tests",time,true).next
        assertEquals(8,batch.entries.first().values.size)
        assertEquals(25.0,batch.latest(a.id,"temp")!!,1e-12)
        assertEquals(35.0,batch.latest(b.id,"salt")!!,0.0)
        assertEquals(1.026,sg(batch.latest(a.id,"salt")!!),1e-12)
        val changed = batch.session(listOf(Draft(a.id,mapOf("Alk" to "8.7"))),"tests",time,false)
        assertEquals(1,changed.duplicates.size)
        assertEquals(8.7,changed.next.latest(a.id,"Alk")!!,0.0)
        assertEquals(8.4,batch.latest(a.id,"Alk")!!,0.0)
    }
    @Test fun conversions() {
        for (v in listOf(0.0,0.01,1.0,33.7,35.0,42.0)) {
            assertEquals(v,ppt(sg(v)),1e-10)
            assertEquals(v,gallons(liters(v)),1e-12)
            assertEquals(v,a.canonical("temp",a.display("temp",v)),1e-12)
        }
        assertEquals(1.0264,sg(35.0),0.0001)
        assertEquals(1.026,sg(ppt(1.026)),1e-12)
    }
    @Test fun eventValidationAndDelete() {
        val water = Draft(a.id,mapOf("%" to "15"))
        val result = saved.session(listOf(water),"water",time,false).next
        assertEquals("water",result.entries.last().kind)
        assertEquals(1,result.remove(a.id).entries.size)
        assertThrows(IllegalArgumentException::class.java) { saved.session(listOf(water.copy(fields=mapOf("%" to "101"))),"water",time,false) }
        assertThrows(IllegalArgumentException::class.java) { saved.session(listOf(Draft(a.id,emptyMap())),"addition",time,false) }
    }
    @Test fun csvRoundTrip() {
        val extra = seed.session(listOf(Draft(b.id,emptyMap(),"=1+1,\"reef\"\r\n珊瑚")),"addition",time,false).next
        val text = Csv.export(extra)
        assertTrue(text.contains("'=1+1"))
        assertEquals(extra,Csv.preview("\uFEFF"+text))
        assertThrows(IllegalArgumentException::class.java) { Csv.preview(text+"\"incomplete") }
        assertThrows(IllegalArgumentException::class.java) { Csv.preview(text.replace("epoch_ms","date")) }
    }
    @Test fun archiveIntegrity() {
        val pass = "long passphrase"
        val text = Backup.export(saved,pass)
        assertFalse(text.contains(a.name))
        assertEquals(saved,Backup.preview(text,pass))
        assertThrows(Exception::class.java) { Backup.preview(text,"incorrect") }
        assertThrows(Exception::class.java) { Backup.preview(text.replace("\"sha256\":\"","\"sha256\":\"AA"),pass) }
    }
    @Test fun independentArchive() {
        val text = requireNotNull(javaClass.getResourceAsStream("/archive.json")).bufferedReader().use { it.readText() }
        assertEquals(35.0, Backup.preview(text,"coral-123").latest("reef","salt")!!,0.0)
    }
}
