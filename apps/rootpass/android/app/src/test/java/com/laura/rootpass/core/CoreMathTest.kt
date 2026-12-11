package com.laura.rootpass.core

import org.junit.Assert.*
import org.junit.Test
import kotlin.math.*

class CoreMathTest {
    private val eps = 1e-8
    @Test fun fieldNotationAndRounding() {
        mapOf("8' 6 3/8\"" to 102.375, "8'-6-3/8" to 102.375, "6 3/8" to 6.375,
            "-2′ 1/2″" to -24.5, "254mm" to 10.0, "25.4cm" to 10.0, "1.2m" to 1200.0 / 25.4,
            "12,5" to 12.5, "3/8" to 0.375, "0'" to 0.0, "5'" to 60.0).forEach { (s, wanted) ->
            assertEquals(s, wanted, Lengths.parse(s)!!, eps)
        }
        for (bad in listOf("", "\"", "in", "3/0", "1e6", "999999999999999", "6 7", "1/2/3")) assertNull(bad, Lengths.parse(bad))
        assertEquals("1/64\"", Lengths.format(1.0 / 128))
        assertEquals("1'", Lengths.format(11.999, 64, true))
        assertEquals("2' 9 15/16\"", Lengths.format(33.941125, 64, true))
        assertEquals("—", Lengths.format(Double.NaN))
        for (precision in listOf(8, 16, 32, 64)) for (i in -256..256) {
            val n = i.toDouble() / precision
            assertEquals(n, Lengths.parse(Lengths.format(n, precision, true))!!, eps)
        }
    }
    @Test fun simpleAndRollingOffsets() {
        val s = Layout.simple(24.0, 45.0)
        assertEquals(24.0, s.run, eps)
        assertEquals(33.94112549695428, s.travel, eps)
        assertEquals("27 13/16\"", Lengths.format(s.cut(3.0, 3.0, 0.125)))
        assertEquals(0.0, Layout.simple(12.0, 90.0).run, eps)
        val r = Layout.rolling(12.0, 16.0, 45.0)
        assertEquals(20.0, r.offset, eps); assertEquals(20.0, r.run, eps)
        assertEquals(28.2842712475, r.travel, eps)
        assertEquals(23.6592712475, r.cut(2.0, 2.5, 0.125), eps)
        assertEquals(2.4852813742, Layout.takeout(6.0, 45.0), eps)
        assertEquals(3.313708499, Layout.cutback(8.0, 45.0), eps)
        assertEquals(s.travel, Layout.fromRun(24.0, 24.0).travel, eps)
        assertEquals(s.offset, Layout.fromTravel(s.travel, 45.0).offset, eps)
        assertEquals(r.travel, Layout.rollingBySetback(12.0, 16.0, 20.0).travel, eps)
        assertEquals(6 * PI / 2, Layout.elbowArcs(6.0, 4.5, 90.0).center, eps)
        val percent = Layout.Slope.percent(0.25)
        assertEquals(0.25, Layout.Slope.dropPerFoot(percent), eps)
        assertEquals(2.0, Layout.Slope.totalDrop(96.0, percent), eps)
        assertEquals(1.19348942, Layout.Slope.degrees(percent), 1e-7)
    }
    private fun template(k: Kind, angle: Double, saddle: Boolean = false, joints: Int = 1) =
        TemplateGeometry.curve(k, Pipes.get("4"), Pipes.get("6"), angle, saddle, "STD", joints)!!

    @Test fun wrapCurvesHaveOneStationPerDegreeAndMatchAtTheSeam() {
        for (kind in Kind.entries) {
            val c = template(kind, if (kind == Kind.LATERAL) 45.0 else 90.0)
            assertEquals(361, c.points.size)
            assertEquals(c.points.first().y, c.points.last().y, eps)
            if (kind == Kind.HOLE) assertEquals(c.points.first().x, c.points.last().x, eps)
            else assertEquals(4.5 * PI, c.points.last().x - c.points.first().x, eps)
        }
        val cope = template(Kind.COPE, 90.0)
        assertEquals(0.88141870765, cope.height, 1e-5)
        assertEquals(0.0, cope.points[90].y, eps)
        assertEquals(cope.height, cope.points.first().y, eps)
        assertTrue(template(Kind.COPE, 90.0, true).height < cope.height)
        val miter = template(Kind.MITER, 90.0, joints = 2)
        assertEquals(1.863961030679, miter.height, eps)
        assertEquals(0.0, miter.points[180].y, eps)
        assertNull(TemplateGeometry.curve(Kind.COPE, Pipes.get("6"), Pipes.get("4"), 45.0, false, "STD", 1))
    }
    @Test fun physicalPageCoverageAndRegistration() {
        for (sheet in listOf(Sheet.A4, Sheet.Letter)) {
            val p = Pages(template(Kind.COPE, 45.0), sheet)
            assertEquals(72, Pages.PPI); assertEquals(144, Pages.RULER)
            assertEquals(50.8, Pages.RULER.toDouble() / Pages.PPI * 25.4, eps)
            assertEquals(36, sheet.areaWidth - p.stepX); assertEquals(36, sheet.areaHeight - p.stepY)
            assertEquals(2, p.columns)
            assertTrue((p.columns - 1) * p.stepX + sheet.areaWidth >= p.width)
            assertTrue((p.rows - 1) * p.stepY + sheet.areaHeight >= p.height)
            assertEquals(p.rows * p.columns, p.count)
        }
        val big = Pages(TemplateGeometry.curve(Kind.MITER, Pipes.get("48"), Pipes.get("48"), 90.0, false, "STD", 1)!!, Sheet.Letter)
        assertTrue(big.rows > 1 && big.columns > 1)
    }
    @Test fun schedulesWeightsAndEntitlements() {
        assertEquals(27, Pipes.all.size); assertEquals(12, Pipes.common.size)
        assertTrue(Pipes.all.zipWithNext().all { (a, b) -> a.od < b.od })
        val six = Pipes.get("6")
        assertEquals(6.625, six.od, eps); assertEquals(6.065, six.bore("40"), eps)
        assertEquals(18.99, six.steelWeight("40"), 0.05)
        assertEquals(31.52, six.filledWeight("40"), 0.1)
        assertEquals(0.375, Pipes.get("12").walls.getValue("STD"), eps)
        assertEquals(0.5, Pipes.get("10").walls.getValue("XS"), eps)
        assertEquals(1.5, Pipes.get("1/2").radii.getValue("LR"), eps)
        assertEquals(48.0, Pipes.all.last().od, eps)
        assertEquals(1.125, Pipes.engagement.getValue("4"), eps)
        for (pipe in Pipes.all) assertEquals(pipe.nps >= 2 && pipe.nps <= 4, pipe.freePrint)
    }
}
