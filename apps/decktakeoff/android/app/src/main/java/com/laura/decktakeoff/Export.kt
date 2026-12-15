package com.laura.decktakeoff

import android.content.ClipData
import android.content.Intent
import android.graphics.*
import android.graphics.pdf.PdfDocument
import androidx.core.content.FileProvider
import java.io.File

fun Store.export(rev:DeckRevision,old:DeckRevision?) {
    try {
        val lines=rev.lines.toList()
        rev.verify(lines)
        old?.verify(old.lines)
        require(old==null || (old.name==rev.name && old.number+1==rev.number))
        val d=rev.deck
        val dir=File(host.cacheDir,"sheets").apply { mkdirs() }
        dir.listFiles()?.filter { it.lastModified()<System.currentTimeMillis()-86400000L }?.forEach { it.delete() }
        val file=File.createTempFile("DeckTakeoff-Rev${rev.number}-",".pdf",dir)
        val doc=PdfDocument()
        try {
            val paint=Paint(Paint.ANTI_ALIAS_FLAG)
            val ink=Color.rgb(28,36,32)
            val accent=Color.rgb(180,83,9)
            val green=Color.rgb(21,128,61)
            fun page(no:Int,title:String,draw:Canvas.()->Unit) {
                val p=doc.startPage(PdfDocument.PageInfo.Builder(612,792,no).create())
                try {
                    with(p.canvas) {
                        paint.color=ink
                        drawRect(0f,0f,612f,83f,paint)
                        textAt(paint,32,35,270,"DeckTakeoff",22,Color.WHITE)
                        textAt(paint,32,62,270,title,15,Color.WHITE)
                        textAt(paint,312,40,267,rev.name,16,Color.WHITE)
                        textAt(paint,312,63,267,t("rev")+" "+rev.number+"    ·    $no / 2",12,Color.WHITE)
                        draw()
                        textAt(paint,32,747,548,t("basis"),10,ink)
                        textAt(paint,32,766,548,t("scope"),10,accent)
                    }
                } finally { doc.finishPage(p) }
            }
            page(1,t("quote")) {
                textAt(paint,32,112,540,d.dimensions+"  ·  "+t(d.material)+"  ·  "+d.supplier,16,ink)
                textAt(paint,32,139,540,t("locked")+"   ✓   "+t("verified"),13,green)
                lines.forEachIndexed { i,l ->
                    val y=174+i*35
                    textAt(paint,32,y,125,t(l.key),11,ink)
                    textAt(paint,162,y,173,l.spec,11,ink)
                    textAt(paint,342,y,124,"${l.qty} × ${cash(l.cents.toLong())}",11,ink)
                    textAt(paint,471,y,110,cash(l.amount),12,ink)
                }
                listOf("subtotal" to rev.subtotal,"markup" to rev.markup,"tax" to rev.tax,"total" to rev.total)
                    .forEachIndexed { i,(key,n) ->
                        val pct=if(key=="markup" || key=="tax") " "+num(d[key],100)+"%" else ""
                        val size=if(i==3) 18 else 12
                        textAt(paint,245,502+32*i,163,t(key)+pct,size,ink)
                        textAt(paint,414,502+32*i,165,cash(n),size,accent)
                    }
                if(old!=null) textAt(paint,32,672,545,t("diff")+"  ·  "+t("rev")+" ${old.number}   "+cash(rev.total-old.total,true),16,green)
            }
            page(2,t("cuts")) {
                textAt(paint,32,110,545,d.dimensions+"  ·  "+t(d.material)+"  ·  "+t("direction")+" "+t(if(d.rotated) "width" else "length"),14,ink)
                textAt(paint,32,137,545,t("boards")+"   "+d.cuts,14,accent)
                textAt(paint,32,160,545,t("gap")+" "+num(d["gap"],INCH)+"″    "+t("waste")+" "+num(d["waste"],100)+"%",11,ink)
                lines.forEachIndexed { i,l ->
                    val y=189+i*22
                    textAt(paint,32,y,166,t(l.key),12,ink)
                    textAt(paint,204,y,370,"${l.qty} × ${l.spec}",12,ink)
                }
                if(old!=null) {
                    textAt(paint,32,414,546,t("diff")+"  ·  "+t("rev")+" ${old.number}   "+cash(rev.total-old.total,true),16,green)
                    rev.changes(old).forEachIndexed { i,c ->
                        val y=437+i*26
                        val delta=if(c.quantity>0) "+${c.quantity}" else c.quantity.toString()
                        textAt(paint,32,y,177,t(c.key),12,ink)
                        textAt(paint,215,y,188,"${c.before} → ${c.after} ($delta)",12,ink)
                        textAt(paint,415,y,160,cash(c.dollars,true),11,green)
                        textAt(paint,32,y+11,545,rev.changeDetail(old,c.key,::t),9,ink)
                    }
                    textAt(paint,32,709,545,t("markup")+" "+cash(rev.markup-old.markup,true)+"    "+t("tax")+" "+cash(rev.tax-old.tax,true),12,ink)
                }
            }
            file.outputStream().use { doc.writeTo(it) }
        } finally { doc.close() }
        val uri=FileProvider.getUriForFile(host,host.packageName+".sheets",file)
        val share=Intent(Intent.ACTION_SEND).apply {
            type="application/pdf"
            putExtra(Intent.EXTRA_STREAM,uri)
            clipData=ClipData.newRawUri("DeckTakeoff",uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        host.startActivity(Intent.createChooser(share,t("export")))
    } catch(_:Exception) { notifyUser("fileerror") }
}

private fun Canvas.textAt(p:Paint,x:Int,y:Int,width:Int,str:String,size:Int,color:Int) {
    p.color=color
    p.typeface=if(size>=14) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
    p.textSize=size.toFloat()
    val length=p.measureText(str)
    if(length>width) p.textSize*=width/length
    drawText(str,x.toFloat(),y.toFloat(),p)
}
