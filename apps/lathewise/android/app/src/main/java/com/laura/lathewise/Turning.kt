package com.laura.lathewise

import kotlin.math.*

val dialects = listOf("FANUC", "GSK 980TDb", "SYNTEC", "KND")
val templateNames = listOf("Step with R and chamfers", "Inner R ring groove", "Taper with R both ends",
    "Convex arc into concave arc", "Face groove", "Ball end meets diameter", "Outer R groove")

fun template(index: Int): Profile {
    fun face(x: Double, z: Double, corner: Corner=Corner.SHARP, size: Double=1.0) = Element(Kind.FACE,x,z,corner,size)
    fun cyl(x: Double,z: Double,corner: Corner=Corner.SHARP,size: Double=1.0) = Element(Kind.CYLINDER,x,z,corner,size)
    fun circle(cx: Double,cz: Double,r: Double,cw: Boolean=false,x: Double?=null) =
        Element(Kind.CENTER_ARC,x ?: cx,cz,radius=r,cw=cw,centerX=cx,centerZ=cz,endAt=if(x==null) EndAt.NEXT else EndAt.X)
    val start = V(0.0,0.0)
    return when(index) {
        1 -> Profile(V(0.0,50.0), listOf(cyl(100.0,-20.0).copy(endAt=EndAt.NEXT),circle(100.0,-30.0,10.0),cyl(100.0,-60.0)),true)
        2 -> Profile(start,listOf(face(16.0,0.0,Corner.C),cyl(16.0,-10.0,Corner.R,2.0),
            Element(Kind.ANGLE,30.0,-40.0,Corner.R,3.0,endAt=EndAt.NEXT,degrees=15.0),cyl(30.0,-45.0)))
        3 -> Profile(start,listOf(circle(0.0,-15.0,15.0),circle(30.0,-35.0,10.0,true,10.0),cyl(10.0,-50.0),face(36.0,-50.0)))
        4 -> Profile(start,listOf(face(20.0,0.0),cyl(20.0,-5.0),face(30.0,-5.0),cyl(30.0,0.0),face(40.0,0.0)))
        5 -> Profile(start,listOf(circle(0.0,-12.0,12.0),cyl(20.0,-40.0),face(30.0,-40.0)))
        6 -> Profile(V(0.0,15.0),listOf(cyl(30.0,-15.0).copy(endAt=EndAt.NEXT),circle(30.0,-20.0,5.0,true),cyl(30.0,-40.0)))
        else -> Profile(start,listOf(face(24.0,0.0,Corner.C,2.0),cyl(24.0,-28.0,Corner.R,3.0),
            face(40.0,-28.0),cyl(40.0,-50.0)))
    }
}

fun header(dialect: String, title: String) = listOf("%","O0001 ($title)",
    if (dialect==dialects[1]) "G40 G97 G99" else "G21 G40 G97 G99")
fun footer(clear: Double, z: Double) = listOf("G00 Z${nc(z)}", "G00 X${nc(clear)}", "M05", "M30", "%")

data class Program(val code: String, val path: List<Segment>, val rough: List<Segment>, val nonMonotonic: Boolean)
fun turningProgram(profile: Profile, radius: Double, tip: Int, dialect: String,
    stock: Double, depth: Double=1.5, selectedCycle: String="Auto", controlComp: Boolean=false): Program {
    require(depth.isFinite() && depth>=0.001 && stock.isFinite() && stock>0)
    val drawing = solve(profile)
    val path = if(controlComp) drawing else tipPath(drawing,radius,profile.bore,tip)
    val pts = path.flatMap { it.samples() }
    val sign = if (profile.bore) -1 else 1
    val limit = if(profile.bore) pts.minOf { it.x } else pts.maxOf { it.x }
    require((stock-limit)*sign >= -1e-6)
    val mono = pts.zipWithNext().all { (a,b) -> b.z<=a.z+1e-7 && (b.r-a.r)*sign >= -1e-7 }
    val cycle = if(selectedCycle=="Auto") { if(mono) "G71" else "G73" } else selectedCycle
    require(cycle in listOf("G71","G72","G73"))
    val facing = cycle=="G72"
    val body = if(facing) path.asReversed().map { it.copy(a=it.b,b=it.a,cw=!it.cw) } else path
    val g4x = if(!controlComp) "" else if(side(body,profile.bore)>0) " G42" else " G41"
    val safe = max(2.0,pts.maxOf { it.z }+2)
    val clear = stock + sign*2
    require(clear>=0)
    val first = body.first().a
    val material = pts.maxOf { (stock-it.x)*sign/2 }.coerceAtLeast(depth)
    val lines = header(dialect,"LATHEWISE").toMutableList()
    lines += listOf("T0101","M03 S800","G00 X${nc(clear)} Z${nc(safe)}",
        when(cycle) {
            "G71" -> "G71 U${nc(depth)} R0.5"
            "G72" -> "G72 W${nc(depth)} R0.5"
            else -> "G73 U${nc(material*sign)} W0. R${ceil(material/depth).toInt()}"
        },
        "$cycle P10 Q90 U${nc(sign*0.4)} W0.1 F0.2")
    if(facing) lines += listOf("N10 G00 Z${nc(first.z)}","G01$g4x X${nc(first.x)} F0.1")
    else lines += listOf("N10 G00$g4x X${nc(first.x)}","G01 Z${nc(first.z)} F0.1")
    for (s in body) {
        val g = if(s.center==null) "G01" else if(s.cw) "G02" else "G03"
        val arc = when {
            s.center==null -> ""
            s.angle < PI*179/180 -> " R${nc(s.radius)}"
            else -> " I${nc(s.center.r-s.a.r)} K${nc(s.center.z-s.a.z)}"
        }
        lines += "$g X${nc(s.b.x)} Z${nc(s.b.z)}$arc"
    }
    val finish = if(facing) "G01 Z${nc(safe)}" else "G01 X${nc(clear)}"
    if(controlComp) lines += listOf(finish,"N90 G40") else lines += "N90 $finish"
    lines += listOf("G70 P10 Q90") + footer(clear,safe)
    val rough = mutableListOf<Segment>()
    for(i in 1..min(400,ceil(material/depth).toInt())) {
        if (cycle=="G73") {
            val shift = V(0.0, sign*(material-i*depth).coerceAtLeast(0.0))
            rough += path.map { it.shift(shift) }
            continue
        }
        if(facing) break
        val r = stock/2-sign*i*depth
        if ((r-first.r)*sign <= 0.2) break
        val pair = pts.zipWithNext().firstOrNull { (_,b) -> (b.r-r)*sign >= -0.2 } ?: continue
        val (p,q) = pair
        val t = if(abs(q.r-p.r)<1e-10) 1.0 else ((r-sign*0.2-p.r)/(q.r-p.r)).coerceIn(0.0,1.0)
        rough += Segment(V(safe,r),V(p.z+(q.z-p.z)*t,r))
    }
    if(facing) {
        val zEnd=pts.minOf { it.z }
        for(i in 1..min(400,ceil((safe-zEnd)/depth).toInt())) {
            val z=safe-i*depth
            val cut=pts.zipWithNext().filter { (a,b) -> (a.z-z)*(b.z-z)<=0 && abs(a.z-b.z)>1e-9 }
                .map { (a,b) -> a.r+(b.r-a.r)*(z-a.z)/(b.z-a.z) }
            if(cut.isNotEmpty()) rough += Segment(V(z,clear/2),V(z,if(profile.bore) cut.min() else cut.max()))
        }
    }
    return Program(lines.joinToString("\n"),path,rough,!mono)
}
