package com.laura.quiltcut

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.*

fun Book.rowLabel(r:RowCut) = "${r.n} × "+r.size.label(m)+" · "+t("scrap")+" "+length(r.tail,m)
fun Book.basicLines():List<Pair<String,String>> {
    val b=p.basics()
    return listOf(
        t("backing") to yards(b.backing,m),
        t(if(p.horizontal)"horizontal" else "vertical") to "${b.panels} × "+length(if(p.horizontal)b.back.w else b.back.h,m),
        t("batting") to b.back.label(m),
        t("binding") to if(b.binding>0) yards(b.bindBuy,m) else t("tooWide"),
        t(if(p.bias)"bias" else "straight") to "${b.binding} × "+length(p.strip,m),
        t("border") to yards(b.borderBuy,m),
        t("strips") to "${b.borders} × "+length(p.border+.5,m),
        "2 + 2" to length(b.side,m)+" / "+length(b.top,m)
    ) + if(p.bias) listOf((t("square")+" · 45°") to ("${b.squares} × "+length(b.squareSize,m))) else emptyList()
}
@Composable fun Book.Cuts() {
    val plans=remember(p){p.plan()}
    var open by remember(library.index) { mutableIntStateOf(plans.firstOrNull()?.f ?: -1) }
    Text(t("order"),color=Sage)
    if(plans.isEmpty()) Action("+ "+t("blocks")) {tab=0;open("blocks")}
    plans.forEach { plan->
        val f=plan.f
        val color=p.fabrics[f].color
        Panel {
            Row(Modifier.fillMaxWidth().clickable {open=if(f==open) -1 else f},
                verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(10.dp)) {
                Image(painterResource(swatches[color]),null,Modifier.size(46.dp).clip(RoundedCornerShape(10.dp)))
                Line(fabric(f),(if(plan.base.invalid)"!" else yards(plan.buy,m))+if(open==f)" ⌃" else " ⌄",big=true)
            }
            if(open==f) {
                HorizontalDivider(color=Edge)
                if(plan.base.invalid) {
                    Text(t("tooWide"),color=Clay)
                    TextButton({open("size")}) {Text(t("edit"))}
                } else {
                    val rows=plan.left.rows
                    val done=plan.stock.done
                    Line(t("wof"),length(p.wof,m))
                    Line(t("total"),length(plan.base.extra,m))
                    Line(t("left"),"${rows.sumOf { it.n }} · ${rows.size} "+t("strips"))
                    if(rows.isNotEmpty()) {
                        Diagram(rows.take(8),p.wof,palette[color])
                        var show by remember(f){ mutableStateOf(false) }
                        val grouped=mutableListOf<MutableList<RowCut>>()
                        for(r in rows) {
                            val prev=grouped.lastOrNull()?.lastOrNull()
                            if(prev?.size==r.size && prev.width==r.width && prev.n==r.n) grouped.last().add(r)
                            else grouped.add(mutableListOf(r))
                        }
                        (if(show) grouped else grouped.take(3)).forEach { group->
                            val r=group.first()
                            Text("${group.size} × "+length(r.width,m)+" → "+rowLabel(r),fontSize=13.sp)
                        }
                        if(grouped.size>3) TextButton({show=!show}) {Text(t(if(show)"close" else "show"))}
                        val first=rows.first()
                        Row(horizontalArrangement=Arrangement.spacedBy(6.dp)) {
                            Button({update(p.cut(plan,false))}) {Text("✓ "+t("cut")+" 1")}
                            if(first.n>1) OutlinedButton({update(p.cut(plan,true))}) {Text(t("cut")+" × ${first.n}")}
                        }
                    } else Text("✓ "+t("done"),color=Sage)
                    if(done.isNotEmpty()) {
                        Line(t("bought"),yards(plan.stock.bought,m))
                        done.forEach { d->
                            Line(t("done")+" · "+d.good,d.size.label(m))
                            if(d.good>0) TextButton({pro {update(p.ruin(plan,d))}}) {Text("✂ "+t("recut"),color=Sage)}
                        }
                        if(done.sumOf { it.ruined }>0) {
                            Line(t("ruined"),done.sumOf { it.ruined }.toString(),Clay)
                            Text(if(plan.more>0) t("more")+" "+yards(plan.more,m) else "✓ "+t("covered"),
                                color=if(plan.more>0) Clay else Sage)
                        }
                    }
                    val spare=plan.left.scraps.maxByOrNull { it.w*it.h }
                    if(spare!=null) Line(t("scrap"),spare.label(m),Sage)
                }
            }
        }
    }
    if(p.stocks.isNotEmpty()) TextButton({confirm={update(p.copy(stocks=emptyList()))}}) {Text(t("reset"))}
    Action("⇩  "+t("export")) {export()}
}
@Composable fun Book.BasicsPage() {
    val data=basicLines()
    fun row(i:Int)=data[i]
    Panel({open("size")}) {
        Row(verticalAlignment=Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(t("size")+"  ✎")
                Text(Size(p.w,p.h).label(m),fontSize=24.sp,color=Indigo)
            }
            Image(painterResource(R.drawable.bundle),null,Modifier.width(122.dp).aspectRatio(164f/125))
        }
    }
    Panel {
        Line(row(0).first,row(0).second,Sage,true,R.drawable.qc_roll)
        HorizontalDivider(color=Edge)
        Text(t("over"))
        Options(listOf("+"+length(4.0,m),"+"+length(8.0,m)),if(p.over==4.0) 0 else 1) {update(p.copy(over=if(it==0)4.0 else 8.0))}
        Options(listOf(t("vertical"),t("horizontal")),if(p.horizontal)1 else 0){update(p.copy(horizontal=it==1))}
        Line(row(1).first,row(1).second)
        Line(row(2).first,row(2).second,Sage,true)
    }
    Panel {
        Line(row(3).first,row(3).second,Clay,true,R.drawable.qc_spool)
        Options(listOf(t("straight"),t("bias")),if(p.bias)1 else 0){update(p.copy(bias=it==1))}
        val widths=listOf(2.0,2.25,2.5,2.75,3.0)
        Choice(t("strip"),widths.map {length(it,m)},widths.indexOf(p.strip)){update(p.copy(strip=widths[it]))}
        Line(t("strips"),row(4).second)
        if(p.bias) Line(row(8).first,row(8).second)
    }
    Action("⇩  "+t("export")) {export()}
    Panel({open("size")}) {
        Line(t("border")+" ✎",row(5).second,Sage,true)
        Line(t("width"),length(p.border,m))
        Line(t("strips"),row(6).second)
        Line("2 + 2",row(7).second)
    }
}
