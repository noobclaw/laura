package com.laura.lathewise

import kotlin.math.*
import org.junit.Assert.*
import org.junit.Test

class CoreMathTest {
    private fun near(want: Double,actual: Double,tol: Double=0.001)=assertEquals(want,actual,tol)
    private fun point(p: V,x: Double,z: Double) {near(x,p.x);near(z,p.z)}
    @Test fun classicChamferAndShoulderMatchFourDrawingReadouts() {
        val s=solve(template(0));val rows=readings(s,0.8,false)
        point(rows[0].point,20.0,0.0);point(rows[1].point,24.0,-2.0)
        point(rows[2].point,24.0,-25.0);point(rows[3].point,30.0,-28.0)
        point(rows[0].compensated!!,20.663,0.8);point(rows[1].compensated!!,25.6,-1.669)
        point(rows[2].compensated!!,25.6,-25.0);point(rows[3].compensated!!,30.0,-27.2)
        assertTrue(s.first { it.center!=null }.cw)
    }
    @Test fun swiftStepR2AndC1() {
        val raw=listOf(Element(Kind.FACE,20.0,0.0,Corner.C),Element(Kind.CYLINDER,20.0,-20.0,Corner.R,2.0),
            Element(Kind.FACE,36.0,-20.0,Corner.C),Element(Kind.CYLINDER,36.0,-40.0))
        val path=solve(Profile(V(0.0,0.0),raw))
        point(path[1].a,18.0,0.0);point(path[1].b,20.0,-1.0)
        val arc=path.first { it.center!=null };point(arc.a,20.0,-18.0);point(arc.b,24.0,-20.0)
    }
    @Test fun allTemplatesSolveWithContinuousSegments() {
        templateNames.indices.forEach { i ->
            val path=solve(template(i))
            assertTrue(path.isNotEmpty())
            path.zipWithNext().forEach { (a,b) ->near(0.0,(a.b-b.a).length) }
        }
        point(solve(template(5)).first().b,20.0,-12+sqrt(44.0))
        point(solve(template(3)).first().b,18.0,-27.0)
        val arcs=solve(template(2)).filter { it.center!=null }
        assertEquals(2,arcs.size);point(arcs.first().b,16.136297,-10.254333)
    }
    @Test fun boreGrooveD120d100R10Nose1point5ActuallyReaches120() {
        val path=solve(template(1))
        val tip=tipPath(path,1.5,true,2)
        near(120.0,path.flatMap { it.samples(90) }.maxOf { it.x })
        near(120.0,tip.flatMap { it.samples(90) }.maxOf { it.x })
        val centre=centrePath(path,1.5,true)
        near(117.0,centre.flatMap { it.samples(90) }.maxOf { it.x })
    }
    @Test fun oversizedNoseAndImpossibleCornersRejected() {
        val p=template(0)
        assertThrows(IllegalArgumentException::class.java) {
            solve(Profile(V(0.0,0.0),listOf(Element(Kind.CYLINDER,20.0,-10.0))))
        }
        assertThrows(IllegalArgumentException::class.java) {centrePath(solve(p),4.0,false)}
        assertThrows(IllegalArgumentException::class.java) {solve(p.copy(elements=p.elements.map { it.copy(size=100.0) }))}
        val f=Profile(V(0.0,0.0),listOf(Element(Kind.ARC,20.0,-2.0,radius=1.0)))
        assertThrows(IllegalArgumentException::class.java) {solve(f)}
        val groove=Profile(V(0.0,20.0),listOf(Element(Kind.CYLINDER,40.0,-10.0),Element(Kind.FACE,30.0,-10.0),
            Element(Kind.CYLINDER,30.0,-12.0),Element(Kind.FACE,40.0,-12.0),Element(Kind.CYLINDER,40.0,-30.0)))
        assertThrows(IllegalArgumentException::class.java) {centrePath(solve(groove),1.6,false)}
    }
    @Test fun squareShoulderTipAndExactFit() {
        val path=solve(Profile(V(0.0,0.0),listOf(Element(Kind.FACE,20.0,0.0),Element(Kind.CYLINDER,20.0,-20.0),
            Element(Kind.FACE,40.0,-20.0),Element(Kind.CYLINDER,40.0,-40.0))))
        assertTrue(tipPath(path,0.8,false).any { it.center==null && abs(it.a.x-20)<1e-6 && abs(it.b.z+20)<1e-6 })
        point(tipPath(listOf(path.first()),0.8,false).last().b,18.4,0.0)
        val exact=Profile(V(0.0,50.0),listOf(Element(Kind.CYLINDER,100.0,-30.0,Corner.R,10.0),
            Element(Kind.FACE,120.0,-30.0),Element(Kind.CYLINDER,120.0,-60.0)))
        assertEquals(3,solve(exact).size)
    }
    @Test fun programsFollowControlAndCompensatedProfile() {
        for(dialect in dialects) {
            val result=turningProgram(template(0),0.8,3,dialect,44.0)
            assertTrue(result.code.contains("G71 P10 Q90"));assertTrue(result.code.contains("G70 P10 Q90"))
            assertTrue(result.code.contains("N10 G00 X"));assertTrue(result.code.contains("N90 G01"))
            assertTrue(result.code.contains("G02"));assertTrue(result.code.all { it.code<128 });assertTrue(result.rough.isNotEmpty())
            assertEquals(dialect!=dialects[1],result.code.contains("G21"))
        }
        assertTrue(turningProgram(template(1),1.5,2,dialects.first(),96.0).code.contains("G73"))
        assertThrows(IllegalArgumentException::class.java) {turningProgram(template(0),0.8,3,dialects.first(),12.0)}
        assertEquals("0.",nc(-0.00001))
    }
    @Test fun metricTableAndDerivedLimits() {
        val g=limits(20.0,2.5,"6g")!!
        near(19.958,g.majorMax!!);near(19.623,g.majorMin);near(18.334,g.pitchMax);near(18.164,g.pitchMin)
        val h=limits(20.0,2.5,"6H")!!
        near(18.600,h.pitchMax);near(18.376,h.pitchMin);near(17.744,h.minorMax!!);near(17.294,h.minorMin!!)
        near(20.0,limits(20.0,2.5,"6h")!!.majorMax!!);near(18.418,limits(20.0,2.5,"6G")!!.pitchMin)
        assertNull(limits(18.0,2.5,"6g"));assertNull(limits(20.0,1.333,"6H"))
        assertEquals(metricTable.size,metricTable.distinctBy { it.d to it.p }.size)
    }
    @Test fun infeedPipeAndThreadPrograms() {
        val s=thread("Metric",20.0,2.5)
        val passes=infeed(s.depthOD,s.p)
        assertTrue(passes.zipWithNext().all { (a,b) -> b>a });near(s.depthOD,passes.last())
        assertTrue(threadProgram(s,false,false,"FANUC").contains("G92 X"))
        assertTrue(threadProgram(s,true,true,"FANUC").contains("G76 P010060"))
        val r=standards.first { it.family=="R" && it.name=="1/2" }
        val pipe=thread(r.family,r.d,r.p,r.gauge)
        assertTrue(threadProgram(pipe,false,false,"FANUC").contains(" R-0.75"))
        near(0.640327*r.p,pipe.depthOD)
        val n=standards.first { it.family=="NPT" && it.name=="1/2" }
        assertTrue(thread("NPT",n.d,n.p).gauge>13)
        val tr=thread("Trapezoidal Tr",20.0,4.0);near(2.25,tr.depthOD);near(15.5,tr.minorOD)
    }
    @Test fun taperAndExtensionsAtSameZPlanes() {
        val t=taper(40.0,30.0,20.0,null,null,2.0,1.0,0.8,false)
        near(28.072487,t.angle);near(2.0,1/t.ratio)
        val a=atan(0.25)
        point(t.start,30-4*sin(a),2*cos(a));point(t.end,40+2*sin(a),-20-cos(a))
        near(t.start.z,t.tipStart.z);near(t.end.z,t.tipEnd.z)
        near(2*0.8*(1-tan(a/2))*tan(a),t.start.x-t.tipStart.x)
        near(39.0,taper(40.0,null,20.0,null,0.05,0.0,0.0,0.4,false).small)
        assertThrows(IllegalArgumentException::class.java) {taper(40.0,30.0,20.0,10.0,null,2.0,1.0,0.4,false)}
    }
    @Test fun alternateCircleAndFacingCycle() {
        val ball=template(5)
        val far=ball.copy(elements=ball.elements.mapIndexed { i,e -> if(i==0) e.copy(alternate=true) else e })
        point(solve(far).first().b,20.0,-12-sqrt(44.0))
        val facing=turningProgram(template(0),0.8,3,"FANUC",44.0,1.5,"G72",true)
        assertTrue(facing.code.contains("G72 W1.5"));assertTrue(facing.code.contains("N10 G00 Z"))
        assertTrue(facing.code.contains("G41"));assertTrue(facing.code.contains("N90 G40"))
        assertTrue(facing.rough.isNotEmpty())
    }
    @Test fun otherShopOperations() {
        val g=groove("Outer G75",40.0,32.0,-10.0,8.0,3.0,1.0,"FANUC")
        assertEquals(listOf("%", "O0001 (GROOVE)", "G21 G40 G97 G99", "T0202", "M03 S400",
            "G00 X42. Z-13.", "G75 R0.5", "G75 X32. Z-18. P1000 Q2400 F0.08",
            "G00 X100. Z100.", "M05", "M30", "%"), g.lines())
        val ellipse=curve(true,20.0,10.0,5.0,20.0,-20.0,0.0,-20.0,1.0,false)
        assertTrue(ellipse.endsWith("G01 X40. Z-20."))
        near(6.0,triangle(3.0,4.0,5.0).area)
        near(40.025,fitLimits(40.0,"H7").first);near(39.991,fitLimits(40.0,"g6").first)
    }
}
