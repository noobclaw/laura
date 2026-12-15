package com.laura.decktakeoff

import java.math.BigDecimal
import java.math.RoundingMode
import java.util.Locale
import kotlin.math.abs

// All lengths are micrometres. Prices are USD cents and percentages are basis points.
const val INCH = 25400
const val FT = 12 * INCH
const val M = 1000000
val sizes = listOf("2×8", "2×10", "2×12")
val materials = listOf("composite","cedar","treated")
val items = listOf("boards","joists","beams","rim","posts","footings","rails","hangers","clips","screws")
val prices = listOf(8500,3800,4200,3500,7200,2500,12500,350,45,8)
val defaults = mapOf(
    "length" to 20*FT, "width" to 14*FT, "height" to 3*FT,
    "boardWidth" to 139700, "gap" to 3175, "stock" to 20, "material" to 0,
    "direction" to 0, "joist" to 1, "spacing" to 16, "beam" to 1, "ply" to 2,
    "post" to 1, "left" to 1, "right" to 1, "front" to 1, "back" to 0,
    "fastener" to 0, "waste" to 1000, "tax" to 0, "markup" to 0
) + items.zip(prices)
val limits = mapOf("length" to FT..100*FT,"width" to FT..100*FT,"height" to 1..40*FT,
    "boardWidth" to 2*INCH..12*INCH,"gap" to 0..INCH,"waste" to 0..10000,
    "tax" to 0..10000,"markup" to 0..50000)
fun valid(key:String, n:Int):Boolean = when(key) {
    "joist","beam","material" -> n in 0..2
    "stock" -> n in listOf(12,16,20)
    "spacing" -> n in listOf(12,16,24)
    "ply" -> n in 1..4
    in items -> n in 0..9999999
    else -> n in (limits[key] ?: 0..1)
}
fun parseNumber(s:String, scale:Int):Int? = runCatching {
    require(Regex("[0-9]{0,8}([.,][0-9]{0,6})?").matches(s))
    BigDecimal(s.replace(',','.')).multiply(scale.toBigDecimal()).setScale(0,RoundingMode.HALF_UP).intValueExact()
}.getOrNull()
fun num(value:Int,scale:Int=1) = value.toBigDecimal().divide(scale.toBigDecimal(),6,RoundingMode.HALF_UP)
    .stripTrailingZeros().toPlainString()
fun lengthText(n:Int, metric:Boolean) = if(metric) num(n,M)+" m" else
    if(n%FT==0) "${n/FT}′" else "${n/FT}′ ${num(n%FT,INCH)}″"
fun cash(n:Long, signed:Boolean=false) = (if(n<0) "−" else if(signed && n>0) "+" else "")+
    String.format(Locale.US,"$%,d.%02d",abs(n)/100,abs(n)%100)
private fun up(n:Int,d:Int) = (n+d-1)/d
private fun rate(n:Long,bps:Int) = (n*bps+5000)/10000

data class Line(val key:String,val qty:Int,val cents:Int,val spec:String) {
    val amount get() = qty.toLong()*cents
}
data class Deck(val inputs:Map<String,Int> = defaults,val supplier:String="Cedar Ridge Lumber",val metric:Boolean=false) {
    init {
        require(inputs.keys==defaults.keys && inputs.all { valid(it.key,it.value) })
        require(supplier.length<=60 && supplier.none { it.isISOControl() })
    }
    operator fun get(key:String) = inputs.getValue(key)
    fun set(key:String,n:Int) = copy(inputs=inputs+(key to n))
    fun dim(n:Int) = lengthText(n,metric)
    val rotated get() = this["direction"]==1
    val run get() = this[if(rotated) "width" else "length"]
    val depth get() = this[if(rotated) "length" else "width"]
    val rows get() = up(depth+this["gap"],this["boardWidth"]+this["gap"])
    val stock get() = this["stock"]*FT
    val joists get() = up(run,this["spacing"]*INCH)+1
    val beamRows get() = up(depth,10*FT)
    val supports get() = up(run,10*FT)+1
    val material get() = materials[this["material"]]
    val beam get() = sizes[this["beam"]]
    val post get() = if(this["post"]==1) "6×6" else "4×4"
    val dimensions get() = dim(this["length"])+" × "+dim(this["width"])
    val area get() = String.format(Locale.US,"%.2f",run.toDouble()*depth/(if(metric) 1e12 else FT.toDouble()*FT))
        .trimEnd('0').trimEnd('.')+if(metric) " m²" else " ft²"
    val cuts get() = buildList {
        if(run>=stock) add("${rows*(run/stock)} × ${dim(stock)}")
        if(run%stock>0) add("$rows × ${dim(run%stock)}")
    }.joinToString(" + ")
    fun lines():List<Line> {
        // Each row gets full stock boards and at most one tail. Pack equal tails together.
        val tail = run%stock
        val raw = rows*(run/stock) + if(tail==0) 0 else up(rows,stock/tail)
        val boards = up(raw*(10000+this["waste"]),10000)
        val rail = (this["left"]+this["right"])*up(this["width"],6*FT) +
            (this["front"]+this["back"])*up(this["length"],6*FT)
        val count = beamRows*supports
        val crossings = joists + up(run,stock)-1
        val joist = sizes[this["joist"]]
        fun line(key:String,qty:Int,spec:String="") = Line(key,qty,this[key],spec)
        return listOf(
            line("boards",boards,"${dim(stock)} · ${num(this["boardWidth"],INCH)}″"),
            line("joists",joists,"$joist × ${dim(depth)} · ${this["spacing"]}″ OC"),
            line("beams",beamRows*this["ply"],"$beam × ${dim(run)} · ${this["ply"]}×"),
            line("rim",2,"$joist × ${dim(run)}"),
            line("posts",count,"$post × ${dim(this["height"])}"),
            line("footings",count,post),
            line("rails",rail,dim(6*FT)),
            line("hangers",joists*2,joist),
            if(this["fastener"]==0) line("clips",(rows+1)*crossings) else line("screws",2*rows*crossings)
        )
    }
}
data class Change(val key:String,val quantity:Int,val dollars:Long, val before:Int, val after:Int)
data class DeckRevision(val name:String,val number:Int,val deck:Deck,val lines:List<Line> = deck.lines()) {
    init { require(name.isNotBlank() && name.length<=60 && name.none { it.isISOControl() } && number>0) }
    val subtotal get() = lines.sumOf { it.amount }
    val markup get() = rate(subtotal,deck["markup"])
    val tax get() = rate(subtotal+markup,deck["tax"])
    val total get() = subtotal+markup+tax
    fun verify(rendered:List<Line>) {
        // Check nominal member labels independently of the BOM formatter.
        val expected=mapOf("joists" to sizes[deck["joist"]],"beams" to sizes[deck["beam"]],
            "rim" to sizes[deck["joist"]],"posts" to deck.post,"footings" to deck.post,
            "hangers" to sizes[deck["joist"]])
        check(expected.all { (key,size) ->
            rendered.singleOrNull { it.key==key }?.spec?.substringBefore(" ")==size
        }) { "Member label differs from the locked selection" }
        check(lines==deck.lines() && rendered==lines) { "Locked takeoff mismatch" }
    }
    private fun comparable(old:DeckRevision) =
        if(old.deck.metric==deck.metric) old.lines else old.deck.copy(metric=deck.metric).lines()
    fun changeDetail(old:DeckRevision,key:String,t:(String)->String):String {
        val a=comparable(old).find { it.key==key } ?: return ""
        val b=lines.find { it.key==key } ?: return ""
        return buildList {
            if(key=="boards" && deck.material!=old.deck.material)
                add(t(old.deck.material)+" → "+t(deck.material))
            if(a.spec!=b.spec) add(a.spec+" → "+b.spec)
            if(a.cents!=b.cents) add(cash(a.cents.toLong())+" → "+cash(b.cents.toLong()))
        }.joinToString("  ·  ")
    }
    fun changes(old:DeckRevision) = items.mapNotNull { key ->
        val a=comparable(old).find { it.key==key }
        val b=lines.find { it.key==key }
        if(a==b && !(key=="boards" && old.deck.material!=deck.material)) null else
            Change(key,(b?.qty?:0)-(a?.qty?:0),(b?.amount?:0L)-(a?.amount?:0L),a?.qty?:0,b?.qty?:0)
    }
}
