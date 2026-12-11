package com.laura.rootpass.core

import kotlin.math.*

enum class Kind { COPE, HOLE, MITER, LATERAL }
data class Point(val x: Double, val y: Double)
data class Curve(val points: List<Point>, val width: Double, val height: Double, val hole: Boolean)

object TemplateGeometry {
    fun curve(kind: Kind, branch: Pipe, header: Pipe, angle: Double, saddleOn: Boolean,
              schedule: String, joints: Int): Curve? {
        val wrap = branch.od / 2
        val r = if (saddleOn) branch.bore(schedule) / 2 else wrap
        val main = header.od / 2
        if (kind == Kind.MITER) {
            if (!(angle > 0 && angle < 180) || joints < 1) return null
        } else if (branch.od > header.od || angle !in 15.0..90.0) return null
        val beta = Math.toRadians(angle)
        val pts = (0..360).map { i ->
            val phi = Math.toRadians(i.toDouble())
            val x = r * sin(phi)
            val z = sqrt(max(0.0, main * main - x * x))
            val t = (z + r * cos(phi) * cos(beta)) / sin(beta)
            when (kind) {
                Kind.MITER -> Point(wrap * phi, wrap * tan(beta / joints / 2) * (1 + cos(phi)))
                Kind.HOLE -> Point(main * atan2(x, z), t * cos(beta) + r * cos(phi) * sin(beta))
                else -> Point(wrap * phi, t)
            }
        }
        val minX = pts.minOf { it.x }
        val minY = pts.minOf { it.y }
        return Curve(pts.map { Point(it.x - minX, it.y - minY) }, pts.maxOf { it.x } - minX,
            pts.maxOf { it.y } - minY, kind == Kind.HOLE)
    }
}

data class Sheet(val width: Int, val height: Int, val left: Int = 36, val top: Int = 36,
                 val right: Int = 36, val bottom: Int = 36) {
    val areaWidth = width - left - right
    val areaHeight = height - top - bottom - 64
    init { require(areaWidth > 160 && areaHeight > 72) }
    companion object {
        val Letter = Sheet(792, 612)
        val A4 = Sheet(842, 595)
    }
}

class Pages(val curve: Curve, val sheet: Sheet) {
    companion object {
        const val PPI = 72
        const val RULER = 2 * PPI
        const val OVERLAP = PPI / 2
    }
    val insetX = if (curve.hole) PPI.toFloat() else 0f
    val insetY = if (curve.hole) PPI.toFloat() else 0.6f * PPI
    val width = curve.width * PPI + 2 * insetX
    val height = curve.height * PPI + insetY + (if (curve.hole) 1.0 else 1.5) * PPI
    val stepX = sheet.areaWidth - OVERLAP
    val stepY = sheet.areaHeight - OVERLAP
    val columns = max(1, ceil((width - OVERLAP) / stepX).toInt())
    val rows = max(1, ceil((height - OVERLAP) / stepY).toInt())
    val count = columns * rows
}
