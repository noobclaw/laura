package com.laura.pooldose

import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test

class ChemTest {
    @Test fun backups() {
        val pool=Water(name="Spa, \"海\"")
        val entry=pool.copy(at=1730000000000L,v=pool.v.toMutableList().apply { set(0,3.25) })
        for(csv in listOf(false,true)) {
            val rows=listOf(pool,entry)
            assertEquals(rows,Backup.decode(Backup.encode(rows,csv)))
            assertThrows(IllegalArgumentException::class.java) { Backup.decode(Backup.encode(listOf(entry),csv)) }
            assertThrows(IllegalArgumentException::class.java) { Backup.decode(Backup.encode(listOf(pool,pool),csv)) }
        }
        assertThrows(IllegalArgumentException::class.java) { Backup.decode("[]") }
    }
    @Test fun conversions() {
        keys.indices.forEach { assertEquals(defaults[it],raw(it,display(it,defaults[it],true),true),1e-8) }
        assertEquals(.45359237,Chem.convert("lb",true).first,1e-8)
        assertEquals(29.57353,Chem.convert("fl oz",true).first,1e-6)
        assertEquals(28.349523125,Chem.convert("oz wt",true).first,1e-8)
    }
    @Test fun sharedVectors() {
        val json = javaClass.getResourceAsStream("/chemistry_vectors.json")!!.bufferedReader().use { it.readText() }
        val vectors = JSONObject(json).getJSONArray("vectors")
        assertEquals(15, vectors.length())
        var count = 0
        repeat(vectors.length()) { i ->
            val vector = vectors.getJSONObject(i)
            val checks = vector.getJSONArray("checks")
            repeat(checks.length()) { j ->
                val c = checks.getJSONObject(j)
                val args = c.getJSONArray("args")
                val a = List(args.length()) { args.getDouble(it) }
                val op = c.getString("op")
                val targets = listOf("minimum","target","slam")
                val value = when (op) {
                    "lsi","zone" -> {
                        val n = Chem.lsi(a[0],a[1],a[2],a[3],a[4],a[5])
                        if (op == "zone") Chem.zone(n).toDouble() else n
                    }
                    "carbonate" -> Chem.carbonate(a[0],a[3],a[4])
                    in targets -> Chem.targets(a[0],a[1] == 1.0)[targets.indexOf(op)].toDouble()
                    in Chem.shapes -> Chem.volume(op,a[0],a[1],a[2],a[3])
                    else -> Chem.dose(op,a[0],a[1],a[2])
                }
                assertEquals(vector.getString("id") + "/" + op,c.getDouble("expected"),value,1e-6)
                count++
            }
        }
        assertEquals(49,count)
        assertEquals(0,Chem.zone(-.3))
        assertEquals(0,Chem.zone(.3))
    }
}
