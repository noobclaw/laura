package com.laura.framecut

import kotlin.math.*

typealias Inputs = Map<String, Double>
val defaults = mapOf("rise" to 109.5, "tread" to 10.5, "target" to 7.25, "thickness" to 1.0, "flush" to 0.0, "pitch" to 6.0, "span" to 288.0, "ridge" to 1.5, "overhang" to 12.0, "spacing" to 16.0, "seat" to 3.5, "depth" to 7.25, "width" to 36.0, "nominal" to 2.0, "boardWidth" to 12.0, "stock" to 192.0, "count" to 12.0, "waste" to 0.0)
val minimum = mapOf("rise" to 24.0, "tread" to 7.0, "target" to 4.0, "thickness" to 0.0, "flush" to 0.0, "pitch" to 1.0, "span" to 24.0, "ridge" to 0.0, "overhang" to 0.0, "spacing" to 12.0, "seat" to 1.0, "depth" to 3.0, "width" to 12.0, "nominal" to 1.0, "boardWidth" to 1.0, "stock" to 1.0, "count" to 1.0, "waste" to 0.0)
val maximum = mapOf("rise" to 360.0, "tread" to 18.0, "target" to 12.0, "thickness" to 3.0, "flush" to 1.0, "pitch" to 24.0, "span" to 1440.0, "ridge" to 8.0, "overhang" to 120.0, "spacing" to 48.0, "seat" to 8.0, "depth" to 24.0, "width" to 600.0, "nominal" to 16.0, "boardWidth" to 48.0, "stock" to 3000.0, "count" to 9999.0, "waste" to 1.0)
val modes = listOf("common","hip","valley","jack")

fun calculate(kind: String, x: Inputs): Inputs {
    fun v(key: String) = x.getValue(key)
    if (kind == "stair") {
        val risers = max(2.0, floor(v("rise") / v("target") + 0.5))
        val riser = v("rise") / risers
        val treads = risers - 1.0 + v("flush")
        val run = treads * v("tread")
        val unit = hypot(riser, v("tread"))
        val length = unit * risers
        val angle = atan2(riser, v("tread")) * 180.0 / PI
        val seatAngle = 90.0 - angle
        val throat = 11.25 - riser * v("tread") / unit
        val ok = riser <= 7.75 && v("tread") >= 10.0 && throat >= 3.5
        val pass = if (ok) 1.0 else 0.0
        val comfort = 2.0 * riser + v("tread")
        val bottom = riser - v("thickness")
        return mapOf("risers" to risers, "riser" to riser, "treads" to treads, "run" to run, "unit" to unit, "length" to length, "angle" to angle, "seatAngle" to seatAngle, "throat" to throat, "pass" to pass, "comfort" to comfort, "bottom" to bottom)
    }
    if (kind == "roof") {
        val p = v("pitch")
        val run = (v("span") - v("ridge")) / 2.0
        val unit = hypot(12.0, p)
        val common = run / 12.0 * unit
        val tail = v("overhang") / 12.0 * unit
        val total = common + tail
        val angle = atan2(p, 12.0) * 180.0 / PI
        val seatAngle = 90.0 - angle
        val hipUnit = sqrt(288.0 + p * p)
        val hipRun = run * sqrt(2.0)
        val hip = run / 12.0 * hipUnit
        val jack = v("spacing") / 12.0 * unit
        val seatCut = v("seat")
        val heel = seatCut * p / 12.0
        val hap = v("depth") * unit / 12.0 - heel
        return mapOf("run" to run, "unit" to unit, "common" to common, "tail" to tail, "total" to total, "angle" to angle, "seatAngle" to seatAngle, "hipUnit" to hipUnit, "hipRun" to hipRun, "hip" to hip, "jack" to jack, "seatCut" to seatCut, "heel" to heel, "hap" to hap)
    }
    val count = max(3.0, ceil(v("width") / 16.0) + 1.0)
    val boardFeet = v("nominal") * v("boardWidth") * v("feet") / 12.0
    val estimate = count * boardFeet * (1.0 + v("waste") * 0.1)
    return mapOf("count" to count, "boardFeet" to boardFeet, "estimate" to estimate)
}
