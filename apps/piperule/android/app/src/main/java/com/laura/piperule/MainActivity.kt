package com.laura.piperule

import android.app.Activity
import android.content.*
import android.net.Uri
import androidx.compose.runtime.*
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.*
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.platform.LocalContext
import com.laura.piperule.R.string as S
import kotlin.math.*

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.*
import androidx.activity.enableEdgeToEdge
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*

val orange=Color(0xFFFF6B1A)
val cyan=Color(0xFF38BDF8)
val steel=Color(0xFF0E1115)
val panel=Color(0xFF1A1F26)
val muted=Color(0xFFA4AFBB)
val ink=Color(0xFFF4F6F8)
val accent @Composable get()=MaterialTheme.colorScheme.primary
val blue @Composable get()=MaterialTheme.colorScheme.secondary
val dim @Composable get()=MaterialTheme.colorScheme.onSurfaceVariant
val surface @Composable get()=MaterialTheme.colorScheme.surface
val fg @Composable get()=MaterialTheme.colorScheme.onSurface
val mono=FontFamily(Font(R.font.jetbrainsmono))
val displayFont=FontFamily(Font(R.font.spacegrotesk))

class MainActivity:ComponentActivity() {
    private lateinit var m:Model
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        m=Model(this)
        setContent { App(m) }
    }
    override fun onResume() {super.onResume();m.store.refresh()}
    override fun onDestroy() {m.store.close();super.onDestroy()}
}

@Composable fun App(m:Model) {
    val colors=if(m.day) lightColorScheme(primary=Color(0xffa13200),secondary=Color(0xff00527c),
        surface=Color(0xffe5ecf2),background=Color.White,onSurface=steel,onSurfaceVariant=Color(0xff344556))
    else darkColorScheme(primary=orange,secondary=cyan,background=steel,surface=panel,onSurface=ink,onSurfaceVariant=muted)
    MaterialTheme(colorScheme=colors) {
        val pro=m.store.pro
        LaunchedEffect(pro) {
            if(pro) m.paywall=false
            else {
                if(Access.locked(m.mode,m.trade)) m.choose(1)
                if(!Access.canUse(false,m.pipe.nps,m.schedule)) {m.pipe=m.pipes[9];m.schedule=40}
            }
        }
        BackHandler(m.paywall || m.tab!=0) { if(m.paywall) m.paywall=false else m.tab=0 }
        Column(Modifier.fillMaxSize().background(colors.background).windowInsetsPadding(WindowInsets.safeDrawing)) {
            Box(Modifier.weight(1f)) {
                key(m.tab,m.paywall) {
                    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal=if(m.tab==0)16.dp else 20.dp)) {
                        if(m.paywall) PaywallScreen(m)
                        else when(m.tab) { 0->CalcScreen(m);1->SpecsScreen(m);2->CutListScreen(m);3->SettingsScreen(m) }
                        Spacer(Modifier.height(12.dp))
                    }
                }
            }
            if(!m.paywall) {
                Rule()
                Row(Modifier.fillMaxWidth().background(if(m.day) surface else Color(0xff13171c))) {
                    tabs.forEachIndexed { i,id ->
                        val c=if(m.tab==i) accent else dim
                        Column(Modifier.weight(1f).clickable {m.tab=i}.padding(vertical=9.dp),horizontalAlignment=Alignment.CenterHorizontally) {
                            ToolIcon(i,c)
                            Label(m.t(id),11,c)
                        }
                    }
                }
            }
        }
        val message=m.dialog.takeIf {it!=0} ?: m.store.status
        if(message!=0) {
            fun close() { m.dialog=0;m.store.status=0 }
            AlertDialog(onDismissRequest={close()},text={Text(m.t(message))},confirmButton={
                TextButton(onClick={close();if(message==S.review)m.open("https://play.google.com/store/apps/details?id=com.laura.piperule")}) {
                    Text(m.t(if(message==S.review) S.rate else S.close))
                }
            },dismissButton={ if(message==S.review) TextButton(onClick={close()}) {Text(m.t(S.later))} })
        }
    }
}

@Composable fun ToolIcon(index:Int,color:Color) {
    if(index==3) {
        Icon(Icons.Default.Settings,null,Modifier.size(22.dp),tint=color)
        return
    }
    Canvas(Modifier.size(22.dp)) {
        val unit=size.width/22f
        val stroke=androidx.compose.ui.graphics.drawscope.Stroke(1.55f*unit)
        fun pos(x:Int,y:Int)=androidx.compose.ui.geometry.Offset(x*unit,y*unit)
        fun line(x:Int,y:Int,u:Int,v:Int)=drawLine(color,pos(x,y),pos(u,v),1.55f*unit)
        fun rect(x:Int,y:Int,w:Int,h:Int) {
            drawRoundRect(color,pos(x,y),androidx.compose.ui.geometry.Size(w*unit,h*unit),
                androidx.compose.ui.geometry.CornerRadius(1.8f*unit),style=stroke)
        }
        when(index) {
            0 -> {
                rect(4,1,14,20);line(7,6,15,6)
                for(x in listOf(7,11,15)) for(y in listOf(10,14,18)) drawCircle(color,unit,pos(x,y))
            }
            1 -> {
                for(x in listOf(1,11)) {
                    val p=Path().apply {
                        moveTo(x*unit,4*unit)
                        quadraticTo((x+5)*unit,unit,(x+10)*unit,4*unit)
                        lineTo((x+10)*unit,20*unit)
                        quadraticTo((x+5)*unit,17*unit,x*unit,20*unit)
                        close()
                    }
                    drawPath(p,color,style=stroke)
                }
            }
            2 -> {
                rect(4,4,14,17);rect(8,1,6,5)
                line(7,10,15,10);line(7,14,15,14);line(7,18,12,18)
            }
            4 -> {
                val p=Path().apply {moveTo(5*unit,2*unit);lineTo(17*unit,2*unit);lineTo(17*unit,20*unit)
                    lineTo(11*unit,16*unit);lineTo(5*unit,20*unit);close()}
                drawPath(p,color,style=stroke);line(8,9,14,9);line(11,6,11,12)
            }
            5 -> {
                drawArc(color,210f,290f,false,pos(2,2),androidx.compose.ui.geometry.Size(18*unit,18*unit),style=stroke)
                line(3,2,3,8);line(3,8,9,8);line(11,5,11,11);line(11,11,15,14)
            }
        }
    }
}

@Composable fun Label(s:String,size:Int=14,color:Color=fg,code:Boolean=false,modifier:Modifier=Modifier) {
    Text(s,modifier,color=color,fontSize=size.sp,fontFamily=if(code) mono else displayFont,
        fontWeight=if(size>15) FontWeight.Bold else FontWeight.Medium,maxLines=1,overflow=TextOverflow.Ellipsis,
        letterSpacing=if(size>20) (-1).sp else 0.sp)
}
@Composable fun Rule() = HorizontalDivider(color=dim.copy(alpha=.24f))
@Composable fun Line(height:Int=48,body:@Composable RowScope.()->Unit) {
    Row(Modifier.fillMaxWidth().heightIn(min=height.dp),verticalAlignment=Alignment.CenterVertically,
        horizontalArrangement=Arrangement.SpaceBetween,content=body)
}
@Composable fun Brand() {
    Row(verticalAlignment=Alignment.CenterVertically) {
        Canvas(Modifier.size(31.dp,28.dp)) {
            for(i in 0..1) {
                val y=size.height*(.65f+i*.23f)
                val x=size.width
                val p=Path().apply {moveTo(0f,y);lineTo(x*.25f,y);lineTo(x*.78f,y-x*.53f);lineTo(x,y-x*.53f)}
                drawPath(p,orange,style=androidx.compose.ui.graphics.drawscope.Stroke(4.dp.toPx()))
            }
        }
        Spacer(Modifier.width(8.dp));Label("PipeRule",25)
    }
}
@Composable fun Action(s:String,action:()->Unit) {
    Box(Modifier.fillMaxWidth().height(56.dp).clip(RoundedCornerShape(10.dp)).background(orange).clickable(onClick=action),
        contentAlignment=Alignment.Center) { Label(s,18,steel) }
}
@Composable fun Segments(labels:List<String>,index:Int,action:(Int)->Unit) {
    Row(Modifier.fillMaxWidth().height(44.dp).background(surface,RoundedCornerShape(9.dp)).padding(3.dp)) {
        labels.forEachIndexed { i,s ->
            Box(Modifier.weight(1f).fillMaxHeight().clip(RoundedCornerShape(6.dp))
                .background(if(i==index) orange else Color.Transparent).clickable { action(i) },contentAlignment=Alignment.Center) {
                Label(s,if(s.length>7) 11 else 13,if(i==index) steel else dim)
            }
        }
    }
}
@Composable fun Choice(title:String,options:List<String>,modifier:Modifier=Modifier,select:(Int)->Unit) {
    var expanded by remember {mutableStateOf(false)}
    Box(modifier.clip(RoundedCornerShape(10.dp)).background(surface).clickable {expanded=true}.padding(10.dp)) {
        Label("$title  ⌄",15)
        DropdownMenu(expanded,{expanded=false}) {
            options.forEachIndexed { i,s -> DropdownMenuItem(text={Text(s)},onClick={expanded=false;select(i)}) }
        }
    }
}
