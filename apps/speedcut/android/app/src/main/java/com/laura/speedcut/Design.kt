package com.laura.speedcut

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.res.*
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.text.input.*
import androidx.compose.ui.text.style.*
import androidx.compose.ui.unit.*
import kotlin.math.*
import java.util.Locale

val base=Color(0xFF11161C)
val panel=Color(0xFF1B222C)
val control=Color(0xFF202833)
val edge=Color(0xFF303A46)
val muted=Color(0xFFA7B4C4)
val white=Color(0xFFF7F9FB)
val blue=Color(0xFF0EA5E9)
val cyan=Color(0xFF39C6FF)
val gold=Color(0xFFFFB52E)
val green=Color(0xFF36DCAB)
val ink=Color(0xFF031722)
val inter=FontFamily(Font(R.font.inter500,FontWeight.Medium),Font(R.font.inter700,FontWeight.Bold))
val jet=FontFamily(Font(R.font.jet700,FontWeight.Bold))
fun num(v:Double,k:Int=0)=String.format(Locale.US,"%,.${k}f",if(abs(v)<.5*10.0.pow(-k)) 0.0 else v)
fun raw(v:Double)=String.format(Locale.US,"%.8f",v).trimEnd('0').trimEnd('.')
fun String.decimal()=trim().replace(',','.').toDoubleOrNull()?.takeIf { it.isFinite() && abs(it)<1e7 }
fun Modifier.box(bg:Color=panel,border:Color=edge,r:Int=16):Modifier {
    val shape=RoundedCornerShape(r.dp)
    return clip(shape).background(bg).border(1.dp,border,shape)
}
@Composable fun Txt(s:String,size:Int=15,c:Color=white,m:Modifier=Modifier,bold:Boolean=true,mono:Boolean=false,
                    align:TextAlign=TextAlign.Start,lines:Int=Int.MAX_VALUE) {
    Text(s,m,color=c,fontSize=size.sp,lineHeight=(size*1.22).sp,fontFamily=if(mono) jet else inter,
        fontWeight=if(bold) FontWeight.Bold else FontWeight.Medium,letterSpacing=(-size*(if(mono) .045 else .022)).sp,
        textAlign=align,maxLines=lines,overflow=TextOverflow.Ellipsis)
}
@Composable fun Glyph(id:Int,c:Color=cyan,size:Int=22) {
    Icon(painterResource(id),null,Modifier.size(size.dp),tint=c)
}
@Composable fun Art(id:Int,m:Modifier) { Image(painterResource(id),null,m) }
@Composable fun CircleButton(id:Int,label:String,bright:Boolean=false,click:()->Unit) {
    Box(Modifier.size(44.dp).clip(RoundedCornerShape(99.dp)).clickable(onClick=click)
        .semantics { contentDescription=label },contentAlignment=Alignment.Center) {
        Box(Modifier.size(37.dp).box(if(bright) blue else control,if(bright) cyan else edge,99),contentAlignment=Alignment.Center) {
            Glyph(id,if(bright) ink else white,20)
        }
    }
}
@Composable fun Header(s:String,id:Int,label:String,click:()->Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min=54.dp),verticalAlignment=Alignment.CenterVertically) {
        Txt(s,26,m=Modifier.weight(1f))
        CircleButton(id,label,id==R.drawable.sc_plus,click)
    }
}
@Composable fun Choice(items:List<String>,index:Int,mini:Boolean=false,dark:Boolean=false,select:(Int)->Unit) {
    Row((if(mini) Modifier.width(96.dp) else Modifier.fillMaxWidth()).box(if(dark) base else control,edge,12)
        .padding(4.dp),horizontalArrangement=Arrangement.spacedBy(2.dp)) {
        items.forEachIndexed { i,s ->
            val active=i==index
            val color=when { !active->Color.Transparent; dark->Color(0xFF32465A);mini->Color(0xFF123E55);else->blue }
            Box(Modifier.weight(1f).clip(RoundedCornerShape(8.dp)).background(color)
                .clickable { select(i) }.semantics { selected=active }.heightIn(min=if(mini) 24.dp else 37.dp),
                contentAlignment=Alignment.Center) {
                Txt(s,if(mini) 13 else 15,when { !active->muted; dark->white; mini->cyan;else->ink },align=TextAlign.Center)
            }
        }
    }
}
@Composable fun Action(s:String,id:Int=0,enabled:Boolean=true,click:()->Unit) {
    Row(Modifier.fillMaxWidth().box(if(enabled) blue else control,if(enabled) cyan else edge,14)
        .clickable(enabled=enabled,onClick=click).heightIn(min=54.dp).padding(8.dp),
        horizontalArrangement=Arrangement.spacedBy(10.dp,Alignment.CenterHorizontally),verticalAlignment=Alignment.CenterVertically) {
        if(id!=0) Glyph(id,ink,20)
        Txt(s,16,if(enabled) ink else muted,align=TextAlign.Center)
    }
}
@Composable fun Option(title:String,image:Int=0,detail:String="",color:Color=white,click:()->Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick=click).heightIn(min=56.dp).padding(horizontal=14.dp,vertical=8.dp),
        horizontalArrangement=Arrangement.spacedBy(12.dp),verticalAlignment=Alignment.CenterVertically) {
        if(image!=0) Art(image,Modifier.size(34.dp))
        Column(Modifier.weight(1f)) {
            Txt(title,16,color)
            if(detail.isNotBlank()) Txt(detail,13,muted,bold=false)
        }
        Glyph(R.drawable.sc_right,muted,16)
    }
}
@Composable fun Entry(label:String,value:String,m:Modifier=Modifier,text:Boolean=false,change:(String)->Unit) {
    Column(m.box(Color(0xFF1A212B),Color(0xFF35414E),11).padding(horizontal=11.dp,vertical=8.dp)) {
        Txt(label,13,muted,bold=false)
        BasicTextField(value,{ if(it.length<=if(text) 56 else 16) change(it) },
            Modifier.fillMaxWidth().heightIn(min=27.dp).semantics { contentDescription=label },
            textStyle=TextStyle(color=white,fontSize=19.sp,fontFamily=if(text) inter else jet,fontWeight=FontWeight.Bold),
            singleLine=true,cursorBrush=SolidColor(cyan),keyboardOptions=KeyboardOptions(keyboardType=if(text) KeyboardType.Text else KeyboardType.Decimal))
    }
}
@Composable fun Badge(s:String,warning:Boolean=false) {
    val c=if(warning) gold else green
    Txt(s,12,c,Modifier.box(c.copy(alpha=.11f),c.copy(alpha=.35f),7).padding(horizontal=6.dp,vertical=3.dp))
}
@Composable fun Rule() { HorizontalDivider(color=edge) }
