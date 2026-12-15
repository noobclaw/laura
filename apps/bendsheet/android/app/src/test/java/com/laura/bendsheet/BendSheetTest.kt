package com.laura.bendsheet

import org.junit.Assert.*
import org.junit.Test
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import kotlin.math.PI
import kotlin.math.sqrt

class BendSheetTest {
    private val p=Part(t=2.0,r=3.0,k=0.5,legs=listOf(40.0,60.0))
    private fun near(want:Double,actual:Double)=assertEquals(want,actual,1e-9)

    @Test fun allowanceSetbackDeductionFlatAndStop() {
        val g=p.pattern()!!
        val b=g.bends.single()
        near(2*PI,b.ba)
        near(5.0,b.ossb)
        near(10-2*PI,b.bd)
        near(90+2*PI,g.flat)
        near(35+PI,g.lines.single())
        near(g.flat,g.straight.sum()+b.ba)
    }
    @Test fun mixedAngleCumulativeCentersAndDirections() {
        val q=p.copy(profile=4,legs=listOf(40.0,60.0,30.0),angles=listOf(90.0,-60.0))
        val g=q.pattern()!!
        val bd1=10-2*PI
        val bd2=10/sqrt(3.0)-4*PI/3
        near(130-bd1-bd2,g.flat)
        near(40-bd1/2,g.lines[0])
        near(100-bd1-bd2/2,g.lines[1])
        val u=p.preset(1); val z=p.preset(2)
        near(u.pattern()!!.flat,z.pattern()!!.flat)
        assertTrue(u.section(u.pattern()!!).last().y>z.section(z.pattern()!!).last().y)
        profiles.indices.forEach { assertNotNull(p.preset(it).pattern()) }
    }
    @Test fun solveRealTestBlank() {
        for(angle in listOf(30.0,90.0,125.0)) {
            val q=p.copy(k=0.412,angles=listOf(angle))
            val g=q.pattern()!!
            val result=solve(g.flat,40.0,60.0,2.0,3.0,angle)!!
            near(g.bends[0].bd,result.bd)
            near(g.bends[0].ba,result.ba)
            near(0.412,result.k)
        }
    }
    @Test fun rejectOverlappingSetbacksAndBadCoupons() {
        assertNull(p.copy(legs=listOf(1.0,5.0)).pattern())
        assertNull(p.copy(angles=listOf(180.0)).pattern())
        assertNull(p.copy(angles=listOf(0.0)).pattern())
        assertNull(p.copy(k=1.5).pattern())
        assertNull(solve(1.0,40.0,60.0,2.0,3.0,90.0))
        assertNull(solve(90.0,40.0,60.0,0.0,3.0,90.0))
    }
    @Test fun presentationNeverRewritesMillimeters() {
        val value=parseValue("11-7/16",25.4)!!
        near(11.4375*25.4,value)
        assertEquals("11-7/16″",fraction(value))
        near(value,parseValue(fraction(value),25.4)!!)
        near(25.4/32,parseValue("1/32",25.4)!!)
        near(1.5*25.4,parseValue("1 1/2",25.4)!!)
        assertNull(parseValue("1/0",25.4))
        val q=p.copy(width=290.510021763)
        val raw=q.width.toBits()
        val original=dxf(q,true)
        repeat(200){
            val metric=it%2==0
            val presented=if(metric) fmt(q.width/scale(metric)) else fraction(q.width)
            assertEquals(if(metric) "290.51" else "11-7/16″",presented)
        }
        assertTrue(dxf(q,false).contains(fmt(q.width/25.4,9)))
        assertEquals(original,dxf(q,true))
        assertEquals(raw,q.width.toBits())
        near(1.5875,thickness(1,16))
        near(1.51892,thickness(0,16))
    }
    @Test fun dxfPairsLayersCoordinatesAndScale() {
        val q=p.preset(1)
        for(metric in listOf(true,false)){
            val data=dxf(q,metric)
            assertTrue(data.all { it.code<128 })
            val lines=data.trimEnd().split("\r\n")
            assertEquals(0,lines.size%2)
            val pairs=lines.chunked(2).map { it.first().toInt() to it.last() }
            assertEquals(0 to "EOF",pairs.last())
            assertTrue(pairs.contains(1 to "AC1009"))
            assertEquals(70 to (if(metric) "4" else "1"),pairs[pairs.indexOf(9 to "\$INSUNITS")+1])
            assertTrue(pairs.contains(6 to "DASHED"))
            for((layer,n) in mapOf("CUT" to 4,"BEND" to 2,"CHECK" to 3))
                assertEquals(n,pairs.count { it==(8 to layer) })
            val b=pairs.indexOf(8 to "BEND")
            near(q.pattern()!!.lines.first()/scale(metric),pairs[b+1].second.toDouble())
            val check=pairs.indexOf(8 to "CHECK")
            near(100/scale(metric),pairs[check+4].second.toDouble())
        }
    }
    @Test fun persistedRevisionsDiffAndEntitlements() {
        var lib=Library()
        for(name in listOf("a","b","c")) lib=lib.saving(name,p,false)!!
        assertNull(lib.saving("d",p,false))
        assertNull(lib.saving("a",p.preset(1),false))
        val next=p.copy(k=0.4,legs=listOf(42.0,60.0))
        lib=lib.saving("a",next,false)!!
        val restored=Json.decodeFromString<Library>(Json.encodeToString(lib))
        assertEquals(lib,restored)
        assertEquals(listOf(p,next),restored.jobs.first().versions)
        val d=diff(p,next)
        near(2-PI*0.1,d.flat)
        near(-0.1,d.k)
        near(2-PI*0.05,d.lines.first()!!)
        assertNull(diff(p,p.preset(1)).lines[1])
        assertNotNull(lib.saving("d",p.preset(3),true))
        assertEquals("Amada",lib.cards.first().applyTo(p).press)
    }
}
