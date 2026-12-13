package com.laura.voltrun

import org.json.JSONArray
import org.junit.Assert.*
import org.junit.Test

class RunTest {
    @Test fun sharedCases() {
        val cases = JSONArray(javaClass.getResourceAsStream("/nec_vectors.json")!!.bufferedReader().use { it.readText() })
        assertEquals(15,cases.length())
        for(i in 0 until cases.length()) {
            val v = cases.getJSONObject(i)
            val id = v.getString("id")
            val x = v.getJSONObject("input")
            val d = Run()
            val r = d.copy(
                mode = modes.indexOf(id).coerceAtLeast(0),
                metal = if(x.optString("metal")=="Al") 1 else 0,
                wire = gauges.indexOf(x.optString("gauge","8")),
                race = races.indexOf(x.optString("race","EMT")),
                size = sizes.indexOf(x.optString("trade",sizes[1])),
                height = x.optDouble("height",d.height),
                angle = x.optDouble("angle",d.angle),
                deduct = x.optDouble("deduct",d.deduct),
                radius = x.optDouble("radius",d.radius),
                volts = x.optDouble("volts",d.volts),
                load = x.optDouble("load",d.load),
                feet = x.optDouble("feet",d.feet),
                pf = x.optDouble("pf",d.pf),
                eff = x.optDouble("eff",d.eff),
                hp = x.optDouble("hp",d.hp),
                phase = x.optInt("phase",d.phase),
                count = x.optInt("count",d.count),
                ccc = x.optInt("ccc",d.ccc),
                ambient = x.optInt("ambient",d.ambient)
            )
            assertTrue(id,r.valid)
            val actual = mapOf(
                "travel" to (r.travel),
                "shrink" to (r.shrink),
                "gain" to (r.gain),
                "drop" to (r.drop),
                "percent" to (r.percent),
                "branch" to (if (r.percent <= 3) 1.0 else 0.0),
                "total" to (if (r.percent <= 5) 1.0 else 0.0),
                "min3" to (r.minCM(3)),
                "min5" to (r.minCM(5)),
                "fill" to (r.fill),
                "limit" to (r.limit.toDouble()),
                "fits" to (if (r.fits) 1.0 else 0.0),
                "kw" to (r.kw),
                "fla" to (r.fla),
                "base60" to (r.base(0).toDouble()),
                "adjusted60" to (r.adjusted(0)),
                "base75" to (r.base(1).toDouble()),
                "adjusted75" to (r.adjusted(1)),
                "base90" to (r.base(2).toDouble()),
                "adjusted90" to (r.adjusted(2))
            )
            val expected = v.getJSONObject("expected")
            for(key in expected.keys()) assertEquals("$id $key",expected.getDouble(key),actual.getValue(key),1e-7)
        }
    }
    @Test fun edges() {
        assertEquals(35,Run(wire=3,metal=1).base(0))
        assertFalse(Run(wire=0,metal=1).valid)
        assertEquals(0.29,Run(ambient=85).factor(2),1e-10)
        assertEquals(10.0,Run(mode=3).rise,1e-9)
        assertEquals(Run().shrink*2,Run(mode=4).shrink,1e-9)
        assertFalse(Run(volts=0.0).valid)
        assertEquals(0.0,Run(ambient=56).adjusted(0),0.0)
        assertEquals(0.35,Run(ccc=41).bundle,0.0)
        assertEquals("1-5/8″",inches(1.625))
        val r = Run(mode=4,wire=17,ccc=41)
        assertEquals(r,Run.read(r.json()))
    }
}
