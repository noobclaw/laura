package com.laura.pooldose

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.graphics.drawscope.*
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.*
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.*
import kotlin.math.*

val ink=Color(0xFF0B243E)
val muted=Color(0xFF516982)
val teal=Color(0xFF006D80)
val aqua=Color(0xFF50F0D0)
val tint=Color(0xFFDCF8F5)
val soft=Color(0xFFF2F7FA)
val edge=Color(0xFFDBE6ED)
val navy=Color(0xFF071F39)
val white=Color.White
val marine=Brush.linearGradient(listOf(Color(0xFF061C36),Color(0xFF0A4059)))
val blue=Color(0xFF0383CB)
val orange=Color(0xFFEB7835)
val fonts=FontFamily(Font(R.font.inter500,FontWeight.Medium),Font(R.font.inter700,FontWeight.Bold))
val zones=listOf("corrosive","balanced","scaling")
val productKeys=listOf("liquid","liquid","hypo","hypo","acid","acid","acid","acid","baking","ash","calcium","calcium","stabilizer","salt","boric")
val strengths=listOf("10%","12.5%","65%","73%","31.45%","14.5%","31.45%","14.5%","","","77%","100%","","99.8%","100%")
fun Store.label(i:Int) = when(i) {
    0,2,3,4,7 -> keys[i].uppercase()
    1 -> "pH"
    else -> t(keys[i])
}
fun Modifier.panel(radius:Int=18,bg:Color=white,line:Color=edge):Modifier {
    val shape=RoundedCornerShape(radius.dp)
    return clip(shape).background(bg).border(1.dp,line,shape)
}
fun Modifier.padX() = padding(horizontal=20.dp)
@Composable fun Txt(value:String,size:Int=15,c:Color=ink,bold:Boolean=true,mod:Modifier=Modifier,center:Boolean=false) {
    Text(value,mod,color=c,fontFamily=fonts,fontWeight=if(bold) FontWeight.Bold else FontWeight.Medium,
        fontSize=size.sp,lineHeight=(size*1.22).sp,letterSpacing=(-size*.026).sp,textAlign=if(center) TextAlign.Center else TextAlign.Start)
}
@Composable fun Pic(res:Int,size:Int=22,c:Color=teal,description:String?=null) {
    Icon(painterResource(res),description,Modifier.size(size.dp),tint=c)
}
@Composable fun Gap(n:Int=12) { Spacer(Modifier.size(n.dp)) }
@Composable fun Line(mod:Modifier=Modifier,content:@Composable RowScope.()->Unit) {
    Row(mod.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.SpaceBetween,content=content)
}
@Composable fun RoundIcon(res:Int,desc:String,bg:Color=white,fg:Color=ink,onClick:()->Unit) {
    Box(Modifier.size(44.dp).clip(CircleShape).background(bg).clickable(onClick=onClick),contentAlignment=Alignment.Center) { Pic(res,22,fg,desc) }
}
@Composable fun Action(title:String,icon:Int?=null,bg:Color=teal,fg:Color=white,click:()->Unit) {
    Row(Modifier.fillMaxWidth().panel(15,bg,if(bg==white) edge else bg).clickable(onClick=click)
        .heightIn(min=52.dp).padding(10.dp),horizontalArrangement=Arrangement.Center,verticalAlignment=Alignment.CenterVertically) {
        if(icon!=null) { Pic(icon,21,fg); Gap(8) }
        Txt(title,16,fg,mod=Modifier.weight(1f,false),center=true)
    }
}
@Composable fun Input(label:String,value:String,u:String="",numeric:Boolean=true,change:(String)->Unit) {
    Column {
        Txt(label,13,muted)
        Gap(6)
        Line(Modifier.panel(13).heightIn(min=50.dp).padding(horizontal=10.dp)) {
            BasicTextField(value,{ if(it.length<=if(numeric) 14 else 80) change(it) },
                Modifier.weight(1f).semantics { contentDescription=label }.padding(vertical=10.dp),
                textStyle=TextStyle(color=ink,fontSize=18.sp,fontFamily=fonts,fontWeight=FontWeight.Bold),
                keyboardOptions=KeyboardOptions(keyboardType=if(numeric) KeyboardType.Decimal else KeyboardType.Text),singleLine=true)
            if(u.isNotEmpty()) Txt(u,13,muted,false)
        }
    }
}
@Composable fun Ocean(mod:Modifier=Modifier,content:@Composable BoxScope.()->Unit) {
    Box(mod.background(marine)) {
        Image(painterResource(R.drawable.wavesbg),null,Modifier.matchParentSize(),contentScale=ContentScale.FillBounds)
        content()
    }
}
@Composable fun Store.Gauge(w:Water) {
    val z=Chem.zone(w.lsi)+1
    val colors=listOf(Color(0xFF59B9FF),aqua,Color(0xFFFFAE58))
    Box(Modifier.fillMaxWidth().height(185.dp),contentAlignment=Alignment.TopCenter) {
        Canvas(Modifier.fillMaxSize()) {
            val r=min(130.dp.toPx(),size.width*.39f)
            val o=Offset(center.x,148.dp.toPx())
            fun point(t:Double,k:Float)=Offset(o.x-r*k*cos(PI*t).toFloat(),o.y-r*k*sin(PI*t).toFloat())
            listOf(.016f to .228f,.274f to .726f,.772f to .984f).forEachIndexed { i,(a,b) ->
                drawArc(colors[i],180+180*a,180*(b-a),false,o-Offset(r,r),Size(2*r,2*r),style=Stroke(14.dp.toPx(),cap=StrokeCap.Round))
            }
            repeat(41) {
                drawLine(white.copy(alpha=if(it%5==0) .75f else .42f),point(it/40.0,.87f),point(it/40.0,if(it%5==0) .79f else .83f),1.3.dp.toPx())
            }
            val p=point(((w.lsi+.6)/1.2).coerceIn(0.0,1.0),1f)
            drawCircle(navy,13.5.dp.toPx(),p)
            drawCircle(white,11.dp.toPx(),p)
            drawCircle(Color(0xFF0E485B),6.5.dp.toPx(),p)
        }
        Column(Modifier.padding(top=52.dp),horizontalAlignment=Alignment.CenterHorizontally) {
            Txt("LSI  ⓘ",14,white)
            Txt(w.score,48,white)
            Gap(4)
            Txt((if(z==1) "✓ " else "")+t(zones[z]),12,colors[z],mod=Modifier.clip(CircleShape).background(colors[z].copy(alpha=.14f)).padding(horizontal=11.dp,vertical=5.dp))
        }
        Line(Modifier.align(Alignment.BottomCenter).widthIn(max=288.dp).padding(start=3.dp,end=3.dp,bottom=9.dp)) {
            Txt("-0.6",13,white,false); Txt("+0.6",13,white,false)
        }
    }
}
@Composable fun Diagram(i:Int,dims:List<String>,u:String) {
    val bmp=ImageBitmap.imageResource(listOf(R.drawable.diagram0,R.drawable.diagram1,R.drawable.diagram2,R.drawable.diagram3)[i])
    val measurer=rememberTextMeasurer()
    Canvas(Modifier.fillMaxWidth().aspectRatio(378f/190)) {
        drawImage(bmp,dstSize=IntSize(size.width.roundToInt(),size.height.roundToInt()),filterQuality=FilterQuality.High)
        val k=size.width/378
        fun mark(s:String,x:Float,y:Float,a:Float) {
            val origin=Offset(x*k,y*k)
            val layout=measurer.measure(s.take(8)+" "+u,TextStyle(color=ink,fontSize=(12*k).toSp(),fontFamily=fonts,fontWeight=FontWeight.Bold))
            rotate(a,origin) { drawText(layout,topLeft=origin-Offset(layout.size.width/2f,layout.size.height/2f)) }
        }
        if(i==1) mark(dims[0],190f,8f,0f) else {
            mark(dims[0],243f,45f,20.8f)
            mark(if(i==3) dims[1]+"/"+dims[3] else dims[1],78f,35f,-26.56f)
        }
        mark(dims[2],337f,142f,0f)
    }
}
@Composable fun TrendChart(entries:List<Water>) {
    Canvas(Modifier.fillMaxWidth().height(114.dp).padding(7.dp)) {
        repeat(4) { val y=size.height*it/3
            drawLine(edge,Offset(0f,y),Offset(size.width,y),pathEffect=PathEffect.dashPathEffect(floatArrayOf(7f,7f))) }
        listOf(blue,orange).forEachIndexed { j,c ->
            val values=entries.map { it.v[j] }
            val lo=min(values.minOrNull() ?: 0.0,if(j==0) 1.5 else 7.2)
            val hi=max(values.maxOrNull() ?: 1.0,if(j==0) 5.0 else 8.2)
            val pts=values.mapIndexed { index,v -> Offset(if(values.size==1) center.x else size.width*index/(values.size-1),size.height*((hi-v)/(hi-lo)).toFloat()) }
            if(pts.isNotEmpty()) {
                val path=Path().apply {
                    moveTo(pts.first().x,pts.first().y)
                    pts.zipWithNext { a,b -> val x=(a.x+b.x)/2; cubicTo(x,a.y,x,b.y,b.x,b.y) }
                }
                drawPath(path,c,style=Stroke(3.dp.toPx()))
                path.lineTo(pts.last().x,size.height); path.lineTo(pts.first().x,size.height); path.close()
                drawPath(path,Brush.verticalGradient(listOf(c.copy(alpha=.16f),Color.Transparent)))
                pts.forEach { drawCircle(white,4.6.dp.toPx(),it); drawCircle(c,3.4.dp.toPx(),it) }
            }
        }
    }
}
