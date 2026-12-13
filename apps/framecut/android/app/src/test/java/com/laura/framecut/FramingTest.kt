package com.laura.framecut

import org.json.JSONArray
import org.junit.Assert.*
import org.junit.Test

class FramingTest {
    @Test fun sharedVectors() {
        val file = checkNotNull(javaClass.getResourceAsStream("/framing_vectors.json"))
        val vectors = JSONArray(file.bufferedReader().use { it.readText() })
        assertEquals(15,vectors.length())
        for(i in 0 until vectors.length()) {
            val v = vectors.getJSONObject(i)
            val input = v.getJSONObject("input")
            val expected = v.getJSONObject("expected")
            val output = calculate(v.getString("kind"),input.keys().asSequence().associateWith { input.getDouble(it) })
            assertEquals(expected.length(),output.size)
            output.forEach { (k,n) -> assertEquals(v.getString("id")+"."+k,expected.getDouble(k),n,1e-7) }
        }
    }
    @Test fun formatting() {
        assertEquals("9′ 1-1/2″",measure(109.5,false,true))
        assertEquals("1′",measure(11.99,false,true))
        assertEquals("7-5/16″",measure(7.3,false))
        assertEquals("2781 mm",measure(109.5,true))
        assertEquals("191.82",decimal(Layout().n("length")))
        assertEquals("15′ 11-13/16″",Layout().display("length",false))
    }
    @Test fun archive() {
        val job=Job("階段",42L,2,listOf(Layout("roof","hip"),Layout()))
        val copy=Job.decode(org.json.JSONObject(job.encode().toString()))
        assertEquals(job,copy)
        assertEquals("Pro",copy.versions.first().cuts(false,false) { it }[1].value)
        assertEquals(4.0,copy.versions.last().stock().lumber().getValue("count"),0.0)
    }
    @Test fun projectLimitAndRevisions() {
        val d = Layout()
        var jobs = emptyList<Job>()
        for(name in listOf("One","Two","Three")) jobs = checkNotNull(Job.saving(d,name,jobs,false))
        assertNull(Job.saving(d,"Four",jobs,false))
        val edited = d.copy(values=d.values+("rise" to 100.0))
        jobs = checkNotNull(Job.saving(edited,"One",jobs,false))
        assertEquals(3,jobs.size)
        assertEquals(listOf(edited),jobs.first().versions)
        jobs = checkNotNull(Job.saving(d,"Four",jobs,true))
        jobs = checkNotNull(Job.saving(edited,"Four",jobs,true))
        assertEquals(4,jobs.size)
        assertEquals(2,jobs.first().number)
        assertEquals(listOf(edited,d),jobs.first().versions)
    }
}
