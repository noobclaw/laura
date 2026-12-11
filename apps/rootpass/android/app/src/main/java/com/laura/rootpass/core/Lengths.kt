package com.laura.rootpass.core

import java.util.Locale
import kotlin.math.*

object Lengths {
    private const val decimal = "(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)"
    private val metric = Regex("($decimal)\\s*(mm|cm|m)")
    private val imperial = Regex("""(?:(\d+(?:\.\d+)?)\s*'\s*-?\s*)?(?:($decimal)(?:[-\s]+(?=\d+/)|(?=\s*(?:in|")?$)))?(?:(\d+)/(\d+))?\s*(?:in|")?""")
    fun parse(raw: String): Double? {
        val input = raw.trim().lowercase(Locale.ROOT).replace(',', '.').replace('′', '\'')
            .replace('’', '\'').replace('″', '"').replace('”', '"').replace('“', '"').replace('‘', '\'')
        val body = input.removePrefix("-")
        val m = metric.matchEntire(body)
        val value = if (m != null) {
            val mm = when (m.groupValues[2]) { "cm" -> 10.0; "m" -> 1000.0; else -> 1.0 }
            m.groupValues[1].toDouble() * mm / 25.4
        } else {
            val parts = imperial.matchEntire(body)?.groupValues ?: return null
            if (parts.slice(1..3).all { it.isEmpty() }) return null
            val denominator = parts[4].toDoubleOrNull() ?: 1.0
            if (denominator == 0.0) return null
            (parts[1].toDoubleOrNull() ?: 0.0) * 12 + (parts[2].toDoubleOrNull() ?: 0.0) +
                (parts[3].toDoubleOrNull() ?: 0.0) / denominator
        }
        return (if (input.startsWith('-')) -value else value).takeIf { abs(it) <= 633600.0 }
    }
    fun format(value: Double, precision: Int = 64, feet: Boolean = false): String {
        if (!value.isFinite() || abs(value) > 633600000 || precision !in listOf(8, 16, 32, 64)) return "—"
        val ticks = (abs(value) * precision).roundToLong()
        var whole = ticks / precision
        var num = ticks % precision
        var den = precision
        while (num > 0 && num % 2 == 0L) { num /= 2; den /= 2 }
        return buildString {
            if (value < 0 && ticks > 0) append('-')
            if (feet && whole >= 12) { append("${whole / 12}'"); whole %= 12 }
            if (whole > 0 || num > 0 || ticks == 0L) {
                if (lastOrNull() == '\'') append(' ')
                if (whole > 0 || num == 0L) append(whole)
                if (num > 0) { if (whole > 0) append(' '); append("$num/$den") }
                append('"')
            }
        }
    }
    fun mm(value: Double) = String.format(Locale.getDefault(), "%.1f mm", value * 25.4)
}

data class OffsetResult(val offset: Double, val run: Double, val travel: Double) {
    fun cut(first: Double, second: Double, totalGap: Double) = travel - first - second - totalGap
}

object Layout {
    fun simple(offset: Double, angle: Double): OffsetResult {
        require(offset > 0 && angle > 0 && angle <= 90)
        val a = Math.toRadians(angle)
        return OffsetResult(offset, if (angle == 90.0) 0.0 else offset / tan(a), offset / sin(a))
    }
    fun fromRun(offset: Double, run: Double): OffsetResult {
        require(offset > 0 && run >= 0)
        return OffsetResult(offset, run, hypot(offset, run))
    }
    fun fromTravel(travel: Double, angle: Double): OffsetResult {
        require(travel > 0 && angle > 0 && angle <= 90)
        val radians = Math.toRadians(angle)
        return OffsetResult(travel * sin(radians), if (angle == 90.0) 0.0 else travel * cos(radians), travel)
    }
    fun rolling(rise: Double, roll: Double, angle: Double): OffsetResult {
        require(rise >= 0 && roll >= 0)
        return simple(hypot(rise, roll), angle)
    }
    fun rollingBySetback(rise: Double, roll: Double, setback: Double): OffsetResult {
        require(rise >= 0 && roll >= 0 && setback > 0)
        return fromRun(hypot(rise, roll), setback)
    }
    data class Arcs(val heel: Double, val center: Double, val throat: Double)
    fun elbowArcs(radius: Double, outsideDiameter: Double, angle: Double): Arcs {
        val a = Math.toRadians(angle)
        return Arcs((radius + outsideDiameter / 2) * a, radius * a, max(0.0, radius - outsideDiameter / 2) * a)
    }
    object Slope {
        fun dropPerFoot(percent: Double) = percent * 12 / 100
        fun percent(dropPerFoot: Double) = dropPerFoot * 100 / 12
        fun degrees(percent: Double) = Math.toDegrees(atan(percent / 100))
        fun totalDrop(run: Double, percent: Double) = run * percent / 100
    }
    fun cutback(spacing: Double, angle: Double) = spacing * tan(Math.toRadians(angle / 2))
    fun takeout(radius: Double, angle: Double) = radius * tan(Math.toRadians(angle / 2))
}
