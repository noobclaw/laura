package com.laura.bendsheet

import android.content.ClipData
import android.content.Intent
import android.graphics.*
import android.graphics.pdf.PdfDocument
import androidx.core.content.FileProvider
import java.io.File
import kotlin.math.min

fun Store.share(job:Job,index:Int,cad:Boolean) {
    if(!pro) return
    runCatching {
        val dir=File(host.cacheDir,"sheets").apply { mkdirs() }
        val stem=job.name.replace(Regex("[^\\p{L}\\p{N}_-]"),"_").take(48)
        val file=File(dir,"${stem}_R${index+1}_${units(metric)}."+if(cad) "dxf" else "pdf")
        if(cad) file.writeText(dxf(job.versions[index],metric),Charsets.US_ASCII)
        else pdf(job,index,file)
        val uri=FileProvider.getUriForFile(host,host.packageName+".sheets",file)
        val send=Intent(Intent.ACTION_SEND).apply {
            type=if(cad) "application/dxf" else "application/pdf"
            putExtra(Intent.EXTRA_STREAM,uri)
            clipData=ClipData.newRawUri(file.name,uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        host.startActivity(Intent.createChooser(send,file.name))
    }.onFailure { notifyUser("fileerror") }
}

private fun Store.pdf(job:Job,index:Int,file:File) {
    val part=job.versions[index]
    val g=checkNotNull(part.pattern())
    val doc=PdfDocument()
    try {
        val paint=Paint(Paint.ANTI_ALIAS_FLAG)
        val rows=24
        for(pageIndex in 0..part.legs.lastIndex/rows) {
            val page=doc.startPage(PdfDocument.PageInfo.Builder(612,792,pageIndex+1).create())
            val c=page.canvas
            fun text(s:String,x:Int,y:Int,size:Int=11,maxWidth:Int=540){
                paint.reset()
                paint.isAntiAlias=true
                paint.textSize=size.toFloat()
                paint.color=Color.rgb(18,39,53)
                paint.textScaleX=min(1f,maxWidth/paint.measureText(s).coerceAtLeast(1f))
                c.drawText(s,x.toFloat(),y.toFloat(),paint)
            }
            text("BendSheet   /   "+job.name+"   ·   Rev ${index+1}",36,43,19)
            text(stock(part.material,part.t)+"    T "+dim(part.t)+"    R "+dim(part.r)+"    K "+fmt(part.k,6)+
                "    "+units(metric)+"    "+part.press+if(part.die>0) " V"+fmt(part.die)+" mm" else "",36,65)
            text(t("flat")+"   "+dim(g.flat)+" × "+dim(part.width)+" "+units(metric)+"     ·    CUT / BEND",36,92,15)
            val z=min(514/g.flat,140/part.width)
            val w=(g.flat*z).toFloat()
            val h=(part.width*z).toFloat()
            val x=306-w/2
            val y=178-h/2
            paint.style=Paint.Style.STROKE
            paint.strokeWidth=1.5f
            paint.color=Color.rgb(0,128,155)
            c.drawRect(x,y,x+w,y+h,paint)
            paint.color=Color.rgb(219,96,15)
            paint.pathEffect=DashPathEffect(floatArrayOf(6f,3f),0f)
            for(v in g.lines){
                val at=x+(v*z).toFloat()
                c.drawLine(at,y,at,y+h,paint)
            }
            text(t("stops")+"     ·     "+units(metric),36,277,13)
            val cols=listOf(36,72,154,224,305,388,476,535)
            fun row(values:List<String>,y:Int){
                values.forEachIndexed { i,v -> text(v,cols[i],y,10,(cols.getOrNull(i+1) ?: 585)-cols[i]-4) }
            }
            row(listOf("#",t("flange"),"θ °","BA","OSSB","BD","X","Δ X"),298)
            val old=if(index>0) diff(job.versions[index-1],part) else null
            for(i in pageIndex*rows until min((pageIndex+1)*rows,part.legs.size)){
                val cells=mutableListOf((i+1).toString(),dim(part.legs[i]))
                g.bends.getOrNull(i)?.let { b ->
                    cells.addAll(listOf(fmt(part.angles[i]),dim(b.ba),dim(b.ossb),dim(b.bd),dim(g.lines[i]),
                        old?.lines?.getOrNull(i)?.let { dim(it) } ?: "—"))
                }
                row(cells,316+i%rows*16)
            }
            if(old!=null) text("Δ L "+dim(old.flat)+"   Δ K "+fmt(old.k,6),36,710)
            paint.strokeWidth=1f
            val end=36f+100f*72/25.4f
            c.drawLine(36f,737f,end,737f,paint)
            for(v in listOf(36f,end)) c.drawLine(v,733f,v,741f,paint)
            text("100 mm   ·   1:1",36,757)
            text("BendSheet     /     ${pageIndex+1}",470,757)
            doc.finishPage(page)
        }
        file.outputStream().use { doc.writeTo(it) }
    } finally { doc.close() }
}
