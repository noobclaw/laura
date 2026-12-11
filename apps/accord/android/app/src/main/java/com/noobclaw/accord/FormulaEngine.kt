package com.noobclaw.accord

import kotlinx.serialization.Serializable
import java.util.UUID
import kotlin.math.abs
import kotlin.math.pow

enum class Tier(val label: String, val layer: Int, val halfLife: Double) {
    TOP("Top", 0, 0.5), TOP_HEART("Top–heart", 0, 1.2), HEART("Heart", 1, 3.0),
    HEART_BASE("Heart–base", 2, 9.0), BASE("Base", 2, 24.0), CARRIER("Carrier", 3, 1.0)
}

val families = listOf("Citrus", "Green", "Aromatic", "Floral", "Fruity", "Spicy", "Woody",
    "Amber", "Musk", "Gourmand", "Aquatic", "Leather", "Animalic", "Powdery")
val solvents = listOf("Ethanol", "DPG", "IPM", "TEC", "Benzyl benzoate")
val flags = listOf("No flag", "Too strong", "Too weak", "Just right", "Check again")
fun newId(): String = UUID.randomUUID().toString()

@Serializable
data class Material(val id: String, val name: String, val tier: Tier, val family: String,
    val dilution: Double = 1.0, val stock: Double? = null, val cost: Double? = null,
    val limit: Double? = null, val solvent: String = "Ethanol", val odor: String = "")

@Serializable
data class Line(val ref: String, val grams: Double, val dilution: Double = 1.0,
    val solvent: String = "Ethanol", val base: Boolean = false, val flag: String = "No flag")

@Serializable
data class Formula(val id: String, val name: String, val lines: List<Line> = emptyList(),
    val parent: String? = null)

@Serializable
data class Weighed(val name: String, val grams: Double, val dilution: Double, val solvent: String)

@Serializable
data class Batch(val id: String, val name: String, val date: Long, val grams: Double,
    val notes: Map<Int, String> = emptyMap(), val cost: Double? = null, val sheet: List<Weighed> = emptyList())

@Serializable
data class Book(val materials: List<Material>, val formulas: List<Formula>,
    val batches: List<Batch> = emptyList(), val completed: Int = 0, val selected: String = "001",
    val drops: Double = 20.0, val language: String = "", val noir: Boolean = false)

data class Mix(val total: Double, val neat: Map<String, Double>, val carriers: Map<String, Double>,
    val tiers: Map<Tier, Double>, val explicitCarriers: Map<String, Double>) {
    val pure get() = neat.values.sum()
    fun percent(id: String) = if (total > 0) 100 * neat.getOrDefault(id, 0.0) / total else 0.0
    fun remaining(hours: Double): List<Double> = (0..2).map { layer ->
        tiers.entries.filter { it.key.layer == layer }.sumOf { (tier, mass) ->
            mass * 2.0.pow(-hours / tier.halfLife)
        }
    }
    // Largest remainders keep the three printed percentages at exactly 100.
    fun wholeShares(hours: Double): List<Int> {
        val exact = shares(hours)
        if (exact.all { it == 0.0 }) return listOf(0, 0, 0)
        val rounded = exact.map { it.toInt() }.toMutableList()
        val byRemainder = rounded.indices.sortedByDescending { exact[it] - rounded[it] }
        byRemainder.take(100 - rounded.sum()).forEach { rounded[it]++ }
        return rounded
    }

    fun shares(hours: Double): List<Double> {
        val mass = remaining(hours)
        val sum = mass.sum()
        return mass.map { if (sum > 0) 100 * it / sum else 0.0 }
    }
}

object FormulaEngine {
    fun drops(grams: Double, rate: Double) = grams * rate
    fun fromDrops(count: Double, rate: Double) = count / rate
    fun fromPercent(percent: Double, otherPure: Double, fraction: Double): Double? = when {
        !percent.isFinite() || percent !in 0.0..100.0 || fraction <= 0 -> null
        percent == 0.0 -> 0.0
        otherPure == 0.0 -> if (percent == 100.0) 1.0 / fraction else null
        percent == 100.0 -> null
        else -> otherPure * percent / (100 - percent) / fraction
    }

    fun mix(lines: List<Line>, book: Book): Mix {
        val materials = book.materials.associateBy { it.id }
        val formulas = book.formulas.associateBy { it.id }
        val neat = mutableMapOf<String, Double>()
        val carriers = mutableMapOf<String, Double>()
        val tiers = mutableMapOf<Tier, Double>()
        val explicitCarriers = mutableMapOf<String, Double>()
        fun <K> add(map: MutableMap<K, Double>, key: K, value: Double) {
            map[key] = map.getOrDefault(key, 0.0) + value
        }
        fun expand(line: Line, factor: Double, path: Set<String>) {
            if (!line.grams.isFinite() || line.grams <= 0) return
            val mass = line.grams * factor
            val active = mass * line.dilution.coerceIn(0.0, 1.0)
            if (mass > active) add(carriers, line.solvent, mass - active)
            if (line.base) {
                require(line.ref !in path && path.size < 6) { "Circular or excessively deep base" }
                val base = requireNotNull(formulas[line.ref])
                val weight = base.lines.sumOf { it.grams }
                require(weight > 0)
                base.lines.forEach { expand(it, active / weight, path + line.ref) }
            } else {
                val m = requireNotNull(materials[line.ref])
                if (m.tier == Tier.CARRIER) {
                    add(carriers, m.solvent, active)
                    add(explicitCarriers, m.id, active)
                } else {
                    add(neat, m.id, active)
                    add(tiers, m.tier, active)
                }
            }
        }
        lines.forEach { expand(it, 1.0, emptySet()) }
        return Mix(lines.filter { it.grams.isFinite() && it.grams > 0 }.sumOf { it.grams }, neat, carriers, tiers, explicitCarriers)
    }

    fun scale(lines: List<Line>, target: Double): List<Line> {
        val sum = lines.sumOf { it.grams }
        return if (sum <= 0) emptyList() else lines.map { it.copy(grams = it.grams * target / sum) }
    }

    data class Bottle(val lines: List<Line>, val alcohol: Double, val water: Double)
    fun bottle(lines: List<Line>, ml: Double, concentration: Double, waterShare: Double): Bottle {
        val c = concentration.coerceIn(0.0, 1.0)
        val w = waterShare.coerceIn(0.0, 0.5)
        val mass = ml * (c * 0.95 + (1 - c) * ((1 - w) * 0.789 + w))
        return Bottle(scale(lines, mass * c), mass * (1 - c) * (1 - w), mass * (1 - c) * w)
    }

    fun diff(a: Mix, b: Mix): List<Pair<String, Double>> =
        (a.neat.keys + b.neat.keys).map { it to b.percent(it) - a.percent(it) }.sortedByDescending { abs(it.second) }

    fun stockUsage(mix: Mix, book: Book): Map<String, Double> {
        val usage = (mix.neat + mix.explicitCarriers).toMutableMap()
        val catalog = book.materials.filter { it.tier == Tier.CARRIER }
        for ((solvent, mass) in mix.carriers) {
            val sources = catalog.filter { it.solvent == solvent }
            val source = sources.firstOrNull() ?: continue
            val explicit = sources.sumOf { mix.explicitCarriers.getOrDefault(it.id, 0.0) }
            val carried = (mass - explicit).coerceAtLeast(0.0)
            if (carried > 0) usage[source.id] = usage.getOrDefault(source.id, 0.0) + carried
        }
        return usage
    }

    fun cost(mix: Mix, book: Book): Double? {
        val usage = stockUsage(mix, book)
        if (abs(usage.values.sum() - mix.total) > 1e-8 * maxOf(1.0, mix.total)) return null
        var total = 0.0
        for ((id, grams) in usage) {
            val price = book.materials.first { it.id == id }.cost ?: return null
            total += grams * price
        }
        return total
    }
}
