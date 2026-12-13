package com.laura.framecut

import android.content.Intent
import android.graphics.*
import android.graphics.pdf.PdfDocument
import android.os.*
import android.print.*
import androidx.core.content.FileProvider
import java.io.*

private fun pdf(s: Store,job: Job): ByteArray {
    val d=job.versions.first()
    val bytes=ByteArrayOutputStream()
    val doc=PdfDocument()
    try {
        val page=doc.startPage(PdfDocument.PageInfo.Builder(612,792,1).create())
        val c=page.canvas
        val p=Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface=Typeface.DEFAULT_BOLD }
        fun write(str: String,x: Int,y: Int,size: Int,width: Int=535) {
            p.textSize=size.toFloat()
            p.textScaleX=1f
            p.textScaleX=minOf(1f,width/maxOf(1f,p.measureText(str)))
            c.drawText(str,x.toFloat(),y-p.ascent(),p)
        }
        write("FrameCut   /   "+s.t("sheet")+"   /   "+s.t("rev")+" "+job.number,36,27,15)
        write(job.name,36,54,23)
        c.save()
        c.translate(124f,98f)
        c.clipRect(0,0,364,276)
        drawBlueprint(c,s,d)
        c.restore()
        val type=if(!d.stair) d.mode else if(d.n("flush")==1.0) "flush" else "standard"
        write(s.t(d.kind)+"   ·   "+s.t(type),36,391,16)
        val fields=d.fields.map { Cut("",s.t(it),d.display(it,s.metric)) }
        (fields+d.cuts(s.metric,true,s::t)).forEachIndexed { i,row ->
            val x=36+(i/9)*274
            val y=428+(i%9)*31
            write(row.label,x,y,11,118)
            write(row.value,x+121,y,12,136)
        }
        if(d.stair) write(s.t("limit"),36,714,11)
        write("Made with FrameCut",36,750,13)
        doc.finishPage(page)
        doc.writeTo(bytes)
    } finally {
        doc.close()
    }
    return bytes.toByteArray()
}

fun export(s: Store,job: Job,print: Boolean) {
    if(!s.pro) { s.pay=true; return }
    runCatching {
        val bytes=pdf(s,job)
        if(print) {
            val service=checkNotNull(s.host.getSystemService(PrintManager::class.java))
            service.print("FrameCut",SheetPrinter(bytes),PrintAttributes.Builder().setMediaSize(PrintAttributes.MediaSize.NA_LETTER).build())
        } else {
            val dir=File(s.host.cacheDir,"sheets").apply {mkdirs()}
            val file=File.createTempFile("FrameCut-",".pdf",dir)
            file.writeBytes(bytes)
            val uri=FileProvider.getUriForFile(s.host,s.host.packageName+".sheets",file)
            val send=Intent(Intent.ACTION_SEND).setType("application/pdf").putExtra(Intent.EXTRA_STREAM,uri)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            s.host.startActivity(Intent.createChooser(send,s.t("export")))
        }
    }.onFailure {s.notifyUser("fileerror")}
}

private class SheetPrinter(val bytes: ByteArray): PrintDocumentAdapter() {
    override fun onLayout(oldAttributes: PrintAttributes?,newAttributes: PrintAttributes,signal: CancellationSignal,
                          callback: LayoutResultCallback,extras: Bundle?) {
        if(signal.isCanceled) callback.onLayoutCancelled()
        else callback.onLayoutFinished(PrintDocumentInfo.Builder("FrameCut.pdf")
            .setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).setPageCount(1).build(),oldAttributes!=newAttributes)
    }
    override fun onWrite(pages: Array<out PageRange>,destination: ParcelFileDescriptor,signal: CancellationSignal,callback: WriteResultCallback) {
        if(signal.isCanceled) {callback.onWriteCancelled(); return}
        try {
            ParcelFileDescriptor.AutoCloseOutputStream(destination).use { it.write(bytes) }
            callback.onWriteFinished(arrayOf(PageRange(0,0)))
        } catch(_: IOException) {callback.onWriteFailed(null)}
    }
}
