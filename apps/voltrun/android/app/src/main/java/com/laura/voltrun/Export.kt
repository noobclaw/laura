package com.laura.voltrun

import android.content.Intent
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import androidx.core.content.FileProvider
import java.io.File
import java.util.UUID
import kotlin.math.ceil

private fun Store.lines(r:Run):List<String> = buildList {
    add(t("conduit")+"    "+r.conduit+"    ·    "+t(modes[r.mode]))
    add(t("height")+"    "+inches(r.height)+"    ·    "+t("angle")+"    "+when(r.mode) {
        2 -> "90°"
        1 -> "22.5° / 45° / 22.5°"
        else -> num(r.angle)+"°"
    })
    when(r.mode) {
        2 -> add(t("radius")+"    "+inches(r.radius)+"    ·    "+t("gain")+"    "+inches(r.gain))
        3 -> add(t("roll")+"    "+inches(r.roll)+"    ·    ↗ "+inches(r.rise))
        4 -> add(t("width")+"    "+inches(r.width))
    }
    add(t(when(r.mode){1->"spacing";2->"mark";else->"travel"})+"    "+inches(r.travel)+
        "    ·    "+t(if(r.mode==2)"deduct" else "shrink")+"    "+inches(r.shrink))
    if(r.mode==4) add(t("mark")+"    0″   /   "+inches(r.travel)+"   /   "+inches(r.travel+r.width)+"   /   "+inches(2*r.travel+r.width))
    add(r.conductor+"    ·    "+num(r.volts)+" V "+r.phase+"Φ    ·    "+num(r.load)+" A    ·    "+num(r.feet)+" ft")
    add(t("drop")+"    "+fmt(r.drop)+" V    ·    "+fmt(r.percent)+"%    /    NEC "+r.target+"%    "+t(if(r.percent<=r.target)"pass" else "high"))
    add(t("min_area")+"    "+fmt(ceil(r.minCM(r.target)),0)+" cmil")
    add(t("fill")+"    "+r.count+" × THHN    ·    "+fmt(r.fill)+"%    /    "+r.limit+"%    "+t(if(r.fits)"pass" else "high"))
    add("NEC 310.16    ·    "+temps[r.col]+"    ·    "+r.ambient+" °C    ·    "+t("ccc")+"   "+r.ccc)
    add(t("derate")+"    "+adjustment(r))
    add(t("power")+"    ·    "+t("estimate"))
    add(num(r.hp)+" hp    ·    PF "+num(r.pf)+"    ·    η "+num(r.eff)+"    ·    "+fmt(r.kw)+" kW    ·    FLA "+fmt(r.fla)+" A")
}

fun Store.export(name:String,r:Run) {
    if(!pro) return
    if(r.travel<0) { notifyUser("short_run"); return }
    try {
        val dir=File(host.cacheDir,"sheets").apply { mkdirs() }
        dir.listFiles()?.filter { it.lastModified()<System.currentTimeMillis()-86400000 }?.forEach { it.delete() }
        val file=File(dir,"VoltRun-${UUID.randomUUID()}.pdf")
        val doc=PdfDocument()
        try {
            val page=doc.startPage(PdfDocument.PageInfo.Builder(612,792,1).create())
            val c=page.canvas
            val p=Paint(Paint.ANTI_ALIAS_FLAG)
            fun text(s:String,y:Float,size:Float,bold:Boolean=false) {
                p.color=Color.rgb(13,20,28)
                p.typeface=if(bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                p.textSize=size
                if(p.measureText(s)>528) p.textSize *= 528 / p.measureText(s)
                c.drawText(s,42f,y,p)
            }
            text("VoltRun    /    "+t("job"),62f,23f,true)
            p.color=Color.rgb(245,158,11)
            c.drawRect(42f,76f,570f,81f,p)
            text(name,112f,18f,true)
            lines(r).forEachIndexed { i,line ->
                text(line,150f+i*36,13f)
                p.color=Color.LTGRAY
                c.drawLine(42f,162f+i*36,570f,162f+i*36,p)
            }
            var note=t("warning_note")
            var y=650f
            p.textSize=11f
            while(note.isNotEmpty()) {
                val n=p.breakText(note,true,520f,null).coerceAtLeast(1)
                text(note.take(n),y,11f)
                note=note.drop(n)
                y+=16
            }
            text("Made with VoltRun",747f,14f,true)
            doc.finishPage(page)
            file.outputStream().use { doc.writeTo(it) }
        } finally {
            doc.close()
        }
        val uri=FileProvider.getUriForFile(host,host.packageName+".files",file)
        val intent=Intent(Intent.ACTION_SEND).apply {
            type="application/pdf"
            putExtra(Intent.EXTRA_STREAM,uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        host.startActivity(Intent.createChooser(intent,t("share")))
    } catch (_:Exception) { notifyUser("fileerror") }
}
