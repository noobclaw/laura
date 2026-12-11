package com.laura.lathewise

import kotlin.math.*

private fun line(through: V, direction: V) = Segment(through,through+direction)
private fun circle(e: Element): Segment {
    require(e.radius>0)
    val center=V(e.centerZ,e.centerX/2)
    return Segment(center+V(e.radius,0.0),center+V(0.0,e.radius),center,e.cw)
}

/** Solve a missing end by intersecting the two supporting primitives in radius space. */
fun resolveEnd(start: V,e: Element,next: Element?): V {
    if(e.endAt==EndAt.TARGET) {
        when(e.kind) {
            Kind.FACE -> return V(start.z,e.x/2)
            Kind.CYLINDER -> return V(e.z,start.r)
            Kind.LINE,Kind.ARC -> return V(e.z,e.x/2)
            else -> Unit
        }
    }
    val current=when(e.kind) {
        Kind.FACE -> line(start,V(0.0,1.0))
        Kind.CYLINDER -> line(start,V(-1.0,0.0))
        Kind.ANGLE -> {
            val angle=Math.toRadians(e.degrees)
            line(start,V(-cos(angle),sin(angle)))
        }
        Kind.CENTER_ARC -> circle(e).also { require(abs((start-it.center!!).length-e.radius)<1e-6) }
        else -> throw IllegalArgumentException("An endpoint is required")
    }
    val other=when(e.endAt) {
        EndAt.X -> line(V(0.0,e.x/2),V(1.0,0.0))
        EndAt.Z,EndAt.TARGET -> line(V(e.z,0.0),V(0.0,1.0))
        EndAt.NEXT -> {
            requireNotNull(next)
            when(next.kind) {
                Kind.CYLINDER -> line(V(0.0,next.x/2),V(-1.0,0.0))
                Kind.FACE -> line(V(next.z,0.0),V(0.0,1.0))
                Kind.CENTER_ARC -> circle(next)
                else -> throw IllegalArgumentException("Next element needs a fixed diameter, face or centre")
            }
        }
    }
    val candidates=intersections(current,other).distinct()
    require(candidates.isNotEmpty())
    val forward=candidates.filter { (it-start).length>1e-7 }.ifEmpty { candidates }
    val sorted=forward.sortedBy { p ->
        if(current.center!=null) Segment(start,p,current.center,e.cw).angle else {
            val t=(p-start).dot(current.tangent(start))
            if(abs(current.tangent(start).z)<1e-9) (p-start).length else if(t>=0) t else 1e12-t
        }
    }
    return if(e.alternate && sorted.size>1) sorted[1] else sorted.first()
}
