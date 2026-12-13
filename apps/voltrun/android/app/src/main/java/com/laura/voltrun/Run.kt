package com.laura.voltrun

import java.util.Locale
import kotlin.math.*
import org.json.JSONObject

val gauges = listOf("14", "12", "10", "8", "6", "4", "3", "2", "1", "1/0", "2/0", "3/0", "4/0", "250", "300", "350", "400", "500")
val amps = listOf(listOf(15, 20, 25, 0, 0, 0),
    listOf(20, 25, 30, 15, 20, 25),
    listOf(30, 35, 40, 25, 30, 35),
    listOf(40, 50, 55, 35, 40, 45),
    listOf(55, 65, 75, 40, 50, 55),
    listOf(70, 85, 95, 55, 65, 75),
    listOf(85, 100, 115, 65, 75, 85),
    listOf(95, 115, 130, 75, 90, 100),
    listOf(110, 130, 145, 85, 100, 115),
    listOf(125, 150, 170, 100, 120, 135),
    listOf(145, 175, 195, 115, 135, 150),
    listOf(165, 200, 225, 130, 155, 175),
    listOf(195, 230, 260, 150, 180, 205),
    listOf(215, 255, 290, 170, 205, 230),
    listOf(240, 285, 320, 195, 230, 260),
    listOf(260, 310, 350, 210, 250, 280),
    listOf(280, 335, 380, 225, 270, 305),
    listOf(320, 380, 430, 260, 310, 350))
val cm = listOf(4110, 6530, 10380, 16510, 26240, 41740, 52620, 66360, 83690, 105600, 133100, 167800, 211600, 250000, 300000, 350000, 400000, 500000)
val thhn = listOf(0.0097, 0.0133, 0.0211, 0.0366, 0.0507, 0.0824, 0.0973, 0.1158, 0.1562, 0.1855, 0.2223, 0.2679, 0.3237, 0.397, 0.4608, 0.5242, 0.5863, 0.7073)
val races = listOf("EMT", "IMC", "RMC", "PVC40", "PVC80")
val sizes = listOf("1/2″", "3/4″", "1″", "1-1/4″", "1-1/2″", "2″")
val areas = listOf(listOf(0.304, 0.533, 0.864, 1.496, 2.036, 3.356),
    listOf(0.342, 0.586, 0.959, 1.647, 2.225, 3.63),
    listOf(0.314, 0.549, 0.887, 1.526, 2.071, 3.408),
    listOf(0.285, 0.508, 0.832, 1.453, 1.986, 3.291),
    listOf(0.217, 0.409, 0.688, 1.237, 1.711, 2.874))
val correction = listOf(listOf(129, 120, 115),
    listOf(122, 115, 112),
    listOf(115, 111, 108),
    listOf(108, 105, 104),
    listOf(100, 100, 100),
    listOf(91, 94, 96),
    listOf(82, 88, 91),
    listOf(71, 82, 87),
    listOf(58, 75, 82),
    listOf(41, 67, 76),
    listOf(0, 58, 71),
    listOf(0, 47, 65),
    listOf(0, 33, 58),
    listOf(0, 0, 50),
    listOf(0, 0, 41),
    listOf(0, 0, 29))
val temps = listOf("60°C", "75°C", "90°C")
val modes = listOf("offset", "saddle", "stub", "rolling", "four")
val angles = listOf(10.0, 22.5, 30.0, 45.0, 60.0)

data class Run(
    val mode: Int = 0,
    val size: Int = 1,
    val race: Int = 0,
    val wire: Int = 3,
    val metal: Int = 0,
    val col: Int = 1,
    val phase: Int = 1,
    val target: Int = 3,
    val count: Int = 3,
    val ambient: Int = 30,
    val ccc: Int = 3,
    val height: Double = 6.0,
    val angle: Double = 30.0,
    val deduct: Double = 6.0,
    val radius: Double = 5.0,
    val roll: Double = 8.0,
    val width: Double = 12.0,
    val volts: Double = 240.0,
    val load: Double = 40.0,
    val feet: Double = 125.0,
    val pf: Double = 0.85,
    val eff: Double = 0.92,
    val hp: Double = 25.0
) {
    val valid get() =
        mode in 0..4 &&
            size in 0..5 &&
            race in 0..4 &&
            wire in 0..17 &&
            metal in 0..1 &&
            col in 0..2 &&
            (phase == 1 || phase == 3) &&
            (target == 3 || target == 5) &&
            count in 1..999 &&
            ambient in -50..85 &&
            ccc in 1..999 &&
            height in 0.001..1000000.0 &&
            angle in angles &&
            deduct in 0.001..1000000.0 &&
            radius in 0.001..1000000.0 &&
            roll in 0.001..1000000.0 &&
            width in 0.001..1000000.0 &&
            volts in 0.001..1000000.0 &&
            load in 0.001..1000000.0 &&
            feet in 0.001..1000000.0 &&
            pf in 0.01..1.0 &&
            eff in 0.01..1.0 &&
            hp in 0.001..1000000.0 && !(metal == 1 && wire == 0)
    val rise get() = if (mode == 3) hypot(height,roll) else height
    val travel get() = when(mode) {
        1 -> height * 2.5
        2 -> height - deduct
        else -> rise / sin(angle * PI / 180)
    }
    val shrink get() = when(mode) {
        1 -> height * 3 / 16
        2 -> deduct
        else -> rise * tan(angle * PI / 360) * (if(mode == 4) 2 else 1)
    }
    val gain get() = radius * (2 - PI / 2)
    val numerator get() = (if(phase == 1) 2.0 else 1.7320508) * (if(metal == 0) 12.9 else 21.2) * load * feet
    val drop get() = numerator / cm[wire]
    val percent get() = drop / volts * 100
    fun minCM(goal: Int) = numerator / (volts * goal / 100)
    val fill get() = count * thhn[wire] / areas[race][size] * 100
    val limit get() = when(count) { 1 -> 53; 2 -> 31; else -> 40 }
    val fits get() = fill <= limit
    val bundle get() = when {
        ccc <= 3 -> 1.0
        ccc <= 6 -> 0.8
        ccc <= 9 -> 0.7
        ccc <= 20 -> 0.5
        ccc <= 30 -> 0.45
        ccc <= 40 -> 0.4
        else -> 0.35
    }
    fun base(c: Int) = amps[wire][metal * 3 + c]
    fun factor(c: Int) = correction[max(0,(ambient - 6) / 5)][c] / 100.0
    fun adjusted(c: Int) = base(c) * bundle * factor(c)
    val kw get() = 1.7320508 * volts * load * pf / 1000
    val fla get() = hp * 746 / (1.7320508 * volts * pf * eff)
    val conduit get() = sizes[size] + " " + races[race]
    val conductor get() = wireLabel(wire) + if(metal == 0) " Cu" else " Al"
    val advanced get() = mode != 0 && mode != 2 || ambient != 30 || ccc != 3

    fun json() = JSONObject().apply {
        put("mode", this@Run.mode)
        put("size", this@Run.size)
        put("race", this@Run.race)
        put("wire", this@Run.wire)
        put("metal", this@Run.metal)
        put("col", this@Run.col)
        put("phase", this@Run.phase)
        put("target", this@Run.target)
        put("count", this@Run.count)
        put("ambient", this@Run.ambient)
        put("ccc", this@Run.ccc)
        put("height", this@Run.height)
        put("angle", this@Run.angle)
        put("deduct", this@Run.deduct)
        put("radius", this@Run.radius)
        put("roll", this@Run.roll)
        put("width", this@Run.width)
        put("volts", this@Run.volts)
        put("load", this@Run.load)
        put("feet", this@Run.feet)
        put("pf", this@Run.pf)
        put("eff", this@Run.eff)
        put("hp", this@Run.hp)
    }
    companion object {
        fun read(j: JSONObject) = Run(
            mode = j.getInt("mode"),
            size = j.getInt("size"),
            race = j.getInt("race"),
            wire = j.getInt("wire"),
            metal = j.getInt("metal"),
            col = j.getInt("col"),
            phase = j.getInt("phase"),
            target = j.getInt("target"),
            count = j.getInt("count"),
            ambient = j.getInt("ambient"),
            ccc = j.getInt("ccc"),
            height = j.getDouble("height"),
            angle = j.getDouble("angle"),
            deduct = j.getDouble("deduct"),
            radius = j.getDouble("radius"),
            roll = j.getDouble("roll"),
            width = j.getDouble("width"),
            volts = j.getDouble("volts"),
            load = j.getDouble("load"),
            feet = j.getDouble("feet"),
            pf = j.getDouble("pf"),
            eff = j.getDouble("eff"),
            hp = j.getDouble("hp")
        ).also { require(it.valid) }
    }
}
fun wireLabel(i: Int) = if(i < 13) "#" + gauges[i] + " AWG" else gauges[i] + " kcmil"
fun fmt(d: Double, places: Int = 2) = String.format(Locale.US,"%.${places}f",d)
fun inches(d: Double): String {
    val n = (abs(d) * 16).roundToLong()
    var a = n % 16
    var b = 16
    while(a > 0 && a % 2 == 0L) { a /= 2; b /= 2 }
    val whole = if(n >= 16 || a == 0L) (n / 16).toString() else ""
    return (if(d < 0) "−" else "") + whole + (if(a == 0L) "" else (if(whole.isEmpty()) "" else "-") + "$a/$b") + "″"
}
