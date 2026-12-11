package com.laura.rootpass.core

import kotlin.math.PI

data class Pipe(val name: String, val nps: Double, val od: Double, val walls: Map<String, Double>) {
    fun bore(schedule: String) = od - 2 * walls.getValue(schedule)
    fun steelWeight(schedule: String): Double {
        val wall = walls.getValue(schedule)
        return PI * (od - wall) * wall * 12 * 0.2836
    }
    fun filledWeight(schedule: String) = steelWeight(schedule) + PI * bore(schedule) * bore(schedule) * 3 * 0.036127
    val radii: Map<String, Double> = buildMap {
        if (nps >= 0.5) put("LR", if (nps == 0.5) 1.5 else 1.5 * nps)
        if (nps >= 1) put("SR", nps)
        if (nps >= 0.75) put("3R", 3 * nps)
    }
    val freePrint get() = nps in 2.0..4.0
}

object Pipes {
    // NPS label, nominal inches, OD, Sch 10, 40, 80, 160. A dash denotes an unavailable schedule.
    private val rows = """
1/8 0.125 0.405 0.049 0.068 0.095 -
1/4 0.25 0.540 0.065 0.088 0.119 -
3/8 0.375 0.675 0.065 0.091 0.126 -
1/2 0.5 0.840 0.083 0.109 0.147 0.188
3/4 0.75 1.050 0.083 0.113 0.154 0.219
1 1 1.315 0.109 0.133 0.179 0.250
1-1/4 1.25 1.660 0.109 0.140 0.191 0.250
1-1/2 1.5 1.900 0.109 0.145 0.200 0.281
2 2 2.375 0.109 0.154 0.218 0.344
2-1/2 2.5 2.875 0.120 0.203 0.276 0.375
3 3 3.500 0.120 0.216 0.300 0.438
3-1/2 3.5 4.000 0.120 0.226 0.318 -
4 4 4.500 0.120 0.237 0.337 0.531
5 5 5.563 0.134 0.258 0.375 0.625
6 6 6.625 0.134 0.280 0.432 0.719
8 8 8.625 0.148 0.322 0.500 0.906
10 10 10.750 0.165 0.365 0.594 1.125
12 12 12.750 0.180 0.406 0.688 1.312
14 14 14.000 0.250 0.438 0.750 1.406
16 16 16.000 0.250 0.500 0.844 1.594
18 18 18.000 0.250 0.562 0.938 1.781
20 20 20.000 0.250 0.594 1.031 1.969
24 24 24.000 0.250 0.688 1.219 2.344
30 30 30.000 0.312 - - -
36 36 36.000 0.312 - - -
42 42 42.000 - - - -
48 48 48.000 - - - -
""".trim()
    val all = rows.lines().map { row ->
        val v = row.split(' ')
        val nps = v[1].toDouble()
        val walls = mutableMapOf<String, Double>()
        listOf("10", "40", "80", "160").forEachIndexed { i, schedule ->
            v[i + 3].toDoubleOrNull()?.let { walls[schedule] = it }
        }
        walls["STD"] = if (nps <= 10) walls.getValue("40") else 0.375
        walls["XS"] = if (nps <= 8) walls.getValue("80") else 0.500
        Pipe(v.first(), nps, v[2].toDouble(), walls)
    }
    fun get(name: String) = all.first { it.name == name }
    val common = setOf("1/2", "3/4", "1", "1-1/4", "1-1/2", "2", "2-1/2", "3", "4", "6", "8", "10")
    val engagement = all.zip(listOf(0.25, 0.375, 0.375, 0.5, 0.5625, 0.6875, 0.6875, 0.6875, 0.75,
        0.9375, 1.0, 1.0625, 1.125, 1.25, 1.3125, 1.4375, 1.625, 1.75)).associate { it.first.name to it.second }
}
