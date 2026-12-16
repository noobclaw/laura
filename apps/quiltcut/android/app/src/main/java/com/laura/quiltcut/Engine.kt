package com.laura.quiltcut

import kotlinx.serialization.Serializable
import java.util.Locale
import kotlin.math.*

const val SEAM = .25
private const val EPS = 1e-8
fun up(value: Double) = ceil(value - EPS).toInt()
fun purchase(inches: Double, quarter: Boolean = false): Double {
    val step = if (quarter) 9.0 else 4.5
    return up(inches / step) * step
}
fun number(x: Double) = String.format(Locale.US,"%.5f",x).trimEnd('0').trimEnd('.')
fun display(x: Double, metric: Boolean) = number(if (metric) x * 2.54 else x)
fun inches(text: String, metric: Boolean) = text.trim().replace(',','.').toDoubleOrNull()
    ?.let { it / if (metric) 2.54 else 1.0 }?.takeIf { it.isFinite() && it in .125..500.0 }
fun length(x: Double, metric: Boolean) = display(x,metric) + if(metric) " cm" else "″"
fun yards(x: Double, metric: Boolean): String {
    if(metric) return number(x*.0254) + " m"
    val eighths = up(x/4.5)
    val whole = eighths/8
    val part = listOf("","1/8","1/4","3/8","1/2","5/8","3/4","7/8")[eighths%8]
    return listOfNotNull(whole.takeIf { it>0 || part.isEmpty() }?.toString(),part.ifEmpty { null }).joinToString(" ")+" yd"
}
@Serializable data class Size(val w:Double,val h:Double) {
    fun label(m:Boolean) = display(w,m)+" × "+length(h,m)
    fun fits(s:Size) = w+EPS>=s.w && h+EPS>=s.h
}
@Serializable data class Fabric(val name:String,val color:Int,val custom:Boolean=false)
val types = listOf("panel","star","nine","square","rectangle","hst","qst","geese","border","sashing")
@Serializable data class Block(val type:String,val w:Double,val h:Double,val count:Int,val a:Int,val b:Int=2) {
    val paired get() = type in listOf("star","nine","hst","qst","geese")
    fun pieces():List<Piece> {
        fun square(f:Int,x:Double,n:Int)=Piece(f,Size(x,x),n)
        val cell=w/3
        return when(type) {
            "star" -> listOf(square(a,cell+.5,count),square(b,cell+.5,4*count),
                square(a,cell+1.25,2*count),square(b,cell+1.25,2*count))
            "nine" -> listOf(square(a,cell+.5,5*count),square(b,cell+.5,4*count))
            "hst","qst" -> {
                val side=w+if(type=="hst") .875 else 1.25
                val n=(count+1)/2
                listOf(square(a,side,n),square(b,side,n))
            }
            "geese" -> listOf(Piece(a,Size(w+.5,h+.5),count),square(b,h+.5,2*count))
            else -> listOf(Piece(a,Size(w+2*SEAM,h+2*SEAM),count))
        }
    }
}
data class Piece(val fabric:Int,val size:Size,val n:Int)
@Serializable data class Done(val size:Size,val good:Int,val ruined:Int)
@Serializable data class Stock(val fabric:Int,val scraps:List<Size>,val done:List<Done>,val bought:Double,val original:Double)
@Serializable data class Project(
    val name:String="",val w:Double=60.0,val h:Double=72.0,val wof:Double=42.0,
    val quarter:Boolean=false,val rotate:Boolean=false,val over:Double=8.0,
    val horizontal:Boolean=false,val bias:Boolean=false,val strip:Double=2.5,val border:Double=3.0,
    val fabrics:List<Fabric> = listOf("indigo","clay","linen","sage","gold").mapIndexed { i,key->Fabric(key,i) },
    val blocks:List<Block> = listOf(Block("panel",36.0,48.0,1,2),Block("star",12.0,12.0,5,0),
        Block("nine",12.0,12.0,5,4),Block("star",12.0,12.0,4,1),Block("nine",12.0,12.0,4,3)),
    val stocks:List<Stock> = emptyList(),val step:Int=0
) {
    fun plan():List<Plan> = blocks.flatMap { it.pieces() }.groupBy { it.fabric }.toSortedMap().map { (f,ps) ->
        val needs = ps.groupBy { it.size }.map { (s,group) ->
            val turned = rotate && s.h<=wof+EPS && (s.w>wof+EPS ||
                up(group.sumOf { it.n } / floor((wof+EPS)/s.h))*s.w <
                up(group.sumOf { it.n } / floor((wof+EPS)/s.w))*s.h)
            Need(s,if(turned) Size(s.h,s.w) else s,group.sumOf { it.n })
        }.sortedWith(compareByDescending<Need>{it.cut.h}.thenByDescending{it.cut.w}.thenByDescending{it.key.w})
        val saved=stocks.firstOrNull { it.fabric==f }
        val base=saved?.let { Quote(it.original,false) } ?: pack(needs,wof,emptyList()).let { Quote(it.extra,it.invalid) }
        val buy=purchase(base.extra,quarter)
        val stock=saved ?: Stock(f,listOf(Size(wof,buy)),emptyList(),buy,base.extra)
        val pending=needs.map { n->n.copy(n=n.n-(stock.done.find { it.size==n.key }?.good ?: 0)) }
        val left=pack(pending,wof,stock.scraps)
        Plan(f,base,buy,stock,left,purchase(left.extra,quarter),needs)
    }
    fun cut(plan:Plan,all:Boolean):Project {
        val row=plan.left.rows.firstOrNull() ?: return this
        val n=if(all) row.n else 1
        val old=plan.stock
        val stock=old.scraps.toMutableList()
        val extra=if(row.source<0) plan.more else 0.0
        if(extra>0) stock.add(Size(wof,extra))
        split(stock,if(row.source<0) stock.lastIndex else row.source,row.size,n)
        val d=old.done.find { it.size==row.key } ?: Done(row.key,0,0)
        return replace(old.copy(scraps=stock,bought=old.bought+extra,
            done=old.done.filterNot { it.size==row.key }+d.copy(good=d.good+n)))
    }
    fun ruin(plan:Plan,d:Done):Project {
        if(d.good<=0) return this
        return replace(plan.stock.copy(done=plan.stock.done.map {
            if(it.size==d.size) it.copy(good=it.good-1,ruined=it.ruined+1) else it
        }))
    }
    private fun replace(s:Stock)=copy(stocks=stocks.filterNot { it.fabric==s.fabric }+s)
}
data class Need(val key:Size,val cut:Size,val n:Int)
data class RowCut(val key:Size,val size:Size,val width:Double,val n:Int,val source:Int) {
    val tail get()=max(0.0,width-size.w*n)
}
data class Packing(val rows:List<RowCut>,val extra:Double,val scraps:List<Size>,val invalid:Boolean)
data class Quote(val extra:Double,val invalid:Boolean)
data class Plan(val f:Int,val base:Quote,val buy:Double,val stock:Stock,val left:Packing,val more:Double,val needs:List<Need>)

private fun split(stock:MutableList<Size>,i:Int,s:Size,n:Int) {
    val sheet=stock.removeAt(i)
    if(sheet.h-s.h>EPS) stock.add(Size(sheet.w,sheet.h-s.h))
    if(sheet.w-s.w*n>EPS) stock.add(Size(sheet.w-s.w*n,s.h))
}
// Guillotine strips. Prefer the smallest fitting offcut and never count a used area twice.
fun pack(needs:List<Need>,wof:Double,scraps:List<Size>):Packing {
    val rows=mutableListOf<RowCut>()
    val stock=scraps.toMutableList()
    var extra=0.0
    for(need in needs) {
        val s=need.cut
        if(s.w>wof+EPS) return Packing(emptyList(),0.0,emptyList(),true)
        var left=need.n
        while(left>0) {
            val i=stock.indices.filter { stock[it].fits(s) }.minByOrNull { stock[it].w*stock[it].h } ?: -1
            if(i<0) { extra+=s.h; stock.add(Size(wof,s.h)) }
            val idx=if(i<0) stock.lastIndex else i
            val width=stock[idx].w
            val n=min(left,floor((width+EPS)/s.w).toInt())
            rows.add(RowCut(need.key,s,width,n,i))
            split(stock,idx,s,n)
            left-=n
        }
    }
    return Packing(rows,extra,stock,false)
}

data class Basics(val back:Size,val panels:Int,val backing:Double,val binding:Int,val bindBuy:Double,
    val side:Double,val top:Double,val borders:Int,val borderBuy:Double,
    val squares:Int,val squareSize:Double)
fun Project.basics():Basics {
    val back=Size(w+over,h+over)
    val across=if(horizontal) back.h else back.w
    val panels=max(1,up((across-.5)/(wof-.5)))
    val backing=panels*if(horizontal) back.w else back.h
    val run=2*(w+h)+12
    var count=up(run/(wof-strip))
    var amount=count*strip
    var squares=0
    var squareSize=0.0
    if(bias) {
        // Center N parallel 45° bands on each square. The narrow edges lose
        // floor(N²/2)+N strip widths in total. Allow one more width per join.
        amount=Double.POSITIVE_INFINITY
        val diagonal=sqrt(2.0)
        for(n in 1..floor(wof*diagonal/strip).toInt()) {
            val loss=(n*n/2+2*n)*strip
            val maxSide=floor(wof*8+EPS)/8
            val usable=n*diagonal*maxSide-loss
            if(usable<=EPS || (n+1)*strip>=maxSide*diagonal) continue
            val sheets=up(run/usable)
            val required=max((run/sheets+loss)/(n*diagonal),(n+1)*strip/diagonal)
            val side=up(required*8)/8.0
            if(side*sheets<amount) {
                amount=side*sheets
                count=n*sheets
                squares=sheets
                squareSize=side
            }
        }
    }
    val edge=up((2*(h+.5)+2*(w+2*border+.5))/(wof-(border+.5)))
    return Basics(back,panels,purchase(backing,quarter),count,purchase(amount,quarter),h+.5,w+2*border+.5,
        edge,purchase(edge*(border+.5),quarter),squares,squareSize)
}
