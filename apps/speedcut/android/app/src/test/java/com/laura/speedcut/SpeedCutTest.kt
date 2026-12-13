package com.laura.speedcut

import org.json.*
import org.junit.Assert.*
import org.junit.Test

class SpeedCutTest {
    private fun resource(name:String) = javaClass.classLoader!!.getResourceAsStream(name)!!.bufferedReader().use { it.readText() }
    @Test fun vectors() {
        val cases=JSONArray(resource("cnc_vectors.json"))
        val catalog=Catalog(JSONObject(resource("catalog.json")))
        assertEquals(15,cases.length())
        repeat(cases.length()) { i ->
            val c=cases.getJSONObject(i)
            val v=c.getJSONObject("input")
            val e=c.getJSONObject("expected")
            fun n(k:String)=v.getDouble(k)
            fun checkValue(k:String,a:Double)=assertEquals(c.getString("id")+" "+k,e.getDouble(k),a,1e-8)
            when(c.getString("kind")) {
                "cut" -> {
                    val cut=Cut(v.getInt("mode"),v.getBoolean("metric"),n("speed"),n("chip"),n("d"),n("z"),n("doc"),n("woc"),v.getBoolean("thin"))
                    val r=cut.solve(Machine("Test",n("maxRPM"),n("maxHP"),n("torque")),k=n("k"))
                    checkValue("rpm",r.rpm)
                    checkValue("feed",r.feed)
                    checkValue("mrr",r.mrr)
                    checkValue("factor",r.factor)
                    checkValue("power",r.power)
                    checkValue("displayPower",r.displayPower)
                    checkValue("rpmLimited",if(r.rpmLimited) 1.0 else 0.0)
                    checkValue("powerLimited",if(r.powerLimited) 1.0 else 0.0)
                }
                "thread" -> {
                    val t=catalog.threads.single { it.name==c.getString("id") }
                    checkValue("pitchDiameter",t.pd)
                    checkValue("minor",t.minor)
                    if(t.pipe) checkValue("drill",t.drill)
                    else for(p in listOf(50,75)) {
                        checkValue("cut$p",t.tap(p,false))
                        checkValue("form$p",t.tap(p,true))
                    }
                }
                "bolt" -> bolts(v.getInt("count"),n("d"),n("x"),n("y"),n("start")).forEachIndexed { j,point ->
                    checkValue("x$j",point.first)
                    checkValue("y$j",point.second)
                }
                else -> fail("Unknown fixture")
            }
        }
    }
    @Test fun boundaries() {
        assertFalse(Cut(d=0.0).valid)
        assertFalse(Cut(z=1.5).valid)
        assertFalse(Cut(woc=.6).valid)
        val c=Cut(thin=true)
        val machine=Machine("Test",8100.0,1.0)
        assertEquals(c.chip,c.units(true).units(false).chip,1e-12)
        assertEquals(1.0,c.copy(woc=.25).solve(machine).factor,0.0)
        assertEquals(1.0,c.solve(machine,false).scale,0.0)
        assertEquals(c,Cut.read(c.json()))
    }
}
