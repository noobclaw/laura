package com.laura.piperule

import org.json.JSONArray
import org.junit.Assert.*
import org.junit.Test

class CalculationTest {
    private fun resource(file: String) = javaClass.getResourceAsStream("/$file")!!.bufferedReader().use { it.readText() }

    @Test fun golden() {
        val fixtures = JSONArray(resource("golden_test_cases.json"))
        val pipes = Pipe.catalog(resource("asme_pipe_specs.json"))
        val math = ImperialMathEngine
        val geo = PipeCalculations
        assertEquals(15,fixtures.length())
        repeat(fixtures.length()) { i ->
            val c = fixtures.getJSONObject(i)
            val args = c.getJSONArray("args")
            val a = args.getDouble(0)
            val b = args.getDouble(1)
            val z = args.optDouble(2)
            val d = args.optInt(3)
            val actual = when (val kind = c.getString("kind")) {
                "add","subtract","multiply","divide" -> {
                    val e = c.getJSONArray("entry")
                    val op = mapOf("add" to "+","subtract" to "−","multiply" to "×","divide" to "÷").getValue(kind)
                    val result = math.parse(e.getString(0)).apply(op, math.parse(e.getString(1)))
                    listOf(result.value)
                }
                "round" -> listOf(math.round(a,b.toInt()),math.mm(a,b.toInt()))
                "offset" -> {
                    val g = geo.offset(a,b,pipes.first { it.nps == z }.take(b,false))
                    if (i == 6) assertEquals("4′ 6-3/8″",math.format(g.cut,d))
                    listOf(g.rise,g.travel,g.take,g.cut,math.round(g.travel,d),math.round(g.cut,d),math.mm(g.cut,d))
                }
                "rolling" -> {
                    val g = geo.rolling(a,b,z,pipes.first { it.nps == d.toDouble() }.take(z,false))
                    listOf(g.rise,g.travel,g.cut)
                }
                "cutback" -> geo.cutback(a,b)
                "coping" -> geo.coping(a,b,z.toInt()).flatMap { it.toList() }
                "slope" -> geo.slope(a,b)
                "stair" -> geo.stair(a,b,z)
                "rafter" -> listOf(geo.rafter(a,b))
                else -> error(kind)
            }
            val expected = c.getJSONArray("expected")
            assertEquals(expected.length(),actual.size)
            actual.forEachIndexed { j,result -> assertEquals("case $i/$j",expected.getDouble(j),result,1e-9) }
        }
    }
    @Test fun gates() {
        val list=mutableListOf(1,2,3)
        assertFalse(Access.canSave(false,list.size))
        list.removeAt(1)
        assertTrue(Access.canSave(false,list.size))
        assertTrue(Access.canSave(true,5000))
        assertFalse(Access.canUse(false,4.0,80))
        assertTrue(Access.canUse(false,4.0,40))
        assertTrue(Access.locked(2,0))
        assertFalse(Access.locked(4,0))
        assertTrue(Access.locked(4,1))
    }
    @Test fun fractions() {
        assertEquals(44.5,ImperialMathEngine.mm(1.75,16),0.0)
        assertEquals(-44.5,ImperialMathEngine.mm(-1.75,16),0.0)
        assertEquals(-0.125,ImperialMathEngine.parse("-1/16").rounded(8),0.0)
        assertTrue(runCatching { ImperialMathEngine.parse("1/0") }.isFailure)
        assertEquals(1.0,ImperialMathEngine.parse("1/3").apply("×",ImperialMathEngine.parse("3")).value,0.0)
    }
    @Test fun boundaries() {
        assertTrue(runCatching {PipeCalculations.offset(42.0,90.0,2.5)}.isFailure)
        assertTrue(runCatching {PipeCalculations.coping(4.0,8.0,16)}.isFailure)
        for(n in listOf(8,12,16,32)) {
            val stations=PipeCalculations.coping(8.0,4.0,n)
            assertEquals(n,stations.size)
            assertEquals(stations[n/4].second,stations[n*3/4].second,1e-10)
        }
        val records=Pipe.catalog(resource("asme_pipe_specs.json"))
        assertEquals(21,records.size)
        assertEquals(4.026,records[9].od-2*records[9].wall.getValue(40),1e-9)
        assertEquals(2.5,records[9].take(45.0,false),0.0)
        assertEquals(6.0,records[9].take(90.0,false),0.0)
    }
}
