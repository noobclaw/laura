package com.noobclaw.groovelens

import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import java.io.OutputStream
import kotlin.math.*

private val darkInk = 0xff211830.toInt()
private val paleInk = 0xffddd5ed.toInt()

/** Coordinates are shared with the score editor and print renderer. */
fun drawStaff(canvas: Canvas,width: Float,height: Float,firstBar: Int,bars: Int,notes: List<Hit>,cursor: Int?,paper: Boolean) {
    val ink = if (paper) darkInk else paleInk
    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = ink; strokeWidth = max(1f,height*.016f) }
    val gap = height*.116f
    val bottom = height*.77f
    val left = width*.095f
    val span = (width-left-width*.025f)/bars
    for (line in 0..4) canvas.drawLine(width*.02f,bottom-line*gap,width*.98f,bottom-line*gap,paint)
    paint.typeface = Typeface.DEFAULT_BOLD
    paint.textSize = gap*1.85f
    canvas.drawText("4",width*.042f,bottom-2*gap,paint)
    canvas.drawText("4",width*.042f,bottom,paint)
    for (bar in 0..bars) {
        val x = left+span*bar
        canvas.drawLine(x,bottom-4*gap,x,bottom,paint)
    }
    val groups = notes.filter { it.bar in firstBar until firstBar+bars }.groupBy { it.tick }.entries.sortedBy { it.key }
    var beamX: Float? = null
    var beamBeat = -1
    val beamY = gap*.65f
    for ((tick,hits) in groups) {
        val x = left+span*((tick-firstBar*48+.9f)/48)
        paint.color = if (!paper && cursor != null && abs(cursor-tick)<=1) 0xffff3dcf.toInt() else ink
        var lowest = 0f
        for (hit in hits) {
            val y = bottom-hit.piece.staff*gap/2
            lowest = max(lowest,y)
            val r = min(gap*.41f,span*.032f)
            if (hit.piece in listOf(Piece.Hat,Piece.Ride,Piece.Crash)) {
                canvas.drawLine(x-r,y-r,x+r,y+r,paint); canvas.drawLine(x-r,y+r,x+r,y-r,paint)
                if (hit.open) { paint.style = Paint.Style.STROKE; canvas.drawCircle(x,y,r*1.45f,paint); paint.style = Paint.Style.FILL }
            } else canvas.drawOval(x-r*1.4f,y-r,x+r*1.4f,y+r,paint)
            if (hit.ghost) {
                paint.textSize = gap*1.35f
                canvas.drawText("(",x-r*2.7f,y+r,paint); canvas.drawText(")",x+r*1.7f,y+r,paint)
            }
        }
        val stem = x+gap*.35f
        canvas.drawLine(stem,lowest,stem,beamY,paint)
        val last = beamX
        if (last != null && beamBeat == tick/12) {
            paint.strokeWidth = gap*.37f
            canvas.drawLine(last,beamY,stem,beamY,paint)
            paint.strokeWidth = max(1f,height*.016f)
        }
        beamX = stem; beamBeat = tick/12
    }
    if (cursor != null && cursor/48 in firstBar until firstBar+bars) {
        val x = left+span*(cursor-firstBar*48)/48
        paint.color = 0xffff3dcf.toInt(); paint.strokeWidth = gap*.38f
        canvas.drawLine(x,0f,x,height,paint)
    }
}
fun writePdf(output: OutputStream, song: Song, title: String) {
    val doc = PdfDocument()
    try {
        val bars = song.chart.hits.groupBy { it.bar }
        for (pageIndex in 0 until (song.chart.bars+31)/32) {
            val page = doc.startPage(PdfDocument.PageInfo.Builder(595,842,pageIndex+1).create())
            try {
                val c = page.canvas
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = darkInk; textSize = 20f; typeface = Typeface.DEFAULT_BOLD }
                c.drawText(title.take(42),32f,48f,paint)
                paint.textSize = 12f
                c.drawText("${song.chart.bpm.roundToInt()} BPM   ·   4/4",32f,72f,paint)
                for (row in 0 until 8) {
                    val bar = pageIndex*32+row*4
                    if (bar >= song.chart.bars) break
                    c.save(); c.translate(28f,108f+row*83f)
                    c.drawText("${bar+1}",3f,-6f,paint)
                    val count = min(4,song.chart.bars-bar)
                    drawStaff(c,539f,58f,bar,count,(bar until bar+count).flatMap { bars[it].orEmpty() },null,true)
                    c.restore()
                }
                c.drawText("Made with Groovelens",32f,810f,paint)
                c.drawText("${pageIndex+1}",540f,810f,paint)
            } finally {
                doc.finishPage(page)
            }
        }
        doc.writeTo(output)
    } finally {
        doc.close()
    }
}
