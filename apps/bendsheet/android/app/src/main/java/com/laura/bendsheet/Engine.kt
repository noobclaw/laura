package com.laura.bendsheet

import java.util.Locale
import kotlin.math.*
import kotlinx.serialization.Serializable

val profiles = listOf("bracket","channel","offset","hat","custom")
val materials = listOf("steel","304 SS","316 SS","5052 Al","6061 Al","galv","copper","brass")
val gauges = listOf(8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30)
private val stock = listOf(
    listOf(1644,1495,1345,1196,1046,897,747,673,598,538,478,418,359,329,299,269,239,209,179,164,149,135,120),
    listOf(1719,1563,1406,1250,1094,938,781,703,625,563,500,438,375,344,313,281,250,219,188,172,156,141,125),
    listOf(1285,1144,1019,907,808,720,641,571,508,453,403,359,320,285,253,226,201,179,159,142,126,113,100),
    listOf(1681,1532,1382,1233,1084,934,785,710,635,575,516,456,396,366,336,306,276,247,217,202,187,172,157)
)
fun thickness(m:Int,g:Int) = stock[listOf(0,1,1,2,2,3,2,2)[m]][gauges.indexOf(g)] * 0.00254
fun minRadius(m:Int,t:Double) = t * listOf(1.0,1.5,1.5,1.0,3.0,1.0,1.5,1.5)[m]
fun fmt(x:Double,n:Int=4) = String.format(Locale.US,"%.${n}f",x).trimEnd('0').trimEnd('.')
fun units(metric:Boolean) = if(metric) "mm" else "in"
fun scale(metric:Boolean) = if(metric) 1.0 else 25.4
fun fraction(mm:Double):String {
    val v = (abs(mm)*16/25.4).roundToLong()
    var a = v%16
    var b = 16
    while(a>0 && a%2==0L){ a/=2; b/=2 }
    return (if(mm<0 && v>0) "-" else "") + when {
        a==0L -> "${v/16}"
        v<16 -> "$a/$b"
        else -> "${v/16}-$a/$b"
    } + "″"
}
fun parseValue(input:String,factor:Double):Double? {
    val s=input.trim().replace(',','.').removeSuffix("″").removeSuffix("\"").trim()
    val number = if('/' in s) {
        val match=Regex("""(?:(\d+)[ -]+)?(\d+)/(\d+)""").matchEntire(s) ?: return null
        val (w,a,b)=match.destructured
        (w.toDoubleOrNull() ?: 0.0)+a.toDouble()/b.toDouble()
    } else s.toDoubleOrNull() ?: return null
    return (number*factor).takeIf { it.isFinite() && it in 0.0..1e7 }
}

data class Bend(val ba:Double,val ossb:Double) {
    val bd:Double get()=2*ossb-ba
}
fun bend(t:Double,r:Double,k:Double,angle:Double):Bend {
    val theta=Math.toRadians(abs(angle))
    return Bend(theta*(r+k*t),tan(theta/2)*(r+t))
}
data class Solved(val bd:Double,val ba:Double,val k:Double)
fun solve(blank:Double,a:Double,b:Double,t:Double,r:Double,angle:Double):Solved? {
    if(blank<=0 || t<=0 || r<0 || angle !in 1.0..179.0) return null
    val setback=bend(t,r,0.0,angle).ossb
    val bd=a+b-blank
    val ba=2*setback-bd
    val k=(ba/Math.toRadians(angle)-r)/t
    if(min(a,b)<setback || ba<=0 || k !in -1e-10..1.0000000001) return null
    return Solved(bd,ba,k.coerceIn(0.0,1.0))
}

@Serializable data class Part(
    val profile:Int=0,val material:Int=1,val t:Double=thickness(1,16),
    val r:Double=1.1684,val k:Double=0.412,val width:Double=76.2,
    val legs:List<Double> = listOf(50.8,101.6),val angles:List<Double> = listOf(90.0),
    val press:String="",val die:Double=0.0
) {
    val free get()=profile==0 && angles==listOf(90.0) && press.isEmpty()
    fun preset(i:Int):Part {
        val signs=listOf(listOf(1),listOf(1,1),listOf(1,-1),listOf(1,-1,-1,1),listOf(1,-1,1))[i]
        return copy(profile=i,angles=signs.map { it*90.0 },
            legs=List(signs.size+1){ if(it==(signs.size+1)/2) 101.6 else 50.8 })
    }
    fun pattern():Pattern? {
        if(profile !in profiles.indices || material !in materials.indices || legs.size!=angles.size+1 ||
            angles.isEmpty() || angles.any { abs(it) !in 1.0..179.0 } || k !in 0.0..1.0 ||
            t<=0 || r<0 || width<=0 || legs.any { it<=0 }) return null
        val bends=angles.map { bend(t,r,k,it) }
        val straight=legs.mapIndexed { i,v ->
            v-(bends.getOrNull(i-1)?.ossb ?: 0.0)-(bends.getOrNull(i)?.ossb ?: 0.0)
        }
        if(straight.any { it < -1e-9 } || bends.any { it.ba<=0 }) return null
        var x=0.0
        val lines=bends.mapIndexed { i,b ->
            x+=straight[i]+b.ba
            x-b.ba/2
        }
        return Pattern(legs.sum()-bends.sumOf { it.bd },lines,bends,straight)
    }
}
data class Pattern(val flat:Double,val lines:List<Double>,val bends:List<Bend>,val straight:List<Double>)
data class Point(val x:Double,val y:Double,val arc:Boolean=false)
// Trace the mid-thickness profile. Hat channels start along the bottom flange.
fun Part.section(p:Pattern):List<Point> {
    val pts=mutableListOf(Point(0.0,0.0))
    var heading=if(profile==3) 0.0 else -Math.PI/2
    p.straight.forEachIndexed { i,d ->
        val start=pts.last()
        val end=Point(start.x+d*cos(heading),start.y+d*sin(heading))
        pts.add(end)
        if(i<angles.size) {
            val sweep=Math.toRadians(angles[i])
            val radius=sign(sweep)*(r+t/2)
            for(j in 1..16) {
                val a=heading+sweep*j/16
                pts.add(Point(end.x+radius*(sin(a)-sin(heading)),end.y+radius*(cos(heading)-cos(a)),true))
            }
            heading+=sweep
        }
    }
    return pts
}
@Serializable data class Press(val name:String,val material:Int,val t:Double,val r:Double,val die:Double,val k:Double) {
    fun applyTo(p:Part)=p.copy(material=material,t=t,r=r,k=k,press=name,die=die)
}
@Serializable data class Job(val name:String,val versions:List<Part>) {
    fun revised(p:Part)=copy(versions=versions+p)
}
@Serializable data class Library(val jobs:List<Job> = emptyList(),val cards:List<Press> = listOf(
    Press("Amada",1,thickness(1,16),1.1684,12.0,0.412),Press("Trumpf",3,3.175,3.175,24.0,0.38))) {
    fun saving(name:String,p:Part,pro:Boolean):Library? {
        val old=jobs.find { it.name==name }
        if(name.isBlank() || p.pattern()==null || (!pro && (!p.free || old==null && jobs.size>=3))) return null
        return copy(jobs=listOf((old ?: Job(name,emptyList())).revised(p))+jobs.filterNot { it.name==name })
    }
}
data class Delta(val flat:Double,val k:Double,val lines:List<Double?>)
fun diff(old:Part,new:Part):Delta {
    val a=old.pattern()!!
    val b=new.pattern()!!
    return Delta(b.flat-a.flat,new.k-old.k,List(max(a.lines.size,b.lines.size)){
        if(it<min(a.lines.size,b.lines.size)) b.lines[it]-a.lines[it] else null
    })
}
