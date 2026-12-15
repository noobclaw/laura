package com.laura.decktakeoff

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.*
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.*
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.*
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.*
import org.json.JSONObject

val paper=Color(0xFFF8F7F4)
val slate=Color(0xFF1C2420)
val cedar=Color(0xFFB45309)
val pine=Color(0xFF15803D)
val muted=Color(0xFF586961)
val edge=Color(0xFFE0E4DF)
val white=Color.White
val tabs=listOf("takeoff","bom","quotes","pro")
val icons=listOf(R.drawable.dt_plan,R.drawable.dt_layers,R.drawable.dt_quote,R.drawable.dt_crown)
val lumber=listOf(R.drawable.dt_wood0,R.drawable.dt_wood1,R.drawable.dt_wood2,R.drawable.dt_wood3,R.drawable.dt_wood4,R.drawable.dt_wood5)
val art=mapOf("boards" to 0,"joists" to 1,"beams" to 2,"rim" to 1,"posts" to 3,"footings" to 5,"rails" to 2,"hangers" to 4,"clips" to 5,"screws" to 5)
private val inter=FontFamily(Font(R.font.inter500,FontWeight.Medium),Font(R.font.inter700,FontWeight.Bold))

@Composable fun Label(value:String,size:Int=16,bold:Boolean=true,color:Color=slate,mod:Modifier=Modifier) {
    Text(value,mod,fontFamily=inter,fontSize=size.sp,color=color,letterSpacing=(-0.024*size).sp,
        lineHeight=(size*1.26).sp,fontWeight=if(bold) FontWeight.Bold else FontWeight.Medium)
}
@Composable fun Glyph(id:Int,tint:Color=cedar,size:Int=21,desc:String?=null) {
    Icon(painterResource(id),desc,Modifier.size(size.dp),tint)
}
@Composable fun Sample(key:String) {
    Image(painterResource(lumber[art.getValue(key)]),null,Modifier.size(38.dp))
}
@Composable fun Panel(bg:Color=white,border:Color=edge,content:@Composable ColumnScope.()->Unit) {
    val shape=RoundedCornerShape(17.dp)
    Column(Modifier.fillMaxWidth().clip(shape).background(bg).border(1.dp,border,shape).padding(horizontal=15.dp,vertical=5.dp),content=content)
}
@Composable fun PairRow(left:String,right:String,tint:Color=slate,action:(()->Unit)?=null) {
    Row(Modifier.fillMaxWidth().then(if(action==null) Modifier else Modifier.clickable(onClick=action))
        .heightIn(min=48.dp),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(8.dp)) {
        Label(left,15,false,if(tint==white) white else muted,Modifier.weight(1f))
        Label(right,16,true,tint,Modifier.weight(1.1f,fill=false))
    }
}
@Composable fun Action(title:String,id:Int,click:()->Unit) {
    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(15.dp)).background(cedar).clickable(onClick=click)
        .heightIn(min=56.dp).padding(10.dp),Arrangement.Center,Alignment.CenterVertically) {
        Glyph(id,white)
        Spacer(Modifier.width(9.dp))
        Label(title,17,true,white)
    }
}
@Composable fun Pill(value:String) {
    Label(value,14,true,cedar,Modifier.clip(RoundedCornerShape(9.dp)).background(Color(0xFFFAEADA)).padding(10.dp,6.dp))
}
class MainActivity:ComponentActivity() {
    private lateinit var store:Store
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(statusBarStyle=androidx.activity.SystemBarStyle.dark(android.graphics.Color.TRANSPARENT))
        store=Store(this)
        savedInstanceState?.let { state ->
            state.getString("draft")?.let { store.draft=decodeRevision(JSONObject(it)).deck }
            store.page=state.getInt("page")
            store.client=state.getString("client","")
            store.current=store.history.find { it.name==state.getString("job") && it.number==state.getInt("number") }
        }
        setContent {
            MaterialTheme(colorScheme=lightColorScheme(primary=cedar,background=paper,surface=white)) { Root(store) }
        }
    }
    override fun onSaveInstanceState(outState:Bundle) {
        super.onSaveInstanceState(outState)
        outState.putString("draft",encodeRevision(DeckRevision("draft",1,store.draft)).toString())
        outState.putString("client",store.client)
        outState.putString("job",store.current?.name)
        outState.putInt("number",store.current?.number ?: 0)
        outState.putInt("page",store.page)
    }
    override fun onResume() { super.onResume(); store.connect() }
    override fun onStop() { store.rememberWorkspace(); super.onStop() }
    override fun onDestroy() { store.close(); super.onDestroy() }
}

@Composable fun Root(s:Store) {
    var field by remember { mutableStateOf("") }
    val page=s.page
    BackHandler(page!=0) { s.page=0 }
    Column(Modifier.fillMaxSize().background(paper).navigationBarsPadding().imePadding()) {
        Row(Modifier.fillMaxWidth().background(slate).statusBarsPadding().padding(horizontal=20.dp,vertical=12.dp),
            verticalAlignment=Alignment.CenterVertically) {
            Label(if(page==3) "DeckTakeoff" else s.t(tabs[page]),29,true,white,Modifier.weight(1f))
            if(page==3) Pill("Pro")
            Spacer(Modifier.width(10.dp))
            val glyph=listOf(R.drawable.dt_settings,R.drawable.dt_edit,R.drawable.dt_plus,R.drawable.dt_close)[page]
            IconButton(onClick={
                when(page) {
                    0 -> field="length"
                    1 -> if(s.pro) field="supplier" else s.page=3
                    2 -> { s.client=""; s.editing=true }
                    else -> s.page=0
                }
            },modifier=Modifier.background(Color(0x22FFFFFF),CircleShape)) {
                Glyph(glyph,white,21,s.t(listOf("length","supplier","client","takeoff")[page]))
            }
        }
        key(page) {
            Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()),
                horizontalAlignment=Alignment.CenterHorizontally) {
                if(page==3) Image(painterResource(R.drawable.dt_hero),null,
                    Modifier.fillMaxWidth().background(slate).widthIn(max=550.dp).aspectRatio(400f/194))
                Column(Modifier.widthIn(max=640.dp).fillMaxWidth().padding(17.dp),Arrangement.spacedBy(15.dp)) {
                    when(page) {
                        0 -> Takeoff(s) { field=it }
                        1 -> Costs(s) { if(s.pro) field=it else s.page=3 }
                        2 -> Quotes(s)
                        else -> Pro(s)
                    }
                }
            }
        }
        HorizontalDivider(color=edge)
        Row(Modifier.fillMaxWidth().background(white)) {
            tabs.forEachIndexed { index,key ->
                val color=if(index==page) cedar else muted
                Column(Modifier.weight(1f).clickable { s.page=index }.padding(vertical=10.dp),
                    horizontalAlignment=Alignment.CenterHorizontally) {
                    Glyph(icons[index],color,23)
                    Label(s.t(key),11,index==page,color)
                }
            }
        }
    }
    if(field.isNotEmpty()) EditValue(s,field) { field="" }
}

val dimensions=setOf("length","width","height")
@Composable fun EditValue(s:Store,k:String,close:()->Unit) {
    val d=s.draft
    val supplier=k=="supplier"
    val split=k in dimensions && !d.metric
    val scale=when(k) {
        in dimensions -> if(split) FT else M
        "boardWidth","gap" -> if(d.metric) 1000 else INCH
        else -> 100
    }
    val unit=when(k) {
        in items -> "USD"
        in dimensions -> if(split) "ft" else "m"
        "boardWidth","gap" -> if(d.metric) "mm" else "in"
        else -> "%"
    }
    var a by remember(k) { mutableStateOf(if(supplier) d.supplier else if(split) (d[k]/FT).toString() else num(d[k],scale)) }
    var b by remember(k) { mutableStateOf(if(split) num(d[k]%FT,INCH) else "0") }
    val feet=parseNumber(a,1)
    val inches=parseNumber(b,INCH)
    val value=if(split) {
        if(a.all { it.isDigit() } && feet!=null && feet in 0..100 && inches!=null && inches in 0 until FT) feet*FT+inches else null
    } else parseNumber(a,scale)
    val next=when {
        supplier && a.isNotBlank() -> d.copy(supplier=a.trim())
        !supplier && value!=null && valid(k,value) -> d.set(k,value)
        else -> null
    }
    AlertDialog(onDismissRequest=close,title={ Label(s.t(k),21) },text={
        Column(verticalArrangement=Arrangement.spacedBy(10.dp)) {
            OutlinedTextField(a,{ if(it.length<=60 && it.none(Char::isISOControl)) a=it },singleLine=true,
                label={ Label(if(supplier) s.t(k) else unit,14) },
                keyboardOptions=KeyboardOptions(keyboardType=if(supplier) KeyboardType.Text else KeyboardType.Decimal))
            if(split) OutlinedTextField(b,{ b=it },singleLine=true,label={ Label("in",14) },
                keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Decimal))
            limits[k]?.let { range ->
                val low=if(split) d.dim(range.first) else num(range.first,scale)+unit
                val high=if(split) d.dim(range.last) else num(range.last,scale)+unit
                Label("$low – $high",13,false,muted)
            }
            if(next!=null) Label(s.t("total")+"  "+cash(DeckRevision("draft",1,next).total),16,true,pine)
            else Label(s.t("invalid"),14,true,cedar)
        }
    },confirmButton={ TextButton(enabled=next!=null,onClick={ next?.let { s.draft=it }; close() }) { Text(s.t("apply")) } },
        dismissButton={ TextButton(onClick=close) { Text(s.t("cancel")) } })
}

@Composable fun Choice(s:Store,k:String,values:List<Int>,names:List<String>,image:String?=null) {
    var expanded by remember { mutableStateOf(false) }
    Row(Modifier.fillMaxWidth().clickable { expanded=true }.heightIn(min=54.dp),
        horizontalArrangement=Arrangement.spacedBy(9.dp),verticalAlignment=Alignment.CenterVertically) {
        if(image!=null) Sample(image)
        Label(s.t(k),15,false,muted,Modifier.weight(1f))
        Label(names[values.indexOf(s.draft[k])],15,true,slate,Modifier.weight(1f,fill=false))
        DropdownMenu(expanded,{ expanded=false }) {
            values.forEachIndexed { index,n ->
                DropdownMenuItem(text={ Label(names[index]) },onClick={ s.draft=s.draft.set(k,n); expanded=false })
            }
        }
    }
}
@Composable fun Takeoff(s:Store,edit:(String)->Unit) {
    val d=s.draft
    Row(Modifier.clickable { edit("length") },verticalAlignment=Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Label(d.dimensions,26)
            Label(s.t(d.material),15,false,muted)
        }
        Pill(d.area)
    }
    Plan(s)
    Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(8.dp)) {
        Glyph(R.drawable.dt_lock,pine,18)
        Label(s.t("locked"),19)
    }
    Panel {
        Choice(s,"joist",listOf(0,1,2),sizes,"joists")
        Choice(s,"spacing",listOf(12,16,24),listOf("12″ OC","16″ OC","24″ OC"))
        HorizontalDivider(color=edge)
        Choice(s,"beam",listOf(0,1,2),sizes,"beams")
        Choice(s,"ply",(1..4).toList(),(1..4).map { "$it×" })
        HorizontalDivider(color=edge)
        Choice(s,"post",listOf(0,1),listOf("4×4","6×6"),"posts")
    }
    Panel {
        PairRow(s.t("units"),if(d.metric) "m ⇄ ft-in" else "ft-in ⇄ m",cedar) {
            s.draft=d.copy(metric=!d.metric); s.settings(metricUnits=!d.metric)
        }
        dimensions.forEach { PairRow(s.t(it),d.dim(d[it]),cedar) { edit(it) } }
    }
    Panel {
        Choice(s,"material",listOf(0,1,2),materials.map(s::t))
        Choice(s,"direction",listOf(0,1),listOf(s.t("length"),s.t("width")))
        listOf("boardWidth","gap").forEach { PairRow(s.t(it),if(d.metric) num(d[it],1000)+" mm" else num(d[it],INCH)+"″",cedar) { edit(it) } }
        Choice(s,"stock",listOf(12,16,20),listOf("12′","16′","20′"))
        Choice(s,"fastener",listOf(0,1),listOf(s.t("clips"),s.t("screws")))
        PairRow(s.t("waste"),num(d["waste"],100)+"%",cedar) { edit("waste") }
    }
    Label(s.t("rails"),19)
    Panel {
        listOf("left","right","front","back").forEach { k ->
            Row(verticalAlignment=Alignment.CenterVertically) {
                Label(s.t(k),15,false,muted,Modifier.weight(1f))
                Switch(d[k]==1,{ s.draft=d.set(k,if(it) 1 else 0) })
            }
        }
    }
    Label(s.t("basis"),13,false,muted)
    Label(s.t("scope"),13,false,muted)
    Action(s.t("bom"),R.drawable.dt_layers) { s.page=1 }
}
