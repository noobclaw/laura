package com.noobclaw.accord

import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import java.io.ByteArrayOutputStream
import java.util.Base64
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString

enum class Format(val suffix: String, val mime: String) {
    CSV("csv","text/csv"), Markdown("md","text/markdown"), PDF("pdf","application/pdf"), JSON("json","application/json")
}

@Serializable private data class FormulaFile(val version: Int = 1, val root: String,
    val formulas: List<Formula>, val materials: List<Material>)

object FormulaFiles {
    private const val marker = "ACCORD-FORMULA-1 "
    private fun payload(f: Formula, book: Book): String {
        val ids = linkedSetOf<String>()
        val materials = linkedSetOf<String>()
        fun collect(current: Formula) {
            if (!ids.add(current.id)) return
            current.lines.forEach { l ->
                if (l.base) collect(book.formulas.first { it.id == l.ref }) else materials.add(l.ref)
            }
        }
        collect(f)
        val file = FormulaFile(root=f.id,formulas=book.formulas.filter { it.id in ids },
            materials=book.materials.filter { it.id in materials })
        return Base64.getEncoder().encodeToString(json.encodeToString(file).toByteArray())
    }
    private fun restoreFormula(encoded: String, book: Book): Book {
        val file = json.decodeFromString<FormulaFile>(Base64.getDecoder().decode(encoded).decodeToString())
        require(file.version==1 && file.formulas.any {it.id==file.root})
        val mapping = file.formulas.associate {it.id to newId()}
        val materials = book.materials.toMutableList()
        val materialIds = file.materials.associate { m ->
            val existing = materials.firstOrNull { it.id==m.id }
            val id = when {
                existing == null -> m.id
                existing.name==m.name && existing.tier==m.tier -> existing.id
                else -> newId()
            }
            if(materials.none {it.id==id}) materials.add(m.copy(id=id))
            m.id to id
        }
        val formulas = file.formulas.map { f ->
            f.copy(id=mapping.getValue(f.id),parent=mapping[f.parent],lines=f.lines.map { line ->
                line.copy(ref=(if(line.base) mapping else materialIds).getValue(line.ref))
            })
        }
        return book.copy(materials=materials,formulas=book.formulas+formulas,selected=mapping.getValue(file.root))
    }

    private fun markdownTable(f: Formula, book: Book): String = buildString {
        appendLine("# " + f.name)
        appendLine()
        appendLine("| Material | Grams | Dilution | Solvent |")
        appendLine("| --- | ---: | ---: | --- |")
        f.lines.forEach { line ->
            val name = lineName(line,book).replace("\\","\\\\").replace("|","\\|").replace("\n"," ")
            appendLine("| $name | ${line.grams} | ${line.dilution*100}% | ${line.solvent} |")
        }
    }

    fun write(format: Format, book: Book): ByteArray {
        val f = book.formulas.first { it.id==book.selected }
        return when(format) {
            Format.JSON -> json.encodeToString(book).toByteArray()
            Format.CSV -> csv(f,book).toByteArray()
            Format.Markdown -> buildString {
                append(markdownTable(f,book))
                appendLine();appendLine("<!-- " + marker + payload(f,book) + " -->")
            }.toByteArray()
            Format.PDF -> pdf(f,book)
        }
    }

    fun read(format: Format, bytes: ByteArray, book: Book): Book {
        val result=when(format) {
            Format.JSON -> json.decodeFromString<Book>(bytes.decodeToString().removePrefix("\uFEFF"))
            Format.CSV -> readCsv(bytes.decodeToString().removePrefix("\uFEFF"),book)
            Format.Markdown -> readMarkdown(bytes.decodeToString(),book)
            Format.PDF -> {
                val text = bytes.toString(Charsets.ISO_8859_1)
                val encoded=Regex("(?m)^(?:<!-- |%)" + marker + "([A-Za-z0-9+/=]+)(?: -->)?\\r?$").find(text)
                restoreFormula(requireNotNull(encoded).groupValues[1],book)
            }
        }
        validateBook(result)
        return result
    }

    private fun readMarkdown(text: String, book: Book): Book {
        val normalized = text.replace("\r\n","\n").removePrefix("\uFEFF")
        val meta = "<!-- " + marker
        val visible = normalized.substringBefore(meta).trim()
        val title = visible.lineSequence().firstOrNull { it.startsWith("# ") }?.drop(2)?.trim()
        val encoded = normalized.substringAfter(meta,"").substringBefore(" -->").trim()
        if (encoded.isNotEmpty()) {
            val restored = restoreFormula(encoded,book)
            val f = restored.formulas.first { it.id == restored.selected }
            if (markdownTable(f,restored).trim() == visible) return restored
        }
        fun cells(line: String): List<String> {
            val fields = mutableListOf<String>()
            val field = StringBuilder()
            var escape = false
            for (ch in line.trim().removePrefix("|").removeSuffix("|")) {
                when {
                    escape -> { field.append(ch); escape = false }
                    ch == '\\' -> escape = true
                    ch == '|' -> { fields.add(field.toString().trim()); field.clear() }
                    else -> field.append(ch)
                }
            }
            fields.add(field.toString().trim())
            return fields
        }
        val table = visible.lineSequence().filter { it.contains('|') }.map(::cells).toList()
        require(table.size >= 3 && table[1].all { it.matches(Regex(":?-{3,}:?")) })
        val csv = buildString {
            appendLine((table.first()+"Formula").joinToString(",") { quote(it) })
            table.drop(2).forEach { row ->
                require(row.size == table.first().size)
                appendLine((row+(title ?: "Imported formula")).joinToString(",") { quote(it) })
            }
        }
        return readCsv(csv,book)
    }

    private fun quote(s: String) = "\"" + s.replace("\"","\"\"") + "\""
    private fun csv(f: Formula,book: Book): String = buildString {
        appendLine("Formula,Material,Grams,Dilution,Solvent,Tier,Family,Flag")
        fun emit(l: Line) {
            val m=book.materials.first { it.id==l.ref }
            appendLine(listOf(f.name,m.name,l.grams.toString(),l.dilution.toString(),l.solvent,
                m.tier.name,m.family,l.flag).joinToString(","){quote(it)})
        }
        fun expand(l: Line) {
            if(!l.base) {emit(l);return}
            val base=book.formulas.first {it.id==l.ref}
            val mass=base.lines.sumOf {it.grams}
            if(l.dilution<1) {
                // A carrier row preserves the extra solvent when a base itself was diluted.
                appendLine(listOf(f.name,l.solvent,(l.grams*(1-l.dilution)).toString(),"1.0",
                    l.solvent,Tier.CARRIER.name,"Other",l.flag).joinToString(","){quote(it)})
            }
            base.lines.forEach { expand(it.copy(grams=it.grams/mass*l.grams*l.dilution)) }
        }
        f.lines.forEach(::expand)
    }

    private fun records(text: String): List<List<String>> {
        val result=mutableListOf<List<String>>()
        val record=mutableListOf<String>()
        val field=StringBuilder()
        var i=0
        var quoted=false
        fun endField(){record.add(field.toString());field.clear()}
        fun endRow(){endField();if(record.any {it.isNotBlank()}) result.add(record.toList());record.clear()}
        while(i<text.length) {
            val ch=text[i++]
            when {
                ch=='"' && quoted && text.getOrNull(i)=='"' -> {field.append('"');i++}
                ch=='"' -> quoted=!quoted
                ch==',' && !quoted -> endField()
                ch=='\n' && !quoted -> endRow()
                ch=='\r' && !quoted -> if(text.getOrNull(i)!='\n') endRow()
                else -> field.append(ch)
            }
        }
        require(!quoted)
        endRow()
        return result
    }
    private fun readCsv(text: String, book: Book): Book {
        val rows=records(text)
        require(rows.size>=2)
        val header=rows.first().map {it.trim().lowercase()}
        val materials=book.materials.toMutableList()
        fun List<String>.cell(vararg names:String):String {
            val idx=header.indexOfFirst {it in names}
            return getOrNull(idx)?.trim().orEmpty()
        }
        val lines=rows.drop(1).map { row ->
            val name=row.cell("material","name")
            require(name.isNotBlank())
            val tier=row.cell("tier").takeIf {it.isNotBlank()}?.let(Tier::valueOf)
            val solvent=row.cell("solvent").ifBlank {"Ethanol"}
            val material=materials.firstOrNull { it.name==name && (tier==null || it.tier==tier) } ?: Material(newId(),name,
                tier ?: Tier.HEART,row.cell("family").ifBlank {"Floral"},solvent=solvent).also {materials.add(it)}
            val value=row.cell("dilution")
            val d=if(value=="") material.dilution else if(value.endsWith("%")) value.dropLast(1).toDouble()/100 else value.toDouble()
            Line(material.id,row.cell("grams","amount","weight","parts").toDouble(),d,solvent,
                flag=row.cell("flag").ifBlank {flags.first()})
        }
        val f=Formula(newId(),rows[1].cell("formula").ifBlank {"Imported formula"},lines)
        return book.copy(formulas=book.formulas+f,materials=materials,selected=f.id)
    }

    private fun pdf(f: Formula,book: Book): ByteArray {
        val raw=ByteArrayOutputStream()
        val doc = PdfDocument()
        try {
            val groups=f.lines.chunked(23).ifEmpty {listOf(emptyList())}
            groups.forEachIndexed { index,rows ->
                val page=doc.startPage(PdfDocument.PageInfo.Builder(595,842,index+1).create())
                try {
                    val canvas=page.canvas
                    val p=Paint(Paint.ANTI_ALIAS_FLAG)
                    canvas.drawColor(0xFFFCF9F2.toInt());p.color=0xFF2A2420.toInt()
                    p.typeface=Typeface.MONOSPACE;p.textSize=11f
                    canvas.drawText("A C C O R D     /     A T E L I E R",40f,47f,p)
                    p.typeface=Typeface.SERIF;p.textSize=25f;canvas.drawText(f.name.take(42),40f,91f,p)
                    p.textSize=12f;canvas.drawText("Weighing sheet    /    "+fixed(f.lines.sumOf {it.grams})+" g",40f,117f,p)
                    rows.forEachIndexed { i,line ->
                        val y=155f+i*27
                        p.typeface=Typeface.DEFAULT;p.textAlign=Paint.Align.LEFT
                        canvas.drawText(lineName(line,book).take(48),40f,y,p)
                        p.typeface=Typeface.MONOSPACE;p.textAlign=Paint.Align.RIGHT
                        canvas.drawText(fixed(line.grams)+" g",548f,y,p)
                        canvas.drawLine(40f,y+6f,548f,y+6f,p)
                    }
                    p.textAlign=Paint.Align.LEFT;canvas.drawText("${index+1} / ${groups.size}",40f,803f,p)
                } finally {
                    doc.finishPage(page)
                }
            }
            doc.writeTo(raw)
        } finally {
            doc.close()
        }
        val original=raw.toByteArray().toString(Charsets.ISO_8859_1)
        val offset=original.lastIndexOf("startxref")
        require(offset>=0)
        // An ordinary PDF comment before startxref leaves every object and xref offset intact.
        return (original.substring(0,offset)+"%"+marker+payload(f,book)+"\n"+original.substring(offset)).toByteArray(Charsets.ISO_8859_1)
    }
}
