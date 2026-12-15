package com.laura.decktakeoff

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

@Composable fun Costs(s:Store,edit:(String)->Unit) {
    val d=s.draft
    val rev=DeckRevision("draft",1,d)
    Panel {
        Row(Modifier.fillMaxWidth().clickable { edit("supplier") }.padding(vertical=10.dp),
            horizontalArrangement=Arrangement.spacedBy(12.dp),verticalAlignment=Alignment.CenterVertically) {
            Glyph(R.drawable.dt_store)
            Column(Modifier.weight(1f)) {
                Label(s.t("supplier"),13,false,muted)
                Label(d.supplier,17)
            }
            Glyph(if(s.pro) R.drawable.dt_edit else R.drawable.dt_lock)
        }
    }
    Label(s.t("list"),19)
    Panel {
        rev.lines.forEachIndexed { index,row ->
            if(index>0) HorizontalDivider(color=edge)
            Row(Modifier.fillMaxWidth().clickable { edit(row.key) }.padding(vertical=11.dp),
                Arrangement.spacedBy(9.dp),Alignment.CenterVertically) {
                Sample(row.key)
                Column(Modifier.weight(1f)) {
                    Label(s.t(row.key),15)
                    if(row.key=="boards") Label(s.t(d.material),13,false,muted)
                    if(row.spec.isNotEmpty()) Label(row.spec,12,false,muted)
                    Label("${row.qty} × ${cash(row.cents.toLong())}",14,false,cedar)
                }
                Label(cash(row.amount),15)
            }
        }
    }
    Panel {
        PairRow(s.t("subtotal"),cash(rev.subtotal))
        listOf("markup","tax").forEach { k ->
            PairRow(s.t(k)+" "+num(d[k],100)+"%",cash(if(k=="tax") rev.tax else rev.markup),cedar) { edit(k) }
        }
    }
    Panel(slate,slate) { PairRow(s.t("total"),cash(rev.total),white) }
    Action(s.t("save"),R.drawable.dt_quote) { s.page=2; s.editing=true }
    Label(s.t("pricing"),13,false,muted)
}
@Composable fun Quotes(s:Store) {
    val rev=s.current
    if(s.editing || rev==null) {
        Panel {
            Label(s.t("quote"),18,true,slate,Modifier.padding(vertical=10.dp))
            OutlinedTextField(s.client,{ if(it.length<=60 && it.none(Char::isISOControl)) s.client=it },
                Modifier.fillMaxWidth(),label={ Text(s.t("client")) },singleLine=true)
            PairRow(s.draft.dimensions,cash(DeckRevision("draft",1,s.draft).total))
            val number=(s.history.firstOrNull { it.name==s.client.trim() }?.number ?: 0)+1
            Action(s.t("save")+" · "+s.t("rev")+" $number",if(s.pro) R.drawable.dt_plus else R.drawable.dt_lock) { s.save() }
            if(rev!=null) TextButton(onClick={ s.editing=false; s.client=rev.name }) { Text(s.t("cancel")) }
            Spacer(Modifier.height(6.dp))
        }
    } else {
        Panel {
            HorizontalDivider(thickness=3.dp,color=cedar)
            PairRow(s.t("quote"),s.t("rev")+" "+rev.number,cedar)
            HorizontalDivider(color=edge)
            Label(rev.name,23,true,slate,Modifier.padding(top=15.dp))
            Label(rev.deck.dimensions+" · "+s.t(rev.deck.material),14,false,muted,Modifier.padding(bottom=15.dp))
            HorizontalDivider(color=edge)
            PairRow(s.t("total"),cash(rev.total))
        }
        val old=s.history.find { it.name==rev.name && it.number==rev.number-1 }
        if(old!=null && s.pro) {
            Panel(Color(0xFFEAF8F1),Color(0xFFA4DBBD)) {
                PairRow(s.t("diff"),"Δ "+s.t("rev")+" "+old.number,pine)
                Label(cash(rev.total-old.total,true),30,true,pine)
                rev.changes(old).forEach { c ->
                    val delta=if(c.quantity>0) "+${c.quantity}" else c.quantity.toString()
                    PairRow(s.t(c.key)+"  ${c.before} → ${c.after} ($delta)",cash(c.dollars,true),pine)
                    val detail=rev.changeDetail(old,c.key,s::t)
                    if(detail.isNotEmpty()) Label(detail,13,false,muted)
                }
                if(old.markup!=rev.markup) PairRow(s.t("markup"),cash(rev.markup-old.markup,true),pine)
                if(old.tax!=rev.tax) PairRow(s.t("tax"),cash(rev.tax-old.tax,true),pine)
                HorizontalDivider(color=Color(0xFFA4DBBD))
                PairRow(s.t("beam")+" "+rev.deck.beam,s.t("verified")+" ✓",pine)
            }
        }
        Action(s.t("export"),R.drawable.dt_export) { if(s.pro) s.export(rev,old) else s.page=3 }
        TextButton(onClick={ s.client=rev.name; s.editing=true }) { Text(s.t("save")+" · "+s.draft.dimensions) }
    }
    if(s.history.isNotEmpty()) {
        Label(s.t("history"),19)
        Panel {
            s.history.forEach { snap ->
                PairRow(snap.name+" · "+s.t("rev")+" "+snap.number,cash(snap.total),cedar) {
                    s.current=snap; s.client=snap.name; s.draft=snap.deck; s.editing=false
                }
            }
        }
    }
}
@Composable fun Pro(s:Store) {
    val price=s.product?.oneTimePurchaseOfferDetails?.formattedPrice ?: "$19.99"
    Column(Modifier.fillMaxWidth(),horizontalAlignment=Alignment.CenterHorizontally) {
        Label(s.t("once"),22)
        Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)) {
            Label(price,33,true,cedar)
            Column { Label(s.t("lifetime"),14); Label(s.t("zero"),13,false,muted) }
        }
    }
    Panel {
        listOf("features","takeoff","list","supplier","diff","export").forEachIndexed { i,key ->
            if(i>0) HorizontalDivider(color=edge)
            Row(Modifier.heightIn(min=45.dp),verticalAlignment=Alignment.CenterVertically) {
                Label(s.t(key),14,i==0,slate,Modifier.weight(1f))
                Label(if(i==0) s.t("free") else if(i<=2) "✓" else "–",14,true,muted,Modifier.weight(.32f))
                Label(if(i==0) "Pro" else "✓",14,true,pine,Modifier.weight(.24f))
            }
        }
    }
    if(s.pro) Label("✓ "+s.t("forever"),18,true,pine)
    else Action(s.t("unlock")+" · "+price,R.drawable.dt_unlock) { s.buy() }
    TextButton(onClick={ s.connect(true) },modifier=Modifier.fillMaxWidth()) { Text(s.t("restore")) }
    Panel {
        var menu by remember { mutableStateOf(false) }
        PairRow(s.t("language"),languageNames[languages.indexOf(s.lang)],cedar) { menu=true }
        DropdownMenu(menu,{ menu=false }) {
            languageNames.forEachIndexed { i,name ->
                DropdownMenuItem(text={ Label(name) },onClick={ s.settings(languages[i]); menu=false })
            }
        }
        TextButton(onClick={ s.privacy() }) { Text(s.t("privacy")) }
    }
}
