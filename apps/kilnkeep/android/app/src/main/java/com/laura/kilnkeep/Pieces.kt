package com.laura.kilnkeep

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.ImageDecoder
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts.PickVisualMedia
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.*
import androidx.compose.foundation.shape.*
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.*
import androidx.compose.ui.draw.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.core.content.FileProvider
import kotlinx.coroutines.*
import java.io.File

val artIDs = listOf(R.drawable.art_mug,R.drawable.art_bowl,R.drawable.art_vase,R.drawable.art_pot)
val swatches = listOf(Color(0xff79a69a),Color(0xff365f8a),Color(0xffc68446),Color(0xffede5d4))
private fun preview(file: File, width: Int): Bitmap? {
    if(Build.VERSION.SDK_INT>=28) {
        return ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder,info,_ ->
            decoder.allocator=ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.setTargetSampleSize((maxOf(info.size.width,info.size.height)/width).coerceAtLeast(1))
        }
    }
    val options = BitmapFactory.Options().apply { inJustDecodeBounds=true }
    BitmapFactory.decodeFile(file.path,options)
    options.inJustDecodeBounds=false
    options.inSampleSize=(maxOf(options.outWidth,options.outHeight)/width).coerceAtLeast(1)
    return BitmapFactory.decodeFile(file.path,options)
}
@Composable fun Store.Picture(row: Record, modifier: Modifier) {
    val hash = row.photos.lastOrNull()?.hash
    val bmp by produceState<Bitmap?>(null,hash) {
        value = hash?.let { withContext(Dispatchers.IO) { runCatching { preview(vault.photo(it),640) }.getOrNull() } }
    }
    val surface = modifier.background(Brush.verticalGradient(listOf(Color(0xfffaf4e8),Color(0xffe7dccc))))
    val image = bmp
    if(image==null) Image(painterResource(artIDs[shapes.indexOf(row.art)]),row.name,surface)
    else Image(image.asImageBitmap(),row.name,surface,contentScale=ContentScale.Crop)
}
@Composable fun Store.Gallery(modifier: Modifier) {
    var stage by remember { mutableStateOf("all") }
    val list = gallery
    val grid = rememberLazyGridState()
    LazyVerticalGrid(GridCells.Fixed(2),modifier,grid,contentPadding=PaddingValues(horizontal=20.dp,vertical=10.dp),
        horizontalArrangement=Arrangement.spacedBy(12.dp),verticalArrangement=Arrangement.spacedBy(14.dp)) {
        item(span={GridItemSpan(2)}) { Column {
            Header()
            Text(t("studio"),style=type(37,true))
            Row(Modifier.padding(top=6.dp),verticalAlignment=Alignment.CenterVertically) {
                Glyph(R.drawable.art_shield,Leaf,17)
                Text(t("local"),Modifier.padding(start=6.dp),style=type(13),color=Leaf)
            }
            Spacer(Modifier.height(12.dp))
            Chips(listOf("all","thrown","trimmed","bisque","glazed","fired","leather","bone","completed"),stage,::t) {stage=it}
        } }
        items(list.filter { stage=="all" || it.stage==stage },key={it.id}) { r ->
            val shape = RoundedCornerShape(17.dp)
            Column(Modifier.shadow(2.dp,shape).background(Milk).border(1.dp,Line,shape).clickable { edit(r) }) {
                Box {
                    Picture(r,Modifier.fillMaxWidth().aspectRatio(1.2f))
                    val dot = when(r.stage) {
                        "fired","completed" -> Leaf
                        "glazed" -> Color(0xff527b98)
                        "bisque" -> Color(0xffc7724e)
                        else -> Color(0xff9b8271)
                    }
                    Row(Modifier.padding(9.dp).background(Milk.copy(.94f),CircleShape).padding(horizontal=8.dp,vertical=3.dp),
                        verticalAlignment=Alignment.CenterVertically) {
                        Box(Modifier.size(7.dp).background(dot,CircleShape))
                        Text(t(r.stage),Modifier.padding(start=5.dp),style=type(11,bold=true))
                    }
                }
                Column(Modifier.padding(12.dp),verticalArrangement=Arrangement.spacedBy(4.dp)) {
                    Text(r.name,style=type(19,true),maxLines=2)
                    Row {
                        Text(r.clay,Modifier.weight(1f),style=type(13),color=Dust,maxLines=1)
                        Text(" Δ"+r.cone+" ",Modifier.background(Paper,RoundedCornerShape(6.dp)),color=Color(0xff785339),style=type(12,bold=true))
                    }
                    Row(verticalAlignment=Alignment.CenterVertically) {
                        Box(Modifier.size(11.dp).background(swatches[shapes.indexOf(r.art)],CircleShape))
                        Text(r.finish,Modifier.padding(start=5.dp),style=type(12),maxLines=1)
                    }
                }
            }
        }
        item(span={GridItemSpan(2)}) {
            Column {
                Action("＋  "+t("newpiece")) { edit(Record()) }
                Text(if(pieces.isEmpty()) t("examples") else if(!pro) "${pieces.size} / 12" else "",
                    Modifier.padding(top=6.dp),color=Dust,style=type(12))
            }
        }
    }
}
@Composable fun Field(title: String, value: String, modifier: Modifier=Modifier.fillMaxWidth(), numeric: Boolean=false, set: (String)->Unit) {
    OutlinedTextField(value,set,modifier,label={Text(title)},singleLine=numeric,
        shape=RoundedCornerShape(12.dp),textStyle=type(15),
        keyboardOptions=KeyboardOptions(keyboardType=if(numeric) KeyboardType.Decimal else KeyboardType.Text))
}
@Composable fun Store.Editor(initial: Record) {
    var r by remember(initial.id) { mutableStateOf(initial) }
    val scope = rememberCoroutineScope()
    val picker = rememberLauncherForActivityResult(PickVisualMedia()) { uri ->
        if(uri!=null) scope.launch {
            working=true
            try {
                val hash = withContext(Dispatchers.IO) {
                    requireNotNull(host.contentResolver.openInputStream(uri)).use { vault.attach(it) }
                }
                r=r.copy(photos=r.photos+Photo(r.stage,hash))
            } catch (_: Exception) { notifyUser("fileerror") } finally { working=false }
        }
    }
    Row(verticalAlignment=Alignment.CenterVertically) {
        Round(R.drawable.art_back,t("back")) { editing=null }
        Text(t(r.kind),Modifier.weight(1f),style=type(24,true))
    }
    Field(t("name"),r.name) { r=r.copy(name=it) }
    if(r.kind=="piece") {
        Chips(stages,r.stage,::t) { r=r.copy(stage=it) }
        Row {
            shapes.forEachIndexed { n,shape ->
                Image(painterResource(artIDs[n]),t(shape),Modifier.weight(1f).aspectRatio(1.2f)
                    .border(1.dp,if(shape==r.art) Clay else Line,Soft).clickable {r=r.copy(art=shape)})
            }
        }
        r.photos.forEachIndexed { index,photo ->
            Row(verticalAlignment=Alignment.CenterVertically) {
                Picture(r.copy(photos=listOf(photo)),Modifier.size(88.dp).clip(Soft))
                Text(t(photo.stage),Modifier.weight(1f).padding(start=12.dp))
                TextButton({ r=r.copy(photos=r.photos.filterIndexed { n,_ -> n!=index }) }) { Text(t("remove")) }
            }
        }
        Action(t("attach"),Leaf,icon=R.drawable.art_photo) { picker.launch(PickVisualMediaRequest(PickVisualMedia.ImageOnly)) }
        Field(t("clay"),r.clay) { r=r.copy(clay=it) }
        Field(t("wet")+" · "+t("dimensions"),r.wet) { r=r.copy(wet=it) }
        Field(t("fired")+" · "+t("dimensions"),r.fired) { r=r.copy(fired=it) }
        Field(t("base"),r.base) { r=r.copy(base=it) }
        Field(t("dip"),r.dip) { r=r.copy(dip=it) }
        Field(t("accent"),r.accent) { r=r.copy(accent=it) }
    }
    Text("Orton  "+Studio.heat(r.cone),color=Clay)
    Chips(Studio.cones.keys.toList(),r.cone,{"Δ$it"}) { r=r.copy(cone=it) }
    if(r.kind=="recipe") {
        Materials(r) { r=it }
    }
    Field(t("notes"),r.notes) { r=r.copy(notes=it) }
    if(r.kind=="recipe" && !pro) {
        Action(t("scaled"),Leaf) {
            if(r.valid) { draft=r; editing=null } else notifyUser("invalid")
        }
    }
    Action(t("save")) { save(r) }
    if(r.kind=="piece") Action(t("share"),Leaf) { premium { share(r) } }
    var confirm by remember { mutableStateOf(false) }
    if(rows.any { it.id==r.id }) TextButton({confirm=true}) { Text(t("remove")) }
    if(confirm) AlertDialog(onDismissRequest={confirm=false},title={Text(t("remove")+" · "+r.name+"?")},
        confirmButton={TextButton({ if(write(rows.filterNot { it.id==r.id })) editing=null }) { Text(t("remove")) }},
        dismissButton={TextButton({confirm=false}) { Text(t("cancel")) }})
}
private fun Store.share(r: Record) {
    runCatching {
        val image = r.photos.lastOrNull()?.let { preview(vault.photo(it.hash),1080) }
            ?: BitmapFactory.decodeResource(host.resources,artIDs[shapes.indexOf(r.art)])
        val card = Bitmap.createBitmap(1080,1350,Bitmap.Config.ARGB_8888)
        val c = android.graphics.Canvas(card)
        c.drawColor(Paper.toArgb())
        val scale = minOf(1000f/image.width,880f/image.height)
        val w = (image.width*scale/2).toInt()
        val h = (image.height*scale/2).toInt()
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        c.drawBitmap(image,null,Rect(540-w,470-h,540+w,470+h),paint)
        fun line(text: String,y: Float,size: Float,color: Color,font: Int) {
            paint.typeface=host.resources.getFont(font)
            paint.color=color.toArgb()
            paint.textAlign=Paint.Align.CENTER
            paint.textSize=size
            if(paint.measureText(text)>990) paint.textSize*=990/paint.measureText(text)
            c.drawText(text,540f,y,paint)
        }
        line(r.name,1020f,85f,Ink,R.font.fraunces)
        line(listOf(r.clay,r.finish,"Δ"+r.cone,t(r.stage)).filter { it.isNotBlank() }.joinToString(" · "),1120f,42f,Leaf,R.font.dmsans)
        line("Made with KilnKeep",1280f,43f,Clay,R.font.fraunces)
        val file = File(File(host.cacheDir,"cards").apply { mkdirs() },"KilnKeep.png")
        file.outputStream().use { check(card.compress(Bitmap.CompressFormat.PNG,100,it)) }
        val uri = FileProvider.getUriForFile(host,host.packageName+".cards",file)
        host.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).apply {
            type="image/png"
            putExtra(Intent.EXTRA_STREAM,uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        },t("share")))
    }.onFailure { notifyUser("fileerror") }
}
