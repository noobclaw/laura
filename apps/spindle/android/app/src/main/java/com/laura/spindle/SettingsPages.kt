package com.laura.spindle

import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.util.Locale
import kotlinx.coroutines.launch

@Composable
private fun SettingRow(title: String, detail: String = "", icon: ImageVector, click: ()->Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick=click).padding(vertical=12.dp),verticalAlignment=Alignment.CenterVertically) {
        Icon(icon,null,Modifier.size(22.dp),tint=MaterialTheme.colorScheme.primary)
        Column(Modifier.weight(1f).padding(horizontal=12.dp)) {
            Text(title,fontWeight=FontWeight.SemiBold)
            if(detail.isNotEmpty()) Caption(detail)
        }
        Icon(Icons.Outlined.ChevronRight,null,Modifier.size(18.dp))
    }
    Rule()
}

@Composable
fun SettingsPage(activity: MainActivity,screen: String,language: String,setLanguage: (String)->Unit,go: (String)->Unit) {
    val lib = activity.app.library
    val cache by lib.completed.collectAsState()
    val pending by lib.pending.collectAsState()
    val shelf by lib.shelf.collectAsState()
    val billing by activity.app.billing.state.collectAsState()
    var choose by remember { mutableStateOf(false) }
    var clear by remember { mutableStateOf(false) }
    LazyColumn(contentPadding=PaddingValues(16.dp)) {
        when(screen) {
            "privacy" -> item {
                Panel(Modifier.fillMaxWidth()) {
                    Heading(tr(R.string.privacy))
                    Spacer(Modifier.height(12.dp))
                    Text(tr(R.string.privacy_body),lineHeight=24.sp)
                    Spacer(Modifier.height(18.dp))
                    Caption("https://256btc.com/privacy/spindle/")
                }
            }
            "offline" -> {
                item {
                    Heading(byteText(cache.values.sum()))
                    Caption(tr(R.string.downloaded)+"  "+cache.size+"   ·   "+tr(R.string.queue)+"  "+pending.size)
                    TextButton(enabled=cache.isNotEmpty() || pending.isNotEmpty(),onClick={clear=true}) {Text(tr(R.string.clear_offline))}
                }
                items(shelf.songs.filter { it.id in cache || it.id in pending },key={it.id}) { song ->
                    SettingRow(song.title,cache[song.id]?.let(::byteText) ?: tr(R.string.queue),Icons.Outlined.RemoveCircleOutline) {
                        lib.removeDownloads(setOf(song.id))
                    }
                }
            }
            else -> item {
                SettingRow(tr(R.string.language),languages[language] ?: Locale.getDefault().displayName,Icons.Outlined.Language) { choose=true }
                SettingRow(tr(R.string.privacy),icon=Icons.Outlined.PrivacyTip) {go("privacy")}
                SettingRow(tr(R.string.offline),byteText(cache.values.sum()),Icons.Outlined.Download) {go("offline")}
                SettingRow("SPINDLE PRO",if(billing.pro) tr(R.string.unlocked) else tr(R.string.purchase_terms),Icons.Outlined.Album) {go("paywall")}
                SettingRow(tr(R.string.rate),icon=Icons.Outlined.StarOutline) {activity.review()}
            }
        }
    }
    if(choose) AlertDialog(onDismissRequest={choose=false},title={Text(tr(R.string.language))},text={
        Column(Modifier.verticalScroll(rememberScrollState())) {
            languages.forEach { (code,name) ->
                TextButton(onClick={setLanguage(code);choose=false}) {Text(name+(if(code==language) " ✓" else ""))}
            }
        }
    },confirmButton={TextButton(onClick={choose=false}) {Text(tr(R.string.done))}})
    if(clear) AlertDialog(onDismissRequest={clear=false},title={Text(tr(R.string.clear_offline))},text={Text(byteText(cache.values.sum()))},
        confirmButton={TextButton(onClick={lib.removeDownloads(cache.keys+pending);clear=false}) {Text(tr(R.string.delete_item))}},
        dismissButton={TextButton(onClick={clear=false}) {Text(tr(R.string.cancel))}})
}

@Composable
fun SourcesPage(app: SpindleApp,shelf: Shelf,go: (String)->Unit) {
    val library=app.library
    val scanning by library.scanning.collectAsState()
    val billing by app.billing.state.collectAsState()
    var form by rememberSaveable { mutableStateOf(false) }
    var remove by remember { mutableStateOf<Source?>(null) }
    var name by rememberSaveable { mutableStateOf("") }
    var address by rememberSaveable { mutableStateOf("") }
    var user by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocumentTree()) { uri ->
        if(uri!=null) try {
            val label=DocumentsContract.getTreeDocumentId(uri).substringAfterLast(':').substringAfterLast('/')
            if(!library.add(label,uri.toString(),true)) go("paywall")
        } catch (_: Exception) { library.notice.value="source_error" }
    }
    LazyColumn(contentPadding=PaddingValues(16.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
        item {
            Column {
                if(!billing.pro) Caption(tr(R.string.source_limit))
                SettingRow(tr(R.string.add_dav),icon=Icons.Outlined.Storage) {
                    if(Limits.source(billing.pro,shelf.sources)) form=true else go("paywall")
                }
                SettingRow(tr(R.string.choose_folder),"SAF / SMB",Icons.Outlined.FolderOpen) {
                    if(Limits.source(billing.pro,shelf.sources)) launcher.launch(null) else go("paywall")
                }
            }
        }
        items(shelf.sources,key={it.id}) { source ->
            Panel(Modifier.fillMaxWidth()) {
                Row(verticalAlignment=Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(sourceName(source),fontWeight=FontWeight.Bold)
                        Caption(shelf.songs.count { it.source==source.id }.toString()+" "+tr(R.string.songs))
                    }
                    if(source.id!=DEMO) {
                        if(source.id in scanning) CircularProgressIndicator(Modifier.size(22.dp),strokeWidth=2.dp)
                        else Action(Icons.Outlined.Refresh,tr(R.string.scan)) { library.scan(source) }
                        Action(Icons.Outlined.Delete,tr(R.string.remove_source)) { remove=source }
                    }
                }
            }
        }
    }
    if(form) {
        fun dismiss() { form=false; password=""; user="" }
        AlertDialog(onDismissRequest={dismiss()},title={Text(tr(R.string.add_dav))},text={
            Column(Modifier.verticalScroll(rememberScrollState()),verticalArrangement=Arrangement.spacedBy(6.dp)) {
                OutlinedTextField(address,{address=it},singleLine=true,label={Text(tr(R.string.address))},
                    placeholder={Text("https://nas.local/music/")},keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Uri))
                OutlinedTextField(name,{name=it},singleLine=true,label={Text(tr(R.string.name))})
                OutlinedTextField(user,{user=it},singleLine=true,label={Text(tr(R.string.user_name))})
                OutlinedTextField(password,{password=it},singleLine=true,label={Text(tr(R.string.password))},
                    visualTransformation=PasswordVisualTransformation(),keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Password))
            }
        },confirmButton={TextButton(enabled=address.isNotBlank(),onClick={
            try {
                val added=library.add(name,address,false,user,password)
                dismiss(); name=""; address=""
                if(!added) go("paywall")
            } catch (_: Exception) { library.notice.value="source_error" }
        }) {Text(tr(R.string.create))}},dismissButton={TextButton(onClick={dismiss()}) {Text(tr(R.string.cancel))}})
    }
    remove?.let { source ->
        AlertDialog(onDismissRequest={remove=null},title={Text(tr(R.string.remove_confirm))},
            text={Text(source.name+"\n\n"+tr(R.string.remove_hint))},
            confirmButton={TextButton(onClick={library.remove(source);remove=null}) {Text(tr(R.string.remove_source))}},
            dismissButton={TextButton(onClick={remove=null}) {Text(tr(R.string.cancel))}})
    }
}

@Composable
fun Paywall(activity: MainActivity,tourPrice: String?,go: (String)->Unit) {
    val app=activity.app
    val state by app.billing.state.collectAsState()
    val scope=rememberCoroutineScope()
    val busy=state.phase in setOf(BillingPhase.BUYING,BillingPhase.RESTORING,BillingPhase.LOADING)
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal=16.dp,vertical=14.dp)) {
        Turntable(Modifier.fillMaxWidth().aspectRatio(1.89f).clip(RoundedCornerShape(12.dp)))
        Spacer(Modifier.height(16.dp))
        Wordmark("SPINDLE PRO",MaterialTheme.colorScheme.onBackground,Modifier.size(220.dp,35.dp))
        Text(tr(R.string.purchase_terms),Modifier.padding(top=9.dp,bottom=15.dp),fontWeight=FontWeight.Bold,fontSize=16.sp)
        Panel(Modifier.fillMaxWidth()) {
            Caption(tr(R.string.local_price))
            Text(tourPrice ?: state.price ?: "—",fontSize=30.sp,lineHeight=38.sp,fontWeight=FontWeight.Black)
        }
        Spacer(Modifier.height(13.dp))
        Heading(tr(R.string.benefits))
        val benefits = listOf(Triple(Icons.Outlined.Storage,R.string.source_title,R.string.benefit_source_detail),
            Triple(Icons.Outlined.FileDownload,R.string.benefit_offline,R.string.offline_detail),
            Triple(Icons.Outlined.LibraryMusic,R.string.benefit_list,R.string.list_detail),
            Triple(Icons.Outlined.Timer,R.string.benefit_sleep,R.string.sleep_detail))
        benefits.forEachIndexed { i,(icon,title,detail) ->
            Row(Modifier.fillMaxWidth().heightIn(min=50.dp).padding(vertical=4.dp),verticalAlignment=Alignment.CenterVertically) {
                Box(Modifier.size(35.dp).background(MaterialTheme.colorScheme.surface,RoundedCornerShape(9.dp))
                    .border(1.dp,MaterialTheme.colorScheme.outlineVariant,RoundedCornerShape(9.dp)),contentAlignment=Alignment.Center) {
                    Icon(icon,null,Modifier.size(20.dp),tint=MaterialTheme.colorScheme.primary)
                }
                Column(Modifier.padding(start=10.dp)) {
                    Text(tr(title),fontWeight=FontWeight.Bold,fontSize=15.sp,lineHeight=20.sp)
                    Caption(tr(detail))
                }
            }
            if(i<benefits.lastIndex) Rule()
        }
        if(tourPrice==null && state.notice.isNotBlank()) Text(noticeText(state.notice),Modifier.padding(vertical=6.dp),fontSize=13.sp)
        Spacer(Modifier.height(10.dp))
        Button(
            onClick={
                if(tourPrice==null) scope.launch {
                    if(state.phase in setOf(BillingPhase.UNAVAILABLE,BillingPhase.IDLE)) app.billing.refresh()
                    else app.billing.buy { app.playStore.launch(activity) }
                }
            },enabled=tourPrice!=null || (!busy && !state.pro && state.phase!=BillingPhase.PENDING),
            shape=CircleShape,modifier=Modifier.fillMaxWidth().heightIn(min=54.dp)
        ) {
            if(busy && tourPrice==null) CircularProgressIndicator(Modifier.size(22.dp),strokeWidth=2.dp)
            else Box(Modifier.fillMaxWidth(),contentAlignment=Alignment.Center) {
                Text(tr(when {
                    state.pro -> R.string.unlocked
                    state.phase==BillingPhase.PENDING -> R.string.pending
                    tourPrice==null && state.phase==BillingPhase.UNAVAILABLE -> R.string.retry
                    else -> R.string.unlock
                }),fontWeight=FontWeight.Bold,fontSize=17.sp)
                if(!state.pro && state.phase!=BillingPhase.PENDING) Text("→",Modifier.align(Alignment.CenterEnd),fontSize=21.sp)
            }
        }
        TextButton(onClick={if(tourPrice==null) scope.launch { app.billing.refresh(restore=true) }},
            enabled=!busy,modifier=Modifier.align(Alignment.CenterHorizontally)) {Text(tr(R.string.restore),fontWeight=FontWeight.Bold)}
        Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.Center,verticalAlignment=Alignment.CenterVertically) {
            TextButton(onClick={go("privacy")}) {Caption(tr(R.string.privacy))}
            Caption("·")
            TextButton(onClick={
                runCatching { activity.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse("https://play.google.com/about/play-terms/"))) }
            }) {Caption(tr(R.string.terms))}
        }
    }
}
