package com.laura.quiltcut

import android.content.Intent
import android.graphics.Paint
import android.graphics.pdf.PdfDocument
import androidx.core.content.FileProvider
import java.io.File

fun Book.shareSheet() {
    val dir=File(activity.cacheDir,"sheets").apply { mkdirs() }
    val file=File(dir,"QuiltCut.pdf")
    val doc=PdfDocument()
    try {
        val ink=Paint(Paint.ANTI_ALIAS_FLAG)
        var page:PdfDocument.Page?=null
        var y=0f
        var number=0
        fun line(value:String,heading:Boolean=false) {
            ink.textSize=if(heading)16f else 11f
            ink.isFakeBoldText=heading
            ink.color=if(heading)0xff1e3a5f.toInt() else 0xff252c29.toInt()
            var rest=value
            while(rest.isNotEmpty()) {
                if(page==null || y>800) {
                    page?.let { doc.finishPage(it) }
                    number++
                    page=doc.startPage(PdfDocument.PageInfo.Builder(595,842,number).create())
                    page!!.canvas.drawText("QuiltCut     /     $number",38f,35f,ink)
                    y=68f
                }
                val n=ink.breakText(rest,true,516f,null).coerceAtLeast(1)
                page!!.canvas.drawText(rest.take(n),38f,y,ink)
                y+=if(heading)25f else 18f
                rest=rest.drop(n)
            }
        }
        line(title()+" · "+Size(p.w,p.h).label(m),true)
        line(t("wof")+" "+length(p.wof,m)+"    "+t("round")+" "+if(p.quarter)"¼ yd" else "⅛ yd")
        val plans=p.plan()
        for(plan in plans) line(fabric(plan.f)+"    "+if(plan.base.invalid)t("tooWide") else
            yards(plan.buy,m)+"    "+t("more")+" "+yards(plan.more,m))
        line(t("basics"),true)
        basicLines().forEach { line(it.first+"    "+it.second) }
        line(t("order"),true)
        for(plan in plans) {
            line(fabric(plan.f)+" · "+t("left"),true)
            if(plan.base.invalid) line(t("tooWide"))
            plan.stock.done.forEach {line(t("done")+" ${it.good} × "+it.size.label(m)+"    "+t("ruined")+" ${it.ruined}")}
            plan.left.rows.forEachIndexed { i,r->line("[  ]  ${i+1}    "+length(r.width,m)+" → "+rowLabel(r))}
        }
        page?.let { doc.finishPage(it) }
        file.outputStream().use { doc.writeTo(it) }
    } finally { doc.close() }
    val uri=FileProvider.getUriForFile(activity,activity.packageName+".sheets",file)
    val share=Intent(Intent.ACTION_SEND).setType("application/pdf").putExtra(Intent.EXTRA_STREAM,uri)
        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    activity.startActivity(Intent.createChooser(share,t("export")))
}
