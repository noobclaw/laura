package com.laura.framecut

import kotlin.math.*
import java.util.Locale

fun decimal(n: Double) = String.format(Locale.US,"%.2f",n).trimEnd('0').trimEnd('.')
fun degrees(n: Double) = String.format(Locale.US,"%.1f°",n)
fun fraction(value: Int): String {
    if(value == 0) return ""
    var n = value
    var den = 16
    while(n % 2 == 0) { n /= 2; den /= 2 }
    return "$n/$den"
}
fun measure(x: Double, metric: Boolean, feet: Boolean = false): String {
    if(metric) return (x*25.4).roundToInt().toString()+" mm"
    val ticks = (abs(x)*16).roundToInt()
    val ft = if(feet) ticks/192 else 0
    val rest = ticks-ft*192
    val whole = rest/16
    val part = fraction(rest%16)
    val sign = if(x<0) "−" else ""
    if(ft>0 && rest==0) return "$sign$ft′"
    return sign+(if(ft>0) "$ft′ " else "")+
        (if(whole>0 || part.isEmpty()) "$whole" else "")+
        (if(whole>0 && part.isNotEmpty()) "-" else "")+part+"″"
}
data class Cut(val icon: String, val label: String, val value: String, val locked: Boolean=false)
data class Layout(val kind: String="stair", val mode: String="common", val values: Inputs=defaults) {
    val stair get() = kind=="stair"
    val result = calculate(kind,values)
    fun n(k: String) = result[k] ?: values.getValue(k)
    fun display(k: String,mm: Boolean): String = when(k) {
        "pitch" -> decimal(n(k))+" / 12"
        "count" -> decimal(n(k))
        else -> measure(n(k),mm,k in listOf("rise","run","length","span","common","hip","hipRun","total","stock"))
    }
    fun cuts(mm: Boolean, pro: Boolean, t: (String)->String): List<Cut> {
        fun m(k: String) = display(k,mm)
        val angle = degrees(n("angle"))+" / "+degrees(n("seatAngle"))
        if(stair) return listOf(
            Cut("rise",t("risers"),decimal(n("risers"))+" @ "+m("riser")),
            Cut("run",t("treads"),decimal(n("treads"))+" @ "+m("tread")),
            Cut("ruler",t("length"),m("length")),
            Cut("angle",t("angles"),angle), Cut("rise",t("bottom"),m("bottom")),
            Cut("run",t("run"),m("run")), Cut("ruler",t("throat"),m("throat")),
            Cut("shield","IRC R311.7",t(if(n("pass")==1.0) "pass" else "check")),
            Cut("rise","2R + T",m("comfort")+" · "+t(if(n("comfort") in 24.0..25.0) "pass" else "check"))
        )
        fun premium(i: String,l: String,v: String) = Cut(i,l,if(pro) v else "Pro",!pro)
        return listOf(
            Cut("common",t("common"),m("common")),
            premium("hip",t("hip")+"/"+t("valley"),m("hip")),
            premium("jack",t("difference"),m("jack")+" @ "+m("spacing")),
            Cut("angle",t("angles"),angle), Cut("run",t("run"),m("run")),
            premium("hip",t("hipRun"),m("hipRun")), premium("common",t("tail"),m("tail")),
            premium("ruler",t("total"),m("total")), premium("run",t("seat"),m("seatCut")),
            premium("rise",t("heel"),m("heel")), premium("rise",t("hap"),m("hap"))
        )
    }
    val fields get() = if(stair) listOf("rise","tread","target","thickness") else listOf("pitch","span","ridge","overhang","spacing","seat","depth")
    fun stock() = copy(values=values+mapOf(
        "boardWidth" to if(stair) 12.0 else 8.0,
        "stock" to 12.0*ceil((if(stair) n("length") else if(mode=="hip" || mode=="valley") n("hip")+n("overhang")*n("hipUnit")/12 else n("total"))/12.0)
    ))
    fun lumber(): Inputs {
        val r = calculate("lumber",values+("feet" to n("stock")/12))
        return if(stair) r else r+mapOf("count" to n("count"),"estimate" to r.getValue("boardFeet")*n("count")*(1+0.1*n("waste")))
    }
}
