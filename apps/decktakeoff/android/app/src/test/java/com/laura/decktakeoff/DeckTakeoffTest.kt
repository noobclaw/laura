package com.laura.decktakeoff

import org.junit.Assert.*
import org.junit.Test
import org.json.JSONObject

class DeckTakeoffTest {
    private val d = Deck()
    private val first = DeckRevision("Miller",1,d)
    @Test fun sharedVectors() {
        val data=javaClass.getResourceAsStream("/takeoff.json")!!.bufferedReader().use { it.readText() }
        val vectors=org.json.JSONArray(data)
        assertEquals(36,vectors.length())
        repeat(vectors.length()) { index ->
            val vector=vectors.getJSONObject(index)
            val input=vector.getJSONObject("inputs")
            val d=Deck(defaults + input.keys().asSequence().associateWith { input.getInt(it) })
            val rev=DeckRevision("Vector",1,d)
            rev.verify(rev.lines)
            assertEquals(List(9) { vector.getJSONArray("qty").getInt(it) },rev.lines.map { it.qty })
            assertEquals(vector.getLong("total"),rev.total)
        }
    }
    @Test fun fullOrder() {
        assertEquals(30,d.rows)
        assertEquals(listOf(33,16,4,2,6,6,10,32,496),first.lines.map { it.qty })
        assertEquals(581820L,first.total)
        val r=DeckRevision("Miller",2,d.set("tax",825).set("markup",1000))
        assertEquals(58182L,r.markup)
        assertEquals(52800L,r.tax)
        assertEquals(692802L,r.total)
        assertEquals(960,d.set("fastener",1).lines().last().qty)
        assertEquals(11,d.set("spacing",24).joists)
        assertEquals(21,d.set("spacing",12).joists)
        assertEquals(6,d.set("ply",3).lines()[2].qty)
        assertEquals(4,d.set("left",0).set("right",0).lines()[6].qty)
    }
    @Test fun stockAndSeams() {
        val base=d.set("waste",0)
        assertEquals(60,base.set("stock",12).lines().first().qty)
        assertEquals(38,base.set("stock",16).lines().first().qty)
        assertEquals(42,base.set("stock",16).set("waste",1000).lines().first().qty)
        assertEquals(527,base.set("stock",16).lines().last().qty)
        assertEquals(15,base.set("length",10*FT).lines().first().qty)
        assertEquals(30,base.set("length",10*FT+1).lines().first().qty)
        assertEquals(12,base.set("direction",1).joists)
        assertEquals(43,base.set("direction",1).rows)
    }
    @Test fun revisionsAndPriceOnlyChange() {
        val second=DeckRevision("Miller",2,d.set("spacing",12).set("boards",8600))
        val diff=second.changes(first)
        assertEquals(5,diff.single { it.key=="joists" }.quantity)
        assertEquals(3300L,diff.single { it.key=="boards" }.dollars)
        assertEquals(32775L,second.total-first.total)
        assertEquals(second.total-first.total,diff.sumOf { it.dollars })
        assertEquals(581820L,first.total)
        val screw=DeckRevision("Miller",3,d.set("fastener",1))
        assertEquals(listOf(-496,960),screw.changes(first).map { it.quantity })
    }
    @Test fun lockedExportAndArchive() {
        first.verify(first.lines)
        assertTrue(first.lines[2].spec.contains("2×10"))
        for(key in listOf("beam","joist","post","ply","spacing","stock","height","gap","boardWidth")) {
            val n=mapOf("ply" to 3,"spacing" to 24,"stock" to 16,"height" to FT,"gap" to INCH,"boardWidth" to 4*INCH)[key] ?: 0
            assertThrows(IllegalStateException::class.java) { first.verify(d.set(key,n).lines()) }
        }
        val saved=JSONObject(encodeRevision(first).toString())
        assertEquals(first,decodeRevision(saved))
        saved.getJSONArray("lines").getJSONObject(2).put("spec","2×8")
        assertThrows(IllegalStateException::class.java) { decodeRevision(saved) }
    }
    @Test fun unitsAndValidation() {
        for(n in listOf(FT,FT*16+INCH*7+3175,4712345,FT*100)) {
            assertEquals(n,parseNumber(num(n,M),M))
            assertEquals(n,n/FT*FT+parseNumber(num(n%FT,INCH),INCH)!!)
            val x=d.set("length",n)
            assertEquals(x,x.copy(metric=true).copy(metric=false))
        }
        assertTrue(DeckRevision("Miller",2,d.copy(metric=true)).changes(first).isEmpty())
        assertNull(parseNumber("-1",100))
        assertEquals(123,parseNumber("1,23",100))
        assertThrows(IllegalArgumentException::class.java) { d.set("length",0) }
    }
}
