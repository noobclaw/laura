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

import android.graphics.Bitmap
import android.graphics.Paint
import android.graphics.Typeface
import androidx.core.content.FileProvider
import java.io.File
import java.util.ArrayList

@Composable fun CutListScreen(m:Model) {
    Line(64) {Label(m.t(S.cuts),27);Label(m.cuts.size.toString()+if(m.store.pro)" / ∞" else " / 3",15,accent)}
    OutlinedTextField(m.project,{m.project=it.take(48)},label={Text(m.t(S.project))},singleLine=true,modifier=Modifier.fillMaxWidth())
    if(m.cuts.isEmpty()) Text(m.t(S.empty),Modifier.padding(vertical=24.dp),color=dim)
    else {
        Line(64) {
            for(ext in listOf("PNG","CSV")) TextButton({export(m,ext=="PNG")}) {Text(m.t(S.share)+" "+ext)}
        }
        m.cuts.forEachIndexed { i,item ->
            Rule()
            Line(84) {
                Column(Modifier.weight(1f)) {
                    Label(item.project+" · "+item.kind+" "+item.spec,13,dim)
                    Label(item.display+"   "+item.metric,16,accent,true)
                }
                TextButton({m.remove(i)}) {Text(m.t(S.remove))}
            }
        }
    }
}
fun shareText(m:Model,r:Reading) {
    val text="PipeRule · "+ImperialMathEngine.format(r.value,m.precision)+" · "+ImperialMathEngine.mm(r.value,m.precision).fixed()+" mm"
    m.app.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT,text),null))
}
private fun card(items:List<Cut>,page:Int,total:Int,file:File) {
    val bmp=Bitmap.createBitmap(1080,1350,Bitmap.Config.ARGB_8888)
    val c=android.graphics.Canvas(bmp)
    c.drawColor(steel.toArgb())
    val p=Paint(Paint.ANTI_ALIAS_FLAG).apply {typeface=Typeface.MONOSPACE}
    fun line(s:String,y:Int,size:Int,color:Color) {
        p.textSize=size.toFloat();p.color=color.toArgb()
        val count=p.breakText(s,true,932f,null)
        c.drawText(if(count<s.length)s.take(count)+"…" else s,60f,y.toFloat(),p)
    }
    line("PipeRule    /    "+(page+1)+" · "+total,100,50,orange)
    items.forEachIndexed { i,v ->
        line((page*8+i+1).toString()+"   "+v.kind+"   "+v.spec,190+i*143,32,cyan)
        line(v.display+"    "+v.metric,251+i*143,44,ink)
        c.drawRect(60f,279f+i*143,1020f,281f+i*143,p.apply {color=panel.toArgb()})
    }
    file.outputStream().use { check(bmp.compress(Bitmap.CompressFormat.PNG,100,it)) }
    bmp.recycle()
}
private fun export(m:Model,png:Boolean) {
    val cuts=m.cuts
    val title=m.t(S.share)
    Thread {
        runCatching {
            val dir=File(m.app.cacheDir,"exports").apply {mkdirs()}
            val files=if(png) {
                val pages=cuts.chunked(8)
                pages.mapIndexed { index,rows -> File(dir,"PipeRule-${index+1}.png").also { card(rows,index,pages.size,it) } }
            } else {
                val file=File(dir,"PipeRule.csv")
                fun escape(v:String):String {
                    val safe=if(v.trimStart().firstOrNull() in listOf('=','+','-','@')) "'"+v else v
                    return "\""+safe.replace("\"","\"\"")+"\""
                }
                file.bufferedWriter().use { writer ->
                    writer.write("project,mode,spec,in,mm\r\n")
                    cuts.forEach { v ->
                        writer.write(listOf(escape(v.project),escape(v.kind),escape(v.spec),v.length.toString(),v.metric.removeSuffix(" mm")).joinToString(",")+"\r\n")
                    }
                }
                listOf(file)
            }
            val urls=ArrayList(files.map {FileProvider.getUriForFile(m.app,"com.laura.piperule.share",it)})
            val intent=if(urls.size==1) Intent(Intent.ACTION_SEND).putExtra(Intent.EXTRA_STREAM,urls[0])
                else Intent(Intent.ACTION_SEND_MULTIPLE).putParcelableArrayListExtra(Intent.EXTRA_STREAM,urls)
            intent.type=if(png)"image/png" else "text/csv"
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            m.app.runOnUiThread {m.app.startActivity(Intent.createChooser(intent,title))}
        }.onFailure {m.app.runOnUiThread {m.dialog=S.failed}}
    }.start()
}
