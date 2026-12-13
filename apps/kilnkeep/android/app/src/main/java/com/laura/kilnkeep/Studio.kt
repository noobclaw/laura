package com.laura.kilnkeep

import java.util.UUID

object Studio {
    val cones = linkedMapOf(
        "06" to listOf(998, 1828, 1013, 1855),
        "05" to listOf(1031, 1888, 1044, 1911),
        "04" to listOf(1063, 1945, 1077, 1971),
        "03" to listOf(1086, 1987, 1104, 2019),
        "02" to listOf(1102, 2016, 1122, 2052),
        "01" to listOf(1119, 2046, 1138, 2080),
        "1" to listOf(1137, 2079, 1154, 2109),
        "2" to listOf(1142, 2088, 1164, 2127),
        "3" to listOf(1152, 2106, 1170, 2138),
        "4" to listOf(1162, 2124, 1183, 2161),
        "5" to listOf(1186, 2167, 1207, 2205),
        "6" to listOf(1222, 2232, 1243, 2269),
        "7" to listOf(1239, 2262, 1257, 2295),
        "8" to listOf(1249, 2280, 1271, 2320),
        "9" to listOf(1260, 2300, 1280, 2336),
        "10" to listOf(1285, 2345, 1305, 2381)
    )
    fun heat(cone: String, fast: Boolean = false): String {
        val pair = cones.getValue(cone).drop(if (fast) 2 else 0)
        return "Δ$cone · ${pair[1]}°F / ${pair[0]}°C"
    }
    private fun factor(percent: Double): Double {
        require(percent >= 0 && percent < 100)
        return 1 - percent / 100
    }
    fun wet(fired: Double, rate: Double) = fired / factor(rate)
    fun fired(wet: Double, rate: Double) = wet * factor(rate)
    fun measured(wet: Double, fired: Double): Double {
        require(wet > 0 && fired > 0 && fired <= wet)
        return (wet - fired) / wet * 100
    }
    fun volume(wet: Double, rate: Double) = wet * Math.pow(factor(rate), 3.0)
    fun scale(batch: Double, items: List<Material>): List<Double> {
        val base = items.filterNot { it.extra }.sumOf { it.parts }
        require(batch > 0 && base > 0 && base.isFinite() && items.all { it.parts.isFinite() && it.parts > 0 })
        return items.map { batch * (it.parts / if (it.extra) 100.0 else base) }
    }
    fun oz(g: Double) = g / 28.349523125
    // Ideal volume mixing, water density 1 g/mL, assumed mineral density 2.5 g/mL.
    fun water(dry: Double, sg: Double): Double {
        require(sg > 1 && sg < 2.5)
        return dry * (1 - sg / 2.5) / (sg - 1)
    }
}

val stages = listOf("thrown","trimmed","leather","bone","bisque","glazed","fired","completed")
val shapes = listOf("mug","bowl","vase","pot")
data class Material(val name: String, val parts: Double, val extra: Boolean = false)
data class Photo(val stage: String, val hash: String)
data class Record(
    val id: String = UUID.randomUUID().toString(), val kind: String = "piece",
    val name: String = "", val stage: String = "thrown", val clay: String = "",
    val wet: String = "", val fired: String = "", val base: String = "", val dip: String = "",
    val accent: String = "", val cone: String = "6", val notes: String = "", val art: String = "mug",
    val photos: List<Photo> = emptyList(), val materials: List<Material> = emptyList()
) {
    val finish get() = listOf(base,dip,accent).filter { it.isNotBlank() }.joinToString(" + ")
    val valid get() = id.isNotBlank() && name.isNotBlank() && kind in listOf("piece","recipe","log") &&
        art in shapes && cone in Studio.cones && stage in stages &&
        photos.all { it.stage in stages && it.hash.matches(Regex("[0-9a-f]{64}")) } &&
        (if (kind == "recipe") materials.any { !it.extra } && materials.all {
            it.name.isNotBlank() && it.parts > 0 && it.parts <= 1e6
        } else materials.isEmpty())
}
val blue = Record(id="blue",kind="recipe",name="Floating Blue",materials=listOf(
    Material("Nepheline Syenite",44.0),Material("Gerstley Borate",25.0),Material("Silica",19.0),
    Material("EPK Kaolin",5.0),Material("Rutile",4.0),Material("Red Iron Oxide",2.0),Material("Cobalt Oxide",1.0)))
val examples = listOf(
    Record(name="Morning Mug",stage="fired",clay="B-Mix 5",base="Celadon",dip="Oat"),
    Record(name="Tide Bowl",art="bowl",stage="glazed",clay="B-Mix 5",base="Floating Blue"),
    Record(name="Bud Vase",art="vase",stage="bisque",clay="Red Stoneware",base="Honey",dip="Shino"),
    Record(name="Ridge Planter",art="pot",clay="B-Mix 5",base="Satin White")
)
fun merged(current: List<Record>, incoming: List<Record>): List<Record> {
    val byID = current.associateBy { it.id }.toMutableMap()
    for (r in incoming) {
        val old = byID[r.id]
        if (old == null) byID[r.id] = r
        else if (old != r && byID.values.none { it.copy(id=r.id) == r }) {
            val clone = r.copy(id=UUID.randomUUID().toString())
            byID[clone.id] = clone
        }
    }
    return byID.values.toList()
}
