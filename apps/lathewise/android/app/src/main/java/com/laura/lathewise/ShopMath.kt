package com.laura.lathewise

import kotlin.math.*

data class Taper(val big: Double,val small: Double,val length: Double,val angle: Double,val ratio: Double,
    val start: V,val end: V,val tipStart: V,val tipEnd: V)
fun taper(big: Double?,small: Double?,length: Double?,angle: Double?,ratio: Double?,approach: Double,exit: Double,nose: Double,bore: Boolean): Taper {
    val fromAngle=angle?.let { require(it>0 && it<180);2*tan(it*PI/360) }
    if(fromAngle!=null && ratio!=null) require(abs(fromAngle-ratio)<1e-4*max(ratio,0.001))
    val c=ratio ?: fromAngle ?: ((requireNotNull(big)-requireNotNull(small))/requireNotNull(length))
    val d=small ?: (requireNotNull(big)-c*requireNotNull(length))
    val D=big ?: (d+c*requireNotNull(length))
    val l=length ?: ((D-d)/c)
    require(c>0 && D>d && d>=0 && l>0 && abs((D-d)/l-c)<1e-4*c && approach>=0 && exit>=0 && nose>=0)
    val a=V(0.0,(if(bore) D else d)/2)
    val b=V(-l,(if(bore) d else D)/2)
    val dir=(b-a).unit
    val s=Segment(a-dir*approach,b+dir*exit)
    val tool=tipPath(listOf(s),nose,bore).single()
    fun onTip(z: Double)=V(z,tool.a.r+(z-tool.a.z)*(tool.b.r-tool.a.r)/(tool.b.z-tool.a.z))
    return Taper(D,d,l,atan(c/2)*360/PI,c,s.a,s.b,onTip(s.a.z),onTip(s.b.z))
}

fun groove(mode: String,d: Double,bottom: Double,z: Double,width: Double,tool: Double,peck: Double,dialect: String): String {
    val tolerance = 1e-9
    require(tool > 0 && width > 0 && peck > 0 && tool <= width + tolerance)
    val inside=mode=="Inner G75"
    val face=mode=="Face G74"
    require(if(inside) bottom>d else d>bottom)
    val stepMicrons = (tool * 0.8 * 1000).roundToLong()
    val peckMicrons = (peck * 1000).roundToLong()
    val lines=header(dialect,"GROOVE").toMutableList()
    lines+=listOf("T0202","M03 S400")
    if(face) {
        val first=d-2*tool
        require(first >= bottom - tolerance)
        lines+="G00 X${nc(first)} Z${nc(z+2)}"
        lines+="G74 R0.5"
        val xword = if (abs(first - bottom) > tolerance) " X${nc(bottom)} P$stepMicrons" else ""
        lines+="G74$xword Z${nc(z-width)} Q$peckMicrons F0.08"
    } else {
        val clear = if (inside) d - 2 else d + 2
        val first = z - tool
        val last = z - width
        val multiplePlunges = abs(first - last) > tolerance
        lines+="G00 X${nc(clear)} Z${nc(first)}"
        lines+="G75 R0.5"
        val zword = if (multiplePlunges) " Z${nc(last)}" else ""
        val qword = if (multiplePlunges) " Q$stepMicrons" else ""
        lines+="G75 X${nc(bottom)}$zword P$peckMicrons$qword F0.08"
    }
    lines+=listOf("G00 X100. Z100.", "M05", "M30", "%")
    return lines.joinToString("\n")
}
fun curve(ellipse: Boolean,a: Double,b: Double,p: Double,cx: Double,cz: Double,from: Double,to: Double,
    step: Double,macro: Boolean): String {
    require(minOf(a,b,p,step)>0 && abs(to-from)/step in 0.000001..3000.0)
    fun x(z: Double): Double {
        val dz=z-cz
        val rad=if(ellipse) 1-(dz/a).pow(2) else -2*p*dz
        require(rad>=-1e-10)
        return cx+2*sqrt(max(0.0,rad))*(if(ellipse) b else 1.0)
    }
    val n=ceil(abs(to-from)/step).toInt()
    val lines=mutableListOf("G01 X${nc(x(from))} Z${nc(from)} F0.1")
    val last="G01 X${nc(x(to))} Z${nc(to)}"
    if(macro) {
        require(nc(step).toDouble()>0)
        val expr=if(ellipse) "${nc(b)}*SQRT[1-[#1/${nc(a)}]*[#1/${nc(a)}]]" else "SQRT[-2*${nc(p)}*#1]"
        lines+=listOf("#1=${nc(from-cz)}","WHILE [#1 ${if(to<from) "GT" else "LT"} ${nc(to-cz)}] DO1","#2=$expr",
            "G01 X[${nc(cx)}+2*#2] Z[#1${if(cz<0) "-" else "+"}${nc(abs(cz))}]",
            "#1=#1${if(to<from) "-" else "+"}${nc(step)}","END1",last)
    } else for(i in 1..n) {
        val z=from+(to-from)*i/n
        lines+="G01 X${nc(x(z))} Z${nc(z)}"
    }
    return lines.joinToString("\n")
}
data class Triangle(val a: Double,val b: Double,val c: Double,val alpha: Double,val beta: Double,val area: Double)
fun triangle(a: Double,b: Double,c: Double): Triangle {
    require(minOf(a,b,c)>0 && a+b>c && b+c>a && a+c>b)
    val alpha=acos(((b*b+c*c-a*a)/(2*b*c)).coerceIn(-1.0,1.0))
    val beta=acos(((a*a+c*c-b*b)/(2*a*c)).coerceIn(-1.0,1.0))
    return Triangle(a,b,c,Math.toDegrees(alpha),Math.toDegrees(beta),0.5*b*c*sin(alpha))
}
fun rightTriangle(a: Double?,b: Double?,c: Double?,angle: Double?): Triangle {
    require(listOfNotNull(a,b,c,angle).size==2)
    if(angle!=null) require(angle>0 && angle<90)
    val u=angle?.let(Math::toRadians)
    val legA=a ?: when { b!=null && c!=null -> sqrt(c*c-b*b); b!=null -> b*tan(requireNotNull(u));else -> requireNotNull(c)*sin(requireNotNull(u)) }
    val legB=b ?: if(c!=null) sqrt(c*c-legA*legA) else legA/tan(requireNotNull(u))
    return triangle(legA,legB,hypot(legA,legB))
}
val densities=linkedMapOf("Carbon steel" to 7.85,"Stainless steel" to 7.93,"Cast iron" to 7.2,"Aluminium" to 2.70,
    "Brass" to 8.5,"Copper" to 8.9,"Titanium" to 4.51,"POM (acetal)" to 1.41)
val fitClasses=fitsData.lines().associate { line ->
    val (name,row)=line.trim().split(':')
    name to row.split(',').map { it.split('/').map(String::toDouble) }
}
fun fitLimits(size: Double,cls: String): Pair<Double,Double> {
    val steps=listOf(3,6,10,14,18,24,30,40,50,65,80,100,120,140,160,180,200,225,250,280,315,355,400,450,500)
    require(size>0 && size<=500)
    val pair=fitClasses.getValue(cls)[steps.indexOfFirst { size<=it }]
    return size+pair[0]/1000 to size+pair[1]/1000
}
