package com.laura.spindle

import android.animation.ValueAnimator
import android.graphics.BitmapFactory
import android.graphics.Canvas as Board
import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

val Paper = Color(0xFFF1EFE8)
val Ink = Color(0xFF1B1C1E)
val Signal = Color(0xFFC2502F)
val Brass = Color(0xFF665E18)
val Hairline = Color(0xFFD8D5CB)

private class Drawing(val c: Board) {
    val p = Paint(Paint.ANTI_ALIAS_FLAG)
    fun color(hex: String) { p.color = android.graphics.Color.parseColor(hex) }
    fun rect(l: Float, t: Float, r: Float, b: Float, hex: String) { color(hex); c.drawRect(l, t, r, b, p) }
    fun oval(x: Float, y: Float, rx: Float, ry: Float, hex: String, stroke: Float = 0f) {
        color(hex)
        p.style = if (stroke > 0) Paint.Style.STROKE else Paint.Style.FILL
        p.strokeWidth = stroke
        c.drawOval(x-rx, y-ry, x+rx, y+ry, p)
        p.style = Paint.Style.FILL
    }
    fun line(x: Float, y: Float, tx: Float, ty: Float, hex: String, w: Float) {
        color(hex); p.strokeWidth = w; c.drawLine(x,y,tx,ty,p)
    }
    fun label(s: String, x: Float, y: Float, size: Float, hex: String, bold: Boolean = false) {
        color(hex)
        p.typeface = if (bold) Typeface.create("sans-serif-condensed", Typeface.BOLD) else Typeface.MONOSPACE
        p.isFakeBoldText = bold
        p.textSize = size
        c.drawText(s,x,y,p)
        p.isFakeBoldText = false
    }
    fun disc(x: Float, y: Float, r: Float, angle: Float) {
        oval(x+1,y+2,r,r,"#111213")
        oval(x,y,r,r,"#A6A394")
        oval(x,y,r*.979f,r*.979f,"#111112")
        c.save()
        c.rotate(angle,x,y)
        color("#31312C")
        for (a in listOf(-143f,37f)) c.drawArc(x-r*.96f,y-r*.96f,x+r*.96f,y+r*.96f,a,31f,true,p)
        for (i in 1..26) {
            val ring = r * (.32f + i*.0245f)
            oval(x,y,ring,ring,if (i%4==0) "#525048" else "#353533",.55f)
        }
        oval(x,y,r*.317f,r*.317f,"#C2502F")
        oval(x,y,r*.27f,r*.27f,"#E7C6A1",.65f)
        label("S / P",x-r*.105f,y-r*.05f,r*.076f,"#FFF1D5",true)
        oval(x,y,r*.026f,r*.026f,"#EEE8D4")
        c.restore()
    }
}

@Composable
fun StackDrawing(counts: List<Pair<String, Int>>, active: String, modifier: Modifier) {
    Canvas(modifier) {
        val c = drawContext.canvas.nativeCanvas
        c.save()
        c.translate(size.width/2,size.height/2)
        val k = minOf(size.width/166f, size.height/118f)
        c.scale(k,k)
        with(Drawing(c)) {
            val n = counts.size.coerceAtLeast(1)
            val gap = minOf(30f, 73f / (n-1).coerceAtLeast(1))
            val top = -(n-1)*gap/2-4
            val maximum = counts.maxOfOrNull { it.second }?.coerceAtLeast(1) ?: 1
            oval(0f,top+(n-1)*gap+16,73f,9f,"#D9D5C9")
            for (i in counts.indices.reversed()) {
                val (id,count) = counts[i]
                val hot = id == active
                val y = top+i*gap
                val depth = (4+16f*count/maximum).coerceAtMost(if(n>1) gap*.76f else 20f)
                val side = if(hot) "#943E28" else "#191919"
                oval(0f,y+depth,74f,13f,side)
                rect(-74f,y,74f,y+depth,side)
                for (j in 1..4) oval(0f,y+depth*j/4,74f,13f,if(hot) "#D77C58" else "#484843",.6f)
                oval(0f,y,74f,14f,if(hot) "#C2502F" else "#242422")
                for (j in 1..6) oval(0f,y,73f-j*6,13f-j*.99f,if(hot) "#E89972" else "#656159",.6f)
                oval(0f,y,19f,3.5f,"#B8A55B")
                rect(-2.6f,y-18,2.6f,y,"#AA9750")
            }
            rect(-2.7f,top-25,2.7f,top,"#B6A45A")
            oval(0f,top-25,2.7f,1.8f,"#D8C676")
        }
        c.restore()
    }
}

@Composable
fun Turntable(modifier: Modifier, progress: Float = 0f, position: Int = 0) {
    val angle = if (ValueAnimator.areAnimatorsEnabled()) position * .000198f * 1000 else 0f
    Canvas(modifier) {
        val c = drawContext.canvas.nativeCanvas
        c.save(); c.scale(size.width/380f,size.height/200f)
        with(Drawing(c)) {
            rect(0f,0f,380f,200f,"#292A28")
            for(i in 0..65) line(3f,i*3f,377f,i*3f,"#2F302D",.55f)
            for (x in listOf(12f,368f)) for(y in listOf(12f,188f)) {
                oval(x,y,2.4f,2.4f,"#767667"); line(x-1,y+1,x+1,y-1,"#373831",.7f)
            }
            for(i in 0..36) line(35+i*8.6f,13f,35+i*8.6f,if(i%5==0) 21f else 17f,"#B6B1A0",.6f)
            disc(145f,102f,81f,angle)
            oval(302f,50f,25f,25f,"#171816"); oval(302f,50f,21f,21f,"#47473D")
            c.save(); c.rotate(progress.coerceIn(0f,1f)*16,302f,50f)
            line(317f,26f,271f,119f,"#121312",11f); line(271f,119f,215f,155f,"#121312",9f)
            line(316f,25f,270f,116f,"#AD9955",6.5f); line(270f,116f,216f,151f,"#AD9955",5.5f)
            line(315f,24f,270f,114f,"#D8C98B",1.5f)
            oval(302f,50f,9f,9f,"#D2C692"); oval(302f,50f,6f,6f,"#9F905B")
            c.rotate(-32f,220f,148f)
            rect(204f,141f,231f,154f,"#CFCCB8"); rect(201f,141f,205f,154f,"#C2502F")
            for(i in 0..3) line(213f+i*3,142f,213f+i*3,149f,"#76766B",.7f)
            c.restore()
            oval(27f,146f,3.4f,3.4f,"#E7774A")
            label("33",20f,165f,10f,"#F5E9C9",true); label("RPM",20f,182f,7f,"#F5E9C9")
            label("SPINDLE",309f,172f,15f,"#F2EFE6",true); label("DIRECT DRIVE",302f,185f,7f,"#F2EFE6")
        }
        c.restore()
    }
}

@Composable
fun MiniDisc(position: Int, modifier: Modifier) {
    val angle = if (ValueAnimator.areAnimatorsEnabled()) position*.198f else 0f
    Canvas(modifier) {
        val c = drawContext.canvas.nativeCanvas
        c.save(); c.scale(size.width/100f,size.height/100f)
        Drawing(c).disc(50f,50f,49f,angle); c.restore()
    }
}

@Composable
fun PlayerPlatter(modifier: Modifier, position: Int, progress: Float) {
    val angle = if (ValueAnimator.areAnimatorsEnabled()) position * .198f else 0f
    Canvas(modifier) {
        val c = drawContext.canvas.nativeCanvas
        c.save()
        c.scale(size.width / 340f, size.height / 304f)
        with(Drawing(c)) {
            disc(151f, 152f, 145f, angle)
            oval(307f, 39f, 21f, 21f, "#676352")
            oval(307f, 39f, 17f, 17f, "#363734")
            c.save()
            c.rotate(progress.coerceIn(0f, 1f) * 21, 307f, 39f)
            line(317f, 22f, 287f, 168f, "#484536", 8f)
            line(287f, 168f, 251f, 201f, "#484536", 7f)
            line(316f, 21f, 285f, 166f, "#BAA360", 5f)
            line(285f, 166f, 248f, 198f, "#BAA360", 5f)
            oval(307f, 39f, 8f, 8f, "#D8C783")
            c.rotate(-39f, 249f, 198f)
            rect(237f, 192f, 258f, 204f, "#B3AA93")
            rect(234f, 192f, 238f, 204f, "#C2502F")
            c.restore()
        }
        c.restore()
    }
}

private fun Drawing.jacket(song: Song) {
    val palettes = listOf(listOf("#C86644","#F1DBA6","#252320"),listOf("#AFC0C3","#263D42","#DCE2D2"),
        listOf("#D4AF5C","#514739","#E9DCB7"),listOf("#405D53","#BDCAA5","#22342D"))
    val style = when(song.album) { "Tidal Forms" -> 0; "Blue Hour" -> 1; else -> Math.floorMod(song.album.hashCode(),4) }
    val (bg,fg,accent) = palettes[style]
    rect(0f,0f,200f,200f,bg)
    when(style) {
        0 -> for(i in 0..9) oval(36f+i*8,218f+i*5,124f-i*3,126f-i*3,fg,3f)
        1 -> for(i in 0..9) {
            oval(67f+i*9,132f-i*4,54f,64f,fg)
            oval(67f+i*9,132f-i*4,54f,64f,accent,1.4f)
        }
        2 -> for(i in 0..9) line(-20f,190f-i*6,210f,-10f-i*3,fg,3f)
        else -> for(i in 0..10) oval(99f,114f,80f-i*6,80f-i*6,fg,3f)
    }
    val words = song.album.uppercase().split(' ')
    if(style == 0 && words.size > 1) {
        label(words.first().take(10),10f,39f,34f,accent,true)
        label(words.drop(1).joinToString(" ").take(10),10f,73f,34f,accent,true)
    } else label(song.album.uppercase().take(15),10f,34f,23f,if(style==1) fg else accent,true)
    rect(10f,175f,77f,188f,if(style==1) bg else fg)
    label(song.albumArtist.uppercase().take(15),13f,184f,6.8f,if(style==1) fg else accent)
}

@Composable
fun Cover(song: Song, artDir: File, modifier: Modifier, peek: Boolean = false) {
    var bitmap by remember(artDir, song.art) { mutableStateOf<ImageBitmap?>(null) }
    LaunchedEffect(artDir, song.art) {
        bitmap = if (song.art.isBlank()) null else withContext(Dispatchers.IO) {
            val path = File(artDir,song.art).path
            val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path,options)
            options.inSampleSize = Integer.highestOneBit((maxOf(options.outWidth,options.outHeight)/420).coerceAtLeast(1))
            options.inJustDecodeBounds = false
            BitmapFactory.decodeFile(path,options)?.asImageBitmap()
        }
    }
    Box(modifier.semantics { contentDescription = song.album }) {
        Canvas(Modifier.fillMaxSize()) {
            val c = drawContext.canvas.nativeCanvas
            c.save(); c.scale(size.width/200f,size.height/200f)
            val d = Drawing(c)
            if(peek) { d.disc(114f,100f,85f,0f); c.scale(.94f,1f) }
            c.clipRect(0f,0f,200f,200f)
            d.jacket(song); c.restore()
        }
        bitmap?.let { Image(it,null,Modifier.fillMaxWidth(if(peek) .94f else 1f).fillMaxHeight(),contentScale=ContentScale.Crop) }
    }
}

@Composable
fun Wordmark(label: String, color: Color, modifier: Modifier) {
    Canvas(modifier.semantics { contentDescription = label }) {
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color.toArgb()
            typeface = Typeface.create("sans-serif-condensed",Typeface.BOLD)
            isFakeBoldText = true
            textSize = 100f
        }
        val bounds = android.graphics.Rect()
        p.getTextBounds(label,0,label.length,bounds)
        val c = drawContext.canvas.nativeCanvas
        c.save(); c.scale(size.width/bounds.width(),size.height/bounds.height())
        c.drawText(label,-bounds.left.toFloat(),-bounds.top.toFloat(),p); c.restore()
    }
}
