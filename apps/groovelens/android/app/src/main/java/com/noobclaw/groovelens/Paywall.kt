package com.noobclaw.groovelens

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Switch
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.unit.dp

@Composable fun Glyph(type: Int,color: Color,modifier: Modifier) {
    Canvas(modifier) {
        val u = size.minDimension/24
        fun loc(x: Int,y: Int) = Offset(x*u,y*u)
        fun line(x: Int,y: Int,xx: Int,yy: Int) = drawLine(color,loc(x,y),loc(xx,yy),1.85f*u,StrokeCap.Round)
        when (type) {
            0 -> {
                line(8,17,8,5); line(8,5,19,2); line(19,2,19,15)
                drawOval(color,loc(2,15),Size(7*u,5*u)); drawOval(color,loc(13,13),Size(7*u,5*u))
            }
            1 -> {
                drawRect(color,loc(2,4),Size(20*u,16*u),style = Stroke(1.7f*u))
                drawPath(Path().apply { moveTo(10*u,8*u); lineTo(16*u,12*u); lineTo(10*u,16*u); close() },color)
            }
            2 -> {
                drawRoundRect(color,loc(8,2),Size(8*u,13*u),CornerRadius(4*u),style = Stroke(1.8f*u))
                drawArc(color,0f,180f,false,loc(4,6),Size(16*u,13*u),style = Stroke(1.7f*u))
                line(12,19,12,22); line(8,22,16,22)
            }
            3 -> for (i in 0..4) { val h = listOf(3,6,8,4,6)[i]; line(3+4*i,12-h,3+4*i,12+h) }
            4 -> { line(3,18,9,12); line(9,12,13,15); line(13,15,20,5); line(16,5,20,5); line(20,5,20,9); line(2,21,22,21) }
            5 -> { for (dy in listOf(0,4,8)) { line(2,8+dy,12,13+dy); line(12,13+dy,22,8+dy) }; line(2,8,12,3); line(12,3,22,8) }
            6 -> { line(4,11,4,21); line(4,21,20,21); line(20,21,20,11); line(12,16,12,2); line(7,7,12,2); line(12,2,17,7) }
            else -> { line(2,8,6,3); line(6,3,18,3); line(18,3,22,8); line(2,8,22,8); line(2,8,12,22); line(12,22,22,8); line(8,8,12,3); line(12,3,16,8) }
        }
    }
}
@Composable fun Paywall(store: StoreState,demoPrice: String?,back: () -> Unit,buy: () -> Unit,restore: () -> Unit,
    retry: () -> Unit,privacy: () -> Unit,terms: () -> Unit) {
    Column(Modifier.fillMaxSize()) {
        Top(label(R.string.pro_page),back)
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,verticalArrangement = Arrangement.spacedBy(8.dp)) {
            WaveBadge(Modifier.fillMaxWidth().height(121.dp))
            Txt("Groovelens Pro",34,bold = true)
            Txt(label(R.string.permanent),15,muted)
            Spacer(Modifier.height(3.dp))
            Column(Modifier.fillMaxWidth().glass(16,panelLight).padding(horizontal = 16.dp,vertical = 11.dp)) {
                Txt("▶  "+label(R.string.local_price),13,lavender)
                val price = demoPrice ?: store.price
                if (price != null) Txt(price,37,bold = true)
                else Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) { Txt(label(R.string.price_wait),17) }
                    Action(label(R.string.try_again),onClick = retry)
                }
            }
            Heading(label(R.string.benefits))
            Column(Modifier.fillMaxWidth().glass().padding(horizontal = 12.dp,vertical = 3.dp)) {
                val names = listOf(R.string.unlimited,R.string.kit,R.string.trainer,R.string.fills,R.string.export_chart,R.string.all_skins)
                val descriptions = listOf(R.string.unlimited_detail,R.string.kit_detail,R.string.trainer_detail,R.string.fills_detail,R.string.export_detail,R.string.skins_detail)
                names.forEachIndexed { i,id ->
                    Row(Modifier.fillMaxWidth().heightIn(min = 48.dp).padding(vertical = 4.dp),verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(11.dp)) {
                        Box(Modifier.size(34.dp).clip(RoundedCornerShape(10.dp)).background(neon[i].copy(.07f))
                            .border(.7.dp,neon[i].copy(.45f),RoundedCornerShape(10.dp)),contentAlignment = Alignment.Center) {
                            Glyph(listOf(3,2,4,5,6,7)[i],neon[i],Modifier.size(19.dp))
                        }
                        Column { Txt(label(id),15,bold = true); Txt(label(descriptions[i]),11,muted) }
                    }
                    if (i < 5) Spacer(Modifier.fillMaxWidth().padding(start = 45.dp).height(.6.dp).background(edge))
                }
            }
        }
        Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp,vertical = 3.dp),horizontalAlignment = Alignment.CenterHorizontally) {
            val status = when (store.notice) {
                Notice.None -> 0; Notice.Pending -> R.string.pending; Notice.Unlocked -> R.string.unlocked
                Notice.Restored -> R.string.restored; Notice.Canceled -> R.string.cancel; Notice.Empty -> R.string.no_order; Notice.Unavailable -> R.string.price_wait
            }
            if (status != 0 && demoPrice == null) Txt(label(status),12,lavender)
            Box(Modifier.fillMaxWidth().heightIn(min = 56.dp).clip(RoundedCornerShape(32.dp))
                .background(Brush.horizontalGradient(listOf(pink,violet))).clickable(enabled = store.phase == Phase.Idle && !store.pro && store.notice != Notice.Pending && demoPrice == null,
                    onClick = if (store.price == null) retry else buy),contentAlignment = Alignment.Center) {
                if (store.phase == Phase.Buying) CircularProgressIndicator(Modifier.size(23.dp),color = midnight)
                else Txt(label(if (store.pro) R.string.unlocked else R.string.unlock)+"   →",19,midnight,true)
            }
            Box(Modifier.fillMaxWidth().heightIn(min = 48.dp).clickable(enabled = store.phase == Phase.Idle,onClick = restore),contentAlignment = Alignment.Center) {
                if (store.phase == Phase.Restoring) CircularProgressIndicator(Modifier.size(20.dp)) else Txt(label(R.string.restore),14,lavender,true)
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.clickable(onClick = privacy).heightIn(min = 48.dp),contentAlignment = Alignment.Center) { Txt(label(R.string.privacy),12,muted) }
                Txt(" · ",12,muted)
                Box(Modifier.clickable(onClick = terms).heightIn(min = 48.dp),contentAlignment = Alignment.Center) { Txt(label(R.string.terms),12,muted) }
            }
        }
    }
}
@Composable fun SettingsPage(language: String,onLanguage: (String) -> Unit,mirror: Boolean,onMirror: (Boolean) -> Unit,
    calibration: () -> Unit,rate: () -> Unit,privacy: () -> Unit,pro: () -> Unit,back: () -> Unit) {
    Top(label(R.string.settings),back)
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(16.dp),verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Action("Groovelens Pro  →",Modifier.fillMaxWidth(),pro)
        Heading(label(R.string.language))
        val tags = listOf("","en","zh-Hans","zh-Hant","ja","ko","de","fr","es","pt-BR","it")
        val names = listOf(label(R.string.system_lang),"English","简体中文","繁體中文","日本語","한국어","Deutsch","Français","Español","Português (Brasil)","Italiano")
        tags.indices.chunked(2).forEach { pair ->
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { pair.forEach { i ->
                Action((if (tags[i] == language) "✓  " else "")+names[i],Modifier.weight(1f)) { onLanguage(tags[i]) }
            } }
        }
        Row(Modifier.fillMaxWidth().glass().padding(12.dp),verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { Txt(label(R.string.mirror)) }; Switch(checked = mirror,onCheckedChange = onMirror)
        }
        listOf(R.string.calibrate to calibration,R.string.rate_app to rate,R.string.privacy to privacy).forEach { (res,action) ->
            Action(label(res),Modifier.fillMaxWidth(),action)
        }
    }
}
