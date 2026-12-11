package com.noobclaw.accord

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable fun Paywall(store: StoreState, demo: String?, billing: ProBillingRepository,
    privacy: () -> Unit, terms: () -> Unit) {
    val features = listOf(
        Triple(Icons.Outlined.AccountTree,"Unlimited formulas & versions","Compare each material in percentage points"),
        Triple(Icons.Outlined.Layers,"Bases inside formulas","Expand each base into its materials"),
        Triple(Icons.Outlined.EventAvailable,"Maturation, stock & cost","Day 7 / 14 / 28 notes and cost per bottle"),
        Triple(Icons.Outlined.Description,"CSV / PDF import & export","Keep formulas and weighing sheets offline"),
        Triple(Icons.Outlined.Lock,"Biometric lock & Noir","Unlock with Android biometrics, work in black and gold")
    )
    Column(Modifier.fillMaxSize()) {
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(top = 12.dp),
            verticalArrangement = Arrangement.spacedBy(9.dp)) {
            Column(Modifier.fillMaxWidth().background(kraft,RoundedCornerShape(10.dp))
                .border(0.7.dp,Color(0xFFD2BD97),RoundedCornerShape(10.dp)).padding(12.dp)) {
                HorizontalDivider(color = Color(0xFFC0A87B))
                Row(Modifier.fillMaxWidth().heightIn(min = 175.dp),verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f).padding(start = 3.dp)) {
                        Folio("ATELIER",Color(0xFF73521C))
                        Spacer(Modifier.height(12.dp))
                        Text("Accord",fontFamily = serif,fontSize = 44.sp,lineHeight = 46.sp,color = ink)
                        Text("Pro",fontFamily = serif,fontSize = 48.sp,lineHeight = 49.sp,fontStyle = FontStyle.Italic,color = Color(0xFF775628))
                        Spacer(Modifier.height(8.dp))
                        Text(tr("One purchase · No subscription"),Modifier.background(Color(0xFFF8F1E2),RoundedCornerShape(4.dp))
                            .padding(horizontal = 8.dp,vertical = 3.dp),color = ink,fontWeight = FontWeight.Bold,fontSize = 12.sp)
                    }
                    Bottle(Modifier.fillMaxWidth(0.37f).height(178.dp))
                }
                HorizontalDivider(color = Color(0xFFC0A87B))
            }
            Small(tr("Google Play local price"))
            val price = demo ?: store.price
            if (price != null) Text(price,fontSize = 34.sp,lineHeight = 39.sp,fontFamily = mono,fontWeight = FontWeight.Bold)
            else if (store.pricing) LinearProgressIndicator(Modifier.fillMaxWidth().padding(vertical=10.dp))
            else TextButton(onClick = billing::loadPrice) { Text(tr("Retry price")) }
            Rule()
            Heading(tr("Professional atelier tools"))
            features.forEachIndexed { i, (icon,title,detail) ->
                Row(Modifier.fillMaxWidth(),verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(33.dp).background(MaterialTheme.colorScheme.surfaceVariant,RoundedCornerShape(7.dp)),contentAlignment = Alignment.Center) {
                        Icon(icon,null,Modifier.size(19.dp),tint = muted)
                    }
                    Column(Modifier.padding(start = 12.dp).weight(1f)) {
                        Text(tr(title),fontSize = 16.sp,lineHeight = 20.sp,fontWeight = FontWeight.Bold)
                        Small(tr(detail))
                    }
                }
                if (i != features.lastIndex) Rule()
            }
        }
        if (store.message.isNotEmpty()) Small(tr(store.message))
        Spacer(Modifier.height(8.dp))
        Button(onClick = { if (store.price == null) billing.loadPrice() else billing.buy() },
            enabled = !store.busy && !store.pro && (demo != null || store.price != null),
            modifier = Modifier.fillMaxWidth().heightIn(min = 51.dp),shape = RoundedCornerShape(8.dp),
            colors = ButtonDefaults.buttonColors(containerColor = ink,contentColor = Color(0xFFFCF9F2))) {
            if (store.buying) CircularProgressIndicator(Modifier.size(20.dp),color=Color.White,strokeWidth=2.dp)
            else { Icon(Icons.Outlined.Key,null,Modifier.size(20.dp)); Spacer(Modifier.width(8.dp))
                Text(tr(if (store.pro) "Accord Pro" else "Unlock Pro"),fontSize=18.sp,fontWeight=FontWeight.Bold) }
        }
        TextButton(onClick = billing::restore, enabled = !store.busy, modifier = Modifier.align(Alignment.CenterHorizontally)) {
            if (store.restoring) CircularProgressIndicator(Modifier.size(18.dp)) else Text(tr("Restore purchases"),color=textInk)
        }
        Row(Modifier.fillMaxWidth().padding(vertical = 8.dp),horizontalArrangement = Arrangement.Center) {
            Text(tr("Privacy policy"),Modifier.clickable(onClick=privacy),fontSize=11.sp,color=muted)
            Small("  ·  ")
            Text(tr("Google Play Terms"),Modifier.clickable(onClick=terms),fontSize=11.sp,color=muted)
        }
    }
}
