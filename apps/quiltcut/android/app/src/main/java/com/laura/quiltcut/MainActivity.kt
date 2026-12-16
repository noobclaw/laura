package com.laura.quiltcut

import android.os.Bundle
import android.content.Intent
import android.net.Uri
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.*
import kotlinx.serialization.*
import kotlinx.serialization.json.Json
import java.util.Locale

val Linen=Color(0xfffaf7f2)
val Indigo=Color(0xff1e3a5f)
val Clay=Color(0xffc85a3a)
val Sage=Color(0xff4a7c6f)
val Ink=Color(0xff252c29)
val Edge=Color(0xffe9ddcf)
val palette=listOf(Indigo,Clay,Color(0xffeeddbd),Sage,Color(0xffdfa130))
val swatches=listOf(R.drawable.cloth0,R.drawable.cloth1,R.drawable.cloth2,R.drawable.cloth3,R.drawable.cloth4)
val languages=listOf("en","zh-Hans","es","de","fr","ja","ko","pt","it","zh-Hant")
val languageNames=listOf("English","简体中文","Español","Deutsch","Français","日本語","한국어","Português","Italiano","繁體中文")
val tabs=listOf("sampler","cuts","basics")
private val tabIcons=listOf(R.drawable.qc_grid,R.drawable.qc_cut,R.drawable.qc_calc)
private const val PRO_SHEET="pro"

class MainActivity:ComponentActivity() {
    private lateinit var store:Store
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        store=Store(this)
        val book=Book(this,store)
        setContent {
            MaterialTheme(colorScheme=lightColorScheme(primary=Indigo,secondary=Clay,
                background=Linen,surface=Color.White,onSurface=Ink,onBackground=Ink)) { book.App() }
        }
    }
    override fun onResume() { super.onResume(); store.connect() }
    override fun onDestroy() { store.close(); super.onDestroy() }
}

@Serializable data class Library(val projects:List<Project> = listOf(Project()),val index:Int=0,val metric:Boolean=false)
class Book(val activity:MainActivity,val store:Store) {
    private val prefs=activity.getSharedPreferences("library",0)
    private val json=Json { ignoreUnknownKeys=true; encodeDefaults=true }
    var library by mutableStateOf(json.decodeFromString<Library>(prefs.getString("data","{}")!!))
        private set
    val p get()=library.projects[library.index]
    val m get()=library.metric
    var tab by mutableIntStateOf(0)
    var modal by mutableStateOf("")
    var selected by mutableIntStateOf(-1)
    var confirm by mutableStateOf<(() -> Unit)?>(null)
    var error by mutableStateOf(false)
    private val device=Locale.getDefault()
    private val initial=if(device.language=="zh") {
        if(device.script=="Hant" || device.country in listOf("TW","HK","MO")) "zh-Hant" else "zh-Hans"
    } else device.language.takeIf { it in languages } ?: "en"
    var lang by mutableStateOf(prefs.getString("lang",initial)!!)
    private fun catalog(l:String)=activity.assets.open("$l.json").bufferedReader().use { Json.decodeFromString<Map<String,String>>(it.readText()) }
    var words by mutableStateOf(catalog(lang))
    fun t(key:String)=words[key] ?: key
    fun fabric(f:Int)=p.fabrics[f].let { if(it.custom) it.name else t(it.name) }
    fun title(q:Project=p)=q.name.ifBlank { t("sample") }
    fun locale(l:String) {
        lang=l; words=catalog(l); prefs.edit().putString("lang",l).apply()
    }
    fun save(next:Library) {
        library=next
        prefs.edit().putString("data",json.encodeToString(next)).apply()
    }
    fun update(q:Project) = save(library.copy(projects=library.projects.toMutableList().apply { set(library.index,q) }))
    fun change(q:Project) {
        val resets=p.blocks!=q.blocks || p.wof!=q.wof || p.rotate!=q.rotate || p.quarter!=q.quarter
        val action={ update(if(resets) q.copy(stocks=emptyList()) else q); modal="" }
        if(resets && p.stocks.isNotEmpty()) confirm=action else action()
    }
    fun pro(action:()->Unit) { if(store.pro) action() else open(PRO_SHEET) }
    fun open(key:String,i:Int = -1) { selected=i; modal=key }
    fun export()=pro { runCatching { shareSheet() }.onFailure { error=true } }
}
@Composable fun Panel(onTap:(()->Unit)?=null, content:@Composable ColumnScope.()->Unit) {
    val shape=RoundedCornerShape(20.dp)
    Column(Modifier.fillMaxWidth().clip(shape).background(Color.White).border(1.dp,Edge,shape)
        .then(if(onTap==null) Modifier else Modifier.clickable(onClick=onTap)).padding(16.dp),
        verticalArrangement=Arrangement.spacedBy(10.dp),content=content)
}
@Composable fun Line(label:String,value:String="",color:Color=Indigo,big:Boolean=false,symbol:Int?=null) {
    Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(8.dp)) {
        if(symbol!=null) Icon(painterResource(symbol),null,Modifier.background(color.copy(alpha=.12f),RoundedCornerShape(10.dp)).padding(8.dp).size(24.dp),tint=color)
        Text(label,Modifier.weight(1f),fontWeight=if(big) FontWeight.Bold else FontWeight.Normal,fontSize=if(big) 19.sp else 15.sp)
        if(value.isNotEmpty()) Text(value,color=color,fontWeight=FontWeight.Bold,fontSize=if(big) 18.sp else 15.sp)
    }
}
@Composable fun Action(text:String,color:Color=Indigo,enabled:Boolean=true,onClick:()->Unit) {
    Button(onClick,Modifier.fillMaxWidth().heightIn(min=52.dp),enabled=enabled,
        shape=RoundedCornerShape(14.dp),colors=ButtonDefaults.buttonColors(containerColor=color)) {
        Text(text,fontWeight=FontWeight.Bold,color=Color.White)
    }
}
@Composable fun Options(items:List<String>,active:Int,onPick:(Int)->Unit) {
    Row(Modifier.clip(RoundedCornerShape(12.dp)).background(Color(0xffefe9df)).padding(3.dp)) {
        items.forEachIndexed { i,s ->
            Text(s,Modifier.clip(RoundedCornerShape(9.dp)).background(if(i==active) Indigo else Color.Transparent)
                .clickable { onPick(i) }.padding(horizontal=10.dp,vertical=10.dp),fontSize=13.sp,
                color=if(i==active) Color.White else Ink,fontWeight=FontWeight.Bold)
        }
    }
}
@Composable fun Book.App() {
    Scaffold(bottomBar={
        NavigationBar(containerColor=Color.White) {
            tabs.forEachIndexed { i,key ->
                NavigationBarItem(selected=i==tab,onClick={tab=i},
                    icon={Icon(painterResource(tabIcons[i]),null,Modifier.size(24.dp))},
                    label={Text(t(key),fontWeight=FontWeight.Bold)},
                    colors=NavigationBarItemDefaults.colors(selectedIconColor=Clay,selectedTextColor=Clay,
                        indicatorColor=Linen,unselectedIconColor=Color(0xff656862),unselectedTextColor=Color(0xff656862)))
            }
        }
    }) { inset ->
        val states=tabs.map { rememberScrollState() }
        key(tab) {
            Column(Modifier.padding(inset).fillMaxSize().verticalScroll(states[tab])
                .padding(horizontal=18.dp,vertical=16.dp),verticalArrangement=Arrangement.spacedBy(14.dp)) {
                Row(verticalAlignment=Alignment.CenterVertically) {
                    Text(t(tabs[tab]),Modifier.weight(1f),fontSize=32.sp,lineHeight=36.sp,fontFamily=FontFamily.Serif,
                        fontWeight=FontWeight.Bold,color=Indigo)
                    if(tab==1) IconButton({export()}) { Icon(painterResource(R.drawable.qc_share),t("export"),Modifier.size(23.dp)) }
                    Button({open(PRO_SHEET)},contentPadding=PaddingValues(horizontal=16.dp,vertical=10.dp)) {
                        Icon(painterResource(R.drawable.qc_star),null,Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text(t("pro"),fontWeight=FontWeight.Bold)
                    }
                }
                if(tab!=1) Options(listOf("in / yd","cm / m"),if(m) 1 else 0) {save(library.copy(metric=it==1))}
                when(tab) {
                    0 -> Sampler()
                    1 -> Cuts()
                    2 -> BasicsPage()
                }
            }
        }
    }
    if(modal==PRO_SHEET) ProSheet()
    else if(modal.isNotEmpty()) key(modal,selected) { Editor() }
    confirm?.let { yes ->
        val project=modal=="projects"
        val sample=library.index==0
        AlertDialog(onDismissRequest={confirm=null},text={Text(t(if(!project) "confirm" else if(sample) "replaceTutorial" else "discard"))},
            confirmButton={ TextButton({yes();confirm=null}) {Text(t(if(!project) "reset" else if(sample) "restart" else "delete"))} },
            dismissButton={TextButton({confirm=null}) {Text(t("cancel"))}})
    }
    if(error) AlertDialog(onDismissRequest={error=false},text={Text(t("error"))},
        confirmButton={TextButton({error=false}){Text(t("close"))}})
}
@Composable fun Book.Sampler() {
    val tiles=remember(p.blocks,p.w,p.h){p.layout()}
    Panel({open("size")}) {
        Line(title(),Size(p.w,p.h).label(m),big=true)
        Text(if(p.blocks.any { it.type=="panel" }) t("panel") else t("size"),color=Color.Gray)
        Quilt(p,tiles)
        val hidden=p.blocks.sumOf { it.count }-tiles.size
        if(hidden>0) Line(t("overflow"),hidden.toString(),Clay)
    }
    Row(verticalAlignment=Alignment.CenterVertically) {
        Text(t("fabrics"),Modifier.weight(1f),fontSize=20.sp,fontWeight=FontWeight.Bold)
        TextButton({open("fabrics")}) {Text("+ "+t("add"),color=Clay)}
    }
    Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(10.dp)) {
        p.fabrics.forEachIndexed { i,f ->
            Column(Modifier.width(65.dp).clickable { open("fabrics",i) },horizontalAlignment=Alignment.CenterHorizontally) {
                Image(painterResource(swatches[f.color]),null,Modifier.size(59.dp).clip(RoundedCornerShape(10.dp)))
                Text(fabric(i),fontSize=12.sp,maxLines=2)
            }
        }
    }
    if(library.index==0) Panel {
        Line(t("tutorial"),"${p.step+1} / 3",Sage,true)
        Text(t("step${p.step+1}"))
        TextButton({if(p.step==2) {update(p.copy(step=0));tab=1} else update(p.copy(step=p.step+1))}) {
            Text(t(if(p.step==2)"cuts" else "next")+" →")
        }
    }
    Panel {
        Line(t("blocks"),p.blocks.sumOf { it.count }.toString(),big=true)
        p.blocks.forEachIndexed { i,b ->
            HorizontalDivider(color=Edge)
            Column(Modifier.fillMaxWidth().clickable {open("blocks",i)}.padding(vertical=5.dp)) {
                Line(t(b.type)+" × "+b.count,Size(b.w,b.h).label(m))
                Text(fabric(b.a)+(if(b.paired)" + "+fabric(b.b) else ""),color=Sage,fontSize=13.sp)
            }
        }
        Action("+ "+t("add"),Clay) {open("blocks")}
    }
    Action(t("projects")) {open("projects")}
}
@OptIn(ExperimentalMaterial3Api::class)
@Composable private fun Book.ProSheet() {
    ModalBottomSheet(onDismissRequest={modal=""},containerColor=Linen,
        sheetState=rememberModalBottomSheetState(skipPartiallyExpanded=true)) {
        TextButton({modal=""},Modifier.align(Alignment.End).padding(horizontal=12.dp)) {Text(t("close"))}
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal=18.dp).padding(bottom=18.dp),
            verticalArrangement=Arrangement.spacedBy(14.dp)) {
            ProPage()
        }
    }
}
@Composable fun Book.ProPage() {
    Image(painterResource(R.drawable.hero),null,Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(Indigo).aspectRatio(406f/224))
    Column(Modifier.fillMaxWidth(),horizontalAlignment=Alignment.CenterHorizontally) {
        Text("QuiltCut Pro",fontFamily=FontFamily.Serif,fontWeight=FontWeight.Bold,fontSize=32.sp,color=Indigo)
        Text(t("forever"),color=Clay,fontStyle=FontStyle.Italic,fontFamily=FontFamily.Serif,fontSize=18.sp)
    }
    Panel {
        listOf("features","basics","tutorial","unlimited","recut","export").forEachIndexed { i,k ->
            if(i>0) HorizontalDivider(color=Edge)
            Row(verticalAlignment=Alignment.CenterVertically) {
                Text(t(k),Modifier.weight(1f),fontSize=14.sp)
                Text(if(i==0) t("free") else if(i<=2) "✓" else "—",Modifier.widthIn(min=54.dp),color=Sage)
                Text(if(i==0) "Pro" else "✓",color=Sage,fontWeight=FontWeight.Bold)
            }
        }
    }
    if(!store.pro) Action(t("unlock")+" · "+store.price,Clay,!store.busy) { store.connect("unlock") }
    else Line("QuiltCut Pro","✓",Sage,true)
    Text(t("once"),fontSize=14.sp)
    TextButton({store.connect("restore")},enabled=!store.busy) {Text(t("restore"))}
    if(store.busy) LinearProgressIndicator()
    if(store.status!="") Text(t(store.status),color=Indigo)
    Panel {
        Choice(t("language"),languageNames,languages.indexOf(lang)) { locale(languages[it]) }
        TextButton({runCatching { activity.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse("https://256btc.com/privacy/quiltcut/?lang=$lang"))) }.onFailure { error=true }}) {Text(t("privacy")+" ↗")}
        Text("✓ "+t("offline"),color=Sage)
    }
}
