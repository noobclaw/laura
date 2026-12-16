package com.laura.reefledger

import kotlinx.serialization.Serializable
import java.util.UUID
import kotlin.math.abs
import kotlin.math.sqrt

val parameters = listOf("salt", "temp", "Alk", "Ca", "Mg", "NO3", "PO4", "pH")
val modes = listOf("tests", "water", "addition", "equipment")
val gear = listOf("light", "skimmer", "pump", "doser")
const val DAY = 86400000L
fun uid() = UUID.randomUUID().toString()
fun canAdd(count: Int, pro: Boolean) = pro || count < 2
fun liters(gal: Double) = gal * 3.785411784
fun gallons(l: Double) = l / 3.785411784

// UNESCO EOS-80, atmospheric pressure, SG referenced to water at 25 °C.
fun sg(ppt: Double) = 1 + ppt * (0.7592382734375 - 0.004202035 * sqrt(ppt) + 0.00048314 * ppt) / 997.0479575078125
fun ppt(sgValue: Double): Double {
    require(sgValue in 1.0..sg(100.0))
    var low = 0.0
    var high = 100.0
    repeat(64) {
        val x = (low + high) / 2
        if (sg(x) < sgValue) low = x else high = x
    }
    return low
}
fun number(s: String): Double {
    val clean = s.trim().replace(',', '.')
    require(clean.matches(Regex("""-?(?:\d+\.?\d*|\.\d+)""")))
    return clean.toDouble().also { require(it.isFinite()) }
}

@Serializable
data class Tank(
    val id: String = uid(), val name: String = "", val volume: Double = 0.0,
    val gal: Boolean = true, val useSG: Boolean = true, val fahrenheit: Boolean = true,
    val hardware: List<String> = List(4) { "" }
) {
    fun unit(key: String) = when (key) {
        "volume" -> if (gal) "gal" else "L"
        "salt" -> if (useSG) "SG" else "ppt"
        "temp" -> if (fahrenheit) "°F" else "°C"
        "Alk" -> "dKH"
        "pH" -> ""
        else -> "ppm"
    }
    fun display(k: String, n: Double) = when {
        k == "volume" && gal -> gallons(n)
        k == "salt" && useSG -> sg(n)
        k == "temp" && fahrenheit -> n * 1.8 + 32
        else -> n
    }
    fun canonical(k: String, n: Double) = when {
        k == "volume" && gal -> liters(n)
        k == "salt" && useSG -> ppt(n)
        k == "temp" && fahrenheit -> (n - 32) / 1.8
        else -> n
    }
}

@Serializable
data class Entry(
    val id: String = uid(), val tank: String, val time: Long, val kind: String = "tests",
    val values: Map<String, Double> = emptyMap(), val note: String = "", val sample: Boolean = false
)
data class Draft(val tank: String, val fields: Map<String, String>, val note: String = "")
data class Session(val next: Ledger, val duplicates: Set<String>)

@Serializable
data class Ledger(val tanks: List<Tank>, val entries: List<Entry> = emptyList()) {
    fun checked(): Ledger {
        val ids = tanks.map { it.id }.toSet()
        require(ids.size == tanks.size && entries.map { it.id }.toSet().size == entries.size)
        tanks.forEach {
            require(it.id.isNotBlank() && it.id.length <= 64 && it.name.isNotBlank() && it.name.length <= 100)
            require(it.volume.isFinite() && it.volume > 0 && it.volume <= 1e9)
            require(it.hardware.size == 4 && it.hardware.all { h -> h.length <= 200 })
        }
        entries.forEach { e ->
            require(e.id.isNotBlank() && e.id.length <= 64 && e.tank in ids && e.time in 1..253402300799999L)
            require(e.kind in modes && e.note.length <= 500)
            when (e.kind) {
                "tests" -> require(e.values.isNotEmpty() && parameters.containsAll(e.values.keys))
                "water" -> require(e.values.keys == setOf("%") && e.values.getValue("%") > 0)
                else -> require(e.note.isNotBlank() && e.values.isEmpty())
            }
            e.values.forEach { (key, v) ->
                require(v.isFinite() && when (key) {
                    "pH" -> v in 0.0..14.0
                    "temp" -> v in -50.0..100.0
                    "salt", "%" -> v in 0.0..100.0
                    else -> v in 0.0..1e6
                })
            }
        }
        return this
    }

    fun put(t: Tank, pro: Boolean): Ledger {
        val exists = tanks.any { it.id == t.id }
        require(exists || canAdd(tanks.size, pro))
        return copy(tanks = if (exists) tanks.map { if (it.id == t.id) t else it } else tanks + t).checked()
    }

    fun remove(id: String) = Ledger(tanks.filterNot { it.id == id }, entries.filterNot { it.tank == id })
    fun latest(id: String, key: String) = entries.asReversed().asSequence().filter { it.tank == id && key in it.values }
        .maxByOrNull { it.time }?.values?.get(key)

    fun session(drafts: List<Draft>, kind: String, at: Long, pro: Boolean): Session {
        require(drafts.isNotEmpty() && (pro || drafts.size == 1) && drafts.distinctBy { it.tank }.size == drafts.size)
        val warnings = mutableSetOf<String>()
        val batch = drafts.map { d ->
            val t = tanks.first { it.id == d.tank }
            val values = d.fields.filterValues { it.isNotBlank() }.mapValues { (k, v) -> t.canonical(k, number(v)) }
            entries.filter { it.tank == t.id && !it.sample && abs(it.time - at) < 900000L }.forEach { old ->
                values.keys.intersect(old.values.keys).forEach { warnings.add(t.name + " · " + it) }
            }
            Entry(tank = t.id, time = at, kind = kind, values = values, note = d.note.trim())
        }
        return Session(copy(entries = entries + batch).checked(), warnings)
    }

    companion object {
        fun seed(now: Long): Ledger {
            val tanks = listOf(
                Tank(name = "75g Mixed Reef", volume = liters(75.0), hardware = listOf("2 × Radion XR15","Reef Octopus 150","Vectra M2","DOS")),
                Tank(name = "20g Frag Tank", volume = liters(20.0), hardware = listOf("AI Prime 16HD","Tunze 9001","Sicce 1.0","Kamoer X1"))
            )
            val history = tanks.flatMapIndexed { i, tank ->
                (0..28).map { d ->
                    val alk = 8.4 - d * .01 + .11 * kotlin.math.sin(d * .8)
                    val po4 = .04 + d * .0009 + .008 * kotlin.math.sin(d * .5)
                    Entry(tank = tank.id, time = now - (d+1)*DAY, sample = true, values =
                        parameters.zip(listOf(35.0-i, 25.6666666667, alk, 430.0, 1340.0, 4.2, po4, 8.2)).toMap())
                } + Entry(tank = tank.id, time = now - 19*DAY, kind = "water", values = mapOf("%" to 15.0), sample = true) +
                    Entry(tank = tank.id, time = now - 9*DAY, kind = "equipment", note = "GFO", sample = true)
            }
            return Ledger(tanks, history)
        }
    }
}
