package com.laura.lathewise

import kotlin.math.*
import java.util.Locale

fun fmt(v: Double, places: Int = 3): String = String.format(Locale.US, "%.${places}f", if (abs(v) < 0.5 * 10.0.pow(-places)) 0.0 else v)
fun nc(v: Double) = fmt(v).trimEnd('0')
data class V(val z: Double, val r: Double) {
    operator fun plus(v: V) = V(z + v.z, r + v.r)
    operator fun minus(v: V) = V(z - v.z, r - v.r)
    operator fun times(k: Double) = V(z * k, r * k)
    fun dot(v: V) = z * v.z + r * v.r
    fun cross(v: V) = z * v.r - r * v.z
    val length get() = hypot(z, r)
    val unit get() = this * (1.0 / length)
    val right get() = V(r, -z)
    val x get() = 2 * r
}
private fun sweep(a: V, b: V, cw: Boolean): Double {
    val angle = atan2(a.cross(b), a.dot(b)) * if (cw) -1 else 1
    return if (angle < -1e-12) angle + 2 * PI else max(0.0, angle)
}

data class Segment(val a: V, val b: V, val center: V? = null, val cw: Boolean = false) {
    val radius get() = center?.let { (a - it).length } ?: 0.0
    val angle get() = center?.let { sweep(a - it, b - it, cw) } ?: 0.0
    fun tangent(p: V): V = center?.let { (p - it).unit.right * if (cw) 1.0 else -1.0 } ?: (b - a).unit
    fun at(t: Double): V {
        val c = center ?: return a + (b - a) * t
        val theta = atan2(a.r - c.r, a.z - c.z) + angle * t * if (cw) -1 else 1
        return c + V(cos(theta), sin(theta)) * radius
    }
    fun samples(n: Int = 48) = if (center == null) listOf(a, b) else (0..n).map { at(it.toDouble() / n) }
    fun contains(p: V): Boolean = if (center == null) (p-a).dot(b-a) >= -1e-8 && (p-b).dot(a-b) >= -1e-8
        else sweep(a-center, p-center, cw) <= angle + 1e-7
    fun offset(k: Double): Segment {
        val c = center
        if (c == null) return shift(tangent(a).right * k)
        val newRadius = radius + if (cw) -k else k
        require(newRadius >= -1e-8)
        val scale = max(1e-8, newRadius) / radius
        return copy(a = c + (a-c)*scale, b = c + (b-c)*scale)
    }
    fun shift(v: V) = copy(a = a+v, b = b+v, center = center?.plus(v))
    fun foot(p: V) = center?.let { it + (p-it).unit * radius } ?: (a + tangent(a) * (p-a).dot(tangent(a)))
}

/** Intersections of the underlying infinite lines/circles, before clipping to the moves. */
fun intersections(s: Segment, t: Segment): List<V> {
    val c = s.center
    val d = t.center
    if (c == null && d == null) {
        val u = s.tangent(s.a)
        val v = t.tangent(t.a)
        return if (abs(u.cross(v)) < 1e-10) emptyList() else listOf(s.a + u * ((t.a-s.a).cross(v)/u.cross(v)))
    }
    if (c != null && d == null) return intersections(t,s)
    val mid: V
    val dir: V
    val h2: Double
    if (c == null) {
        mid = s.foot(requireNotNull(d))
        h2 = t.radius*t.radius - (mid-d).length.pow(2)
        dir = s.tangent(s.a)
    } else {
        val delta = requireNotNull(d)-c
        if (delta.length < 1e-10) return emptyList()
        val along = (s.radius*s.radius - t.radius*t.radius + delta.length.pow(2))/(2*delta.length)
        mid = c + delta.unit * along
        h2 = s.radius*s.radius-along*along
        dir = delta.unit.right
    }
    if (h2 < -1e-8) return emptyList()
    val off = dir * sqrt(max(0.0,h2))
    return listOf(mid+off,mid-off)
}

enum class Kind { FACE, CYLINDER, LINE, ARC, ANGLE, CENTER_ARC }
enum class EndAt { TARGET, X, Z, NEXT }
enum class Corner { SHARP, R, C }
data class Element(val kind: Kind, val x: Double, val z: Double, val corner: Corner = Corner.SHARP,
    val size: Double = 1.0, val radius: Double = 5.0, val cw: Boolean = false,
    val endAt: EndAt = EndAt.TARGET, val degrees: Double = 15.0,
    val centerX: Double = 0.0, val centerZ: Double = 0.0, val alternate: Boolean = false)
data class Profile(val start: V, val elements: List<Element>, val bore: Boolean = false)

fun solve(profile: Profile): List<Segment> {
    var start = profile.start
    require(profile.elements.isNotEmpty())
    val raw = profile.elements.mapIndexed { index,e ->
        if(e.kind==Kind.CYLINDER) require(abs(start.x-e.x)<1e-6)
        if(e.kind==Kind.FACE) require(abs(start.z-e.z)<1e-6)
        val end = resolveEnd(start,e,profile.elements.getOrNull(index+1))
        val delta = end-start
        require(end.r >= 0 && delta.length > 1e-8)
        val center = if (e.kind == Kind.ARC) {
            require(e.radius >= delta.length/2 - 1e-9)
            val h = sqrt(max(0.0,e.radius.pow(2) - (delta.length/2).pow(2)))
            (start + end)*0.5 + delta.unit.right * (if(e.cw) h else -h)
        } else if (e.kind == Kind.CENTER_ARC) V(e.centerZ,e.centerX/2) else null
        Segment(start,end,center,e.cw).also { start=end }
    }
    val out = mutableListOf(raw.first())
    for (i in 1 until raw.size) {
        val e = profile.elements[i-1]
        val prev = out.last()
        val next = raw[i]
        if (e.corner == Corner.SHARP) { out.add(next); continue }
        require(e.size > 0)
        val v = prev.b
        val join = if (e.corner == Corner.C) {
            require(prev.center == null && next.center == null)
            Segment(v-prev.tangent(v)*e.size,v+next.tangent(v)*e.size)
        } else {
            val centers = listOf(e.size,-e.size).flatMap { k ->
                val p = runCatching { prev.offset(k) }.getOrNull()
                listOf(e.size,-e.size).flatMap { j ->
                    val q = runCatching { next.offset(j) }.getOrNull()
                    if (p == null || q == null) emptyList() else intersections(p,q)
                }
            }
            centers.map { c ->
                val a = prev.foot(c)
                val b = next.foot(c)
                Segment(a,b,c,(a-c).cross(b-c)<0)
            }.filter { prev.contains(it.a) && next.contains(it.b) && abs(it.radius-e.size)<1e-6 && abs((it.b-it.center!!).length-e.size)<1e-6 }
                .minByOrNull { (it.a-v).length+(it.b-v).length } ?: throw IllegalArgumentException()
        }
        require(prev.contains(join.a) && next.contains(join.b))
        out[out.lastIndex] = prev.copy(b=join.a)
        out.add(join)
        out.add(next.copy(a=join.b))
    }
    return out.filter { (it.b-it.a).length > 1e-8 }
}

fun side(path: List<Segment>, bore: Boolean): Double {
    val delta = path.last().b-path.first().a
    val reverse = if (abs(delta.z)>1e-6) delta.z>0 else if(bore) delta.r>0 else delta.r<0
    val polygon=path.flatMap { it.samples(24) }.let { if(reverse) it.reversed() else it }.toMutableList()
    val front=polygon.first()
    val rear=polygon.last()
    val left=min(front.z,rear.z)-1e6
    val stockEdge=if(bore) polygon.maxOf { it.r }+1e6 else 0.0
    polygon+=listOf(V(left,rear.r),V(left,stockEdge),V(front.z,stockEdge))
    val longest=path.maxBy { if(it.center==null) (it.b-it.a).length else it.angle*it.radius }
    val mid=longest.at(0.5)
    val probe=mid+longest.tangent(mid).right*0.001
    var inside=false
    var prev=polygon.last()
    for(p in polygon) {
        if((p.r>probe.r)!=(prev.r>probe.r)) {
            val cross=p.z+(probe.r-p.r)*(prev.z-p.z)/(prev.r-p.r)
            if(probe.z<cross) inside=!inside
        }
        prev=p
    }
    return if(inside) -1.0 else 1.0
}
val tipDirections = listOf(V(0.0,0.0), V(1.0,1.0), V(-1.0,1.0), V(-1.0,-1.0), V(1.0,-1.0),
    V(1.0,0.0),V(0.0,1.0),V(-1.0,0.0),V(0.0,-1.0),V(0.0,0.0))

fun centrePath(path: List<Segment>, r: Double, bore: Boolean): List<Segment> {
    require(r >= 0)
    if (r==0.0) return path
    val k = side(path,bore)*r
    val offs = path.map { it.offset(k) }
    val out = mutableListOf<Pair<Segment, Segment?>>(offs.first() to path.first())
    for (i in 1 until path.size) {
        val vertex = path[i].a
        val turn = path[i-1].tangent(vertex).cross(path[i].tangent(vertex))
        val prev = out.last().first
        var next = offs[i]
        if (abs(turn)>1e-9) {
            if (turn*k>0) out.add(Segment(prev.b,next.a,vertex,turn<0) to null)
            else {
                val meet = intersections(prev,next).minByOrNull { (it-vertex).length } ?: throw IllegalArgumentException()
                out[out.lastIndex] = prev.copy(b=meet) to path[i-1]
                next = next.copy(a=meet)
            }
        }
        out.add(next to path[i])
    }
    return out.map { (s, original) ->
        if (original != null && s.center == null) require((s.b-s.a).dot(original.b-original.a)>=-1e-7)
        if (original != null && s.center != null && s.radius>1e-5) require(s.angle<=original.angle+1e-6)
        s
    }.filter { (it.b-it.a).length>1e-7 }
}

fun tipPath(path: List<Segment>, r: Double, bore: Boolean, tip: Int = if (bore) 2 else 3) =
    centrePath(path,r,bore).map { it.shift(tipDirections[tip]*r) }

data class Reading(val point: V, val compensated: V?)
fun readings(path: List<Segment>, radius: Double?, bore: Boolean): List<Reading> =
    path.zipWithNext().map { (a,b) ->
        val v = a.b
        val offset = radius?.let {
            val k = it*side(path,bore)
            val s = a.offset(k)
            val t = b.offset(k)
            if ((s.b-t.a).length<1e-6) s.b else intersections(s,t).minByOrNull { p -> (p-v).length } ?: s.b
        }
        Reading(v,offset)
    }
