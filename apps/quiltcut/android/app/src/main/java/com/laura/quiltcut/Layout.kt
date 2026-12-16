package com.laura.quiltcut

data class Tile(val b:Block,val x:Double,val y:Double)
fun Project.layout():List<Tile> {
    val result=mutableListOf<Tile>()
    val xs=sortedSetOf(0.0)
    val ys=sortedSetOf(0.0)
    val queue=blocks.sortedBy { it.type!="panel" }.toMutableList()
    val skipped=mutableSetOf<Size>()
    while(queue.isNotEmpty() && result.size<400) {
        val b=queue.removeAt(0)
        if(Size(b.w,b.h) in skipped) continue
        var next:Tile?=null
        if(result.isEmpty() && b.type=="panel" && b.w<=w && b.h<=h)
            next=Tile(b,(w-b.w)/2,(h-b.h)/2)
        else search@ for(y in ys) for(x in xs) {
            if(x+b.w<=w+1e-8 && y+b.h<=h+1e-8 && result.none {
                x<it.x+it.b.w-1e-8 && y<it.y+it.b.h-1e-8 && x+b.w>it.x+1e-8 && y+b.h>it.y+1e-8
            }) { next=Tile(b,x,y); break@search }
        }
        if(next==null) { skipped.add(Size(b.w,b.h)); continue }
        result.add(next)
        xs.add(next.x+b.w); ys.add(next.y+b.h)
        if(b.count>1) queue.add(b.copy(count=b.count-1))
    }
    return result
}
