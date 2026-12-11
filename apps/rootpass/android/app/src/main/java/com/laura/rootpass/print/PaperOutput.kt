package com.laura.rootpass.print

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.graphics.*
import android.graphics.pdf.PdfDocument
import android.os.Bundle
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.print.*
import androidx.core.content.FileProvider
import com.laura.rootpass.core.*
import java.io.File
import java.io.OutputStream
import kotlin.math.ceil
import java.util.concurrent.Executors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.isActive
import kotlinx.coroutines.withContext

data class Legend(val title: String, val end: String, val reference: String, val verify: String, val join: String)

object PaperOutput {
    private fun render(out: OutputStream, pages: Pages, legend: Legend, selected: (Int) -> Boolean,
                       cancelled: () -> Boolean = { false }) {
        val pdf = PdfDocument()
        try {
            for (index in 0 until pages.count) {
                if (cancelled()) throw InterruptedException()
                if (!selected(index)) continue
                val sheet = pages.sheet
                val page = pdf.startPage(PdfDocument.PageInfo.Builder(sheet.width, sheet.height, index + 1).create())
                try { draw(page.canvas, pages, index, legend) } finally { pdf.finishPage(page) }
            }
            pdf.writeTo(out)
        } finally {
            pdf.close()
        }
    }
    private fun draw(c: Canvas, p: Pages, index: Int, legend: Legend) {
        val s = p.sheet
        val col = index % p.columns
        val row = index / p.columns
        val dx = col * p.stepX
        val dy = row * p.stepY
        val ink = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.BLACK; strokeWidth = 1f; textSize = 9f }
        c.save()
        c.translate(s.left.toFloat(), s.top.toFloat())
        c.clipRect(0, 0, s.areaWidth, s.areaHeight)
        c.translate(-dx.toFloat(), -dy.toFloat())
        val line = Path()
        p.curve.points.forEachIndexed { i, pt ->
            val x = (pt.x * Pages.PPI).toFloat() + p.insetX
            val y = (pt.y * Pages.PPI).toFloat() + p.insetY
            if (i == 0) line.moveTo(x, y) else line.lineTo(x, y)
        }
        if (p.curve.hole) line.close()
        val waste = Path(line)
        if (!p.curve.hole) { waste.lineTo(p.width.toFloat(), 0f); waste.lineTo(0f, 0f); waste.close() }
        ink.color = Color.rgb(228, 232, 234)
        c.drawPath(waste, ink)
        ink.color = Color.DKGRAY
        ink.style = Paint.Style.STROKE
        ink.strokeWidth = 0.6f
        c.drawRect(0f, 0f, p.width.toFloat(), p.height.toFloat(), ink)
        ink.pathEffect = DashPathEffect(floatArrayOf(4f, 4f), 0f)
        val stations = if (p.curve.hole) listOf(2) else (0..4).toList()
        for (i in stations) {
            val x = (p.width * i / 4).toFloat()
            c.drawLine(x, 0f, x, p.height.toFloat(), ink)
        }
        if (p.curve.hole) c.drawLine(0f, (p.height / 2).toFloat(), p.width.toFloat(), (p.height / 2).toFloat(), ink)
        ink.pathEffect = null
        ink.color = Color.BLACK
        ink.strokeWidth = 1.2f
        c.drawPath(line, ink)
        ink.style = Paint.Style.FILL
        if (!p.curve.hole) {
            for (i in stations) c.drawText("${i * 90}°", (p.width * i / 4).toFloat() + 2, 10f, ink)
            c.drawText(legend.end, dx + 6f, 26f, ink)
            c.drawText(legend.reference, dx + 6f, p.height.toFloat() - 4, ink)
        } else {
            c.drawText(legend.end, dx + 6f, 16f, ink)
        }
        ink.color = Color.rgb(24, 93, 142)
        ink.strokeWidth = 0.7f
        ink.pathEffect = DashPathEffect(floatArrayOf(5f, 3f), 0f)
        for (k in listOf(col, col + 1).filter { it in 1 until p.columns }) {
            val x = k * p.stepX + Pages.OVERLAP / 2f
            c.drawLine(x, dy.toFloat(), x, (dy + s.areaHeight).toFloat(), ink)
            c.drawText("◆$k", x + 1, dy + s.areaHeight - 6f, ink)
        }
        for (k in listOf(row, row + 1).filter { it in 1 until p.rows }) {
            val y = k * p.stepY + Pages.OVERLAP / 2f
            c.drawLine(dx.toFloat(), y, (dx + s.areaWidth).toFloat(), y, ink)
            c.drawText("◆R$k", dx + 4f, y - 2, ink)
        }
        c.restore()
        ink.pathEffect = null
        ink.color = Color.BLACK
        val x = s.left.toFloat()
        val y = (s.top + s.areaHeight + 19).toFloat()
        c.drawLine(x, y, x + Pages.RULER, y, ink)
        for (i in 0..16) {
            val tick = x + Pages.RULER * i / 16f
            c.drawLine(tick, y, tick, y - if (i % 8 == 0) 12 else if (i % 4 == 0) 8 else 4, ink)
        }
        c.drawText("2″  /  50.8 mm", x + 6, y + 12, ink)
        c.drawText("${index + 1} / ${p.count}   ·   ${legend.title}", x + 157, y, ink)
        c.drawText(legend.verify, x, y + 28, ink)
        if (p.count > 1) c.drawText(legend.join, x, y + 41, ink)
    }
    suspend fun export(activity: Activity, pages: Pages, legend: Legend) {
        val file = withContext(Dispatchers.IO) {
            val context = currentCoroutineContext()
            exportFile(activity, "template", ".pdf").also { target ->
                try {
                    target.outputStream().use { render(it, pages, legend, { true }, { !context.isActive }) }
                } catch (failure: Exception) {
                    target.delete()
                    throw failure
                }
            }
        }
        share(activity, file, "application/pdf")
    }
    fun exportFile(activity: Activity, prefix: String, extension: String): File {
        val dir = File(activity.cacheDir, "exports").apply { mkdirs() }
        return File.createTempFile(prefix, extension, dir)
    }
    fun share(activity: Activity, file: File, mime: String) {
        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".files", file)
        activity.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).apply {
            type = mime
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri(file.name, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }, null))
    }

    fun print(activity: Activity, initial: Pages, legend: Legend) {
        val adapter = object : PrintDocumentAdapter() {
            private val writer = Executors.newSingleThreadExecutor()
            var pages = initial
            override fun onFinish() { writer.shutdown(); super.onFinish() }
            override fun onLayout(oldAttributes: PrintAttributes?, newAttributes: PrintAttributes,
                                  cancellationSignal: CancellationSignal, callback: LayoutResultCallback, extras: Bundle?) {
                if (cancellationSignal.isCanceled) { callback.onLayoutCancelled(); return }
                val media = newAttributes.mediaSize
                val m = newAttributes.minMargins ?: PrintAttributes.Margins.NO_MARGINS
                fun margin(mils: Int) = maxOf(24, ceil(mils * 0.072).toInt())
                val sheet = runCatching { Sheet(media?.let { (it.widthMils * 0.072).toInt() } ?: initial.sheet.width,
                    media?.let { (it.heightMils * 0.072).toInt() } ?: initial.sheet.height,
                    margin(m.leftMils), margin(m.topMils), margin(m.rightMils), margin(m.bottomMils)) }.getOrNull()
                if (sheet == null) { callback.onLayoutFailed(legend.verify); return }
                pages = Pages(initial.curve, sheet)
                callback.onLayoutFinished(PrintDocumentInfo.Builder("Rootpass.pdf")
                    .setContentType(PrintDocumentInfo.CONTENT_TYPE_DOCUMENT).setPageCount(pages.count).build(),
                    newAttributes != oldAttributes)
            }
            override fun onWrite(ranges: Array<out PageRange>, destination: ParcelFileDescriptor,
                                 cancellationSignal: CancellationSignal, callback: WriteResultCallback) {
                val layout = pages
                writer.execute {
                    try {
                        ParcelFileDescriptor.AutoCloseOutputStream(destination).use { stream ->
                            render(stream, layout, legend, { i -> ranges.any { i in it.start..it.end } }, { cancellationSignal.isCanceled })
                        }
                        if (cancellationSignal.isCanceled) callback.onWriteCancelled() else callback.onWriteFinished(ranges)
                    } catch (_: InterruptedException) { callback.onWriteCancelled() }
                    catch (e: Exception) { callback.onWriteFailed(e.localizedMessage) }
                }
            }
        }
        val media = if (initial.sheet == Sheet.Letter) PrintAttributes.MediaSize.NA_LETTER else PrintAttributes.MediaSize.ISO_A4
        requireNotNull(activity.getSystemService(PrintManager::class.java)).print("Rootpass · ${legend.title}", adapter,
            PrintAttributes.Builder().setMediaSize(media.asLandscape()).build())
    }
}
