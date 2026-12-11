package com.laura.lathewise

import kotlin.math.*

data class MetricRow(val d: Double,val p: Double,val coarse: Boolean,val g: List<Double>?,val h: List<Double>?)
val metricTable = metricData.lines().map { line ->
    val f = line.split('|')
    fun limits(field: String) = field.takeUnless { it=="nil" }?.split(',')?.map(String::toDouble)
    MetricRow(f[0].toDouble(),f[1].toDouble(),f[2].toBoolean(),limits(f[3]),limits(f[4]))
}
data class Limits(val majorMax: Double?, val majorMin: Double, val pitchMax: Double, val pitchMin: Double,
    val minorMax: Double?=null, val minorMin: Double?=null)
fun limits(d: Double,p: Double,cls: String): Limits? {
    val row = metricTable.firstOrNull { it.d==d && it.p==p } ?: return null
    val shift = if(cls=="6h" || cls=="6G") d-(row.g?.first() ?: return null) else 0.0
    return if(cls=="6g" || cls=="6h") row.g?.let { Limits(it[0]+shift,it[1]+shift,it[2]+shift,it[3]+shift) }
    else row.h?.let { Limits(null,d+shift,it[3]+shift,it[2]+shift,it[1]+shift,it[0]+shift) }
}
data class Standard(val family: String,val name: String,val d: Double,val p: Double,val gauge: Double=0.0)
val standards = standardData.lines().flatMap {
    val f=it.split('|')
    val dia=f[2].toDouble()
    val pitch=25.4/f[3].toDouble()
    val s=Standard(f[0],f[1],if(f[0] in listOf("UNC","UNF")) dia*25.4 else dia,pitch,f.getOrNull(4)?.toDoubleOrNull() ?: 0.0)
    if(s.family=="G") listOf(s,s.copy(family="R")) else listOf(s)
}
val threadFamilies = listOf("Metric","UNC","UNF","G","R","NPT","Trapezoidal Tr","Custom 60°")
data class ThreadSpec(val family: String,val d: Double,val p: Double,val major: Double,val pitchD: Double,
    val minorID: Double,val minorOD: Double,val depthOD: Double,val depthID: Double,val gauge: Double=0.0) {
    val angle get() = when(family) { "G","R" -> 55; "Trapezoidal Tr" -> 30; else -> 60 }
}
fun thread(family: String,d: Double,p: Double,gauge: Double=0.0): ThreadSpec {
    require(d>0 && p>0 && p<=100 && d>1.226869*p)
    return when(family) {
        "G","R" -> {
            val h=0.640327*p
            ThreadSpec(family,d,p,d,d-h,d-2*h,d-2*h,h,h,gauge)
        }
        "NPT" -> {
            val e=d-(0.05*d/25.4+1.1)*p
            val h=0.8*p
            ThreadSpec(family,d,p,e+h,e,e-h,e-h,h,h,(0.8*d/25.4+6.8)*p)
        }
        "Trapezoidal Tr" -> {
            val ac=when { p<=1.5 -> 0.15; p<=5 -> 0.25; p<=12 -> 0.5; else -> 1.0 }
            val h=p/2+ac
            ThreadSpec(family,d,p,d,d-p/2,d-p,d-2*h,h,h)
        }
        else -> ThreadSpec(family,d,p,d,d-0.649519*p,d-1.082532*p,d-1.226869*p,
            (if(family=="UNC" || family=="UNF") 0.613435 else 0.649519)*p,0.541266*p)
    }
}
fun infeed(depth: Double,p: Double,cap: Double=0.25+0.1*p): List<Double> {
    require(depth>0 && p>0 && cap>0 && p<=100)
    var n=max((2*p+1).roundToInt(),3)
    while(n<200 && depth*sqrt(0.3/(n-1))>cap+1e-12) n++
    val out=mutableListOf<Double>()
    var last=0.0
    for(i in 1..n) {
        val c=depth*sqrt((if(i==1) 0.3 else (i-1).toDouble())/(n-1))
        if(c-last>=0.02 || i==n) { out+=round(c*1000)/1000; last=c }
    }
    return out
}
fun threadProgram(s: ThreadSpec,inside: Boolean,g76: Boolean,dialect: String,length: Double=20.0): String {
    require(length>0 && !(s.family=="NPT" && inside))
    val depth=if(inside) s.depthID else s.depthOD
    val sign=if(inside) -1 else 1
    val base=if(inside) s.minorID else s.major
    fun crest(z: Double) = base + when(s.family) {
        "R" -> if(inside) z/16 else (-s.gauge-z)/16
        "NPT" -> -z/16
        else -> 0.0
    }
    val end=-length-1
    val clear=crest(3.0)+sign*(if(inside) 2 else 3)
    require(clear>=0)
    val passes=infeed(depth,s.p)
    val taper=(crest(3.0)-crest(end))/2
    val rw=if(taper==0.0) "" else " R${nc(taper)}"
    val lines=header(dialect,"THREAD").toMutableList()
    lines+=listOf("T0202","M03 S300","G00 X${nc(clear)} Z3.")
    if(g76) {
        lines+="G76 P0100${s.angle} Q50 R0.05"
        lines+="G76 X${nc(crest(end)-sign*2*depth)} Z${nc(end)}$rw P${(depth*1000).roundToInt()} Q${(passes.first()*1000).roundToInt()} F${fmt(s.p,4).trimEnd('0')}"
    } else (passes+passes.last()).forEachIndexed { i,c ->
        val x="X${nc(crest(end)-sign*2*c)}"
        lines+=if(i==0) "G92 $x Z${nc(end)}$rw F${fmt(s.p,4).trimEnd('0')}" else x
    }
    return (lines+footer(clear,4.0)).joinToString("\n")
}
