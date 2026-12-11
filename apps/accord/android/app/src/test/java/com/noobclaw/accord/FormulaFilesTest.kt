package com.noobclaw.accord

import org.junit.Assert.*
import org.junit.Test

class FormulaFilesTest {
    private val book = StarterBook.create()

    @Test fun backupRetainsSettingsAndHistoricalWeighingSheet() {
        val trial = book.copy(language="ja",drops=24.5,completed=3,batches=listOf(
            Batch("batch","Trial",13,2.3,mapOf(7 to "Citrus"),sheet=listOf(Weighed("Oil",2.3,1.0,"DPG")))
        ))
        val bytes = FormulaFiles.write(Format.JSON,trial)
        assertEquals(trial,FormulaFiles.read(Format.JSON,bytes,book))
    }

    @Test fun quotedCsvFieldsAndExternalMarkdownTablesImport() {
        val csv = "Formula,Material,Grams,Dilution,Solvent\r\nTrial,\"Wood, soft\",2,10%,DPG"
        val result = FormulaFiles.read(Format.CSV,csv.toByteArray(),book)
        val formula = result.formulas.last()
        assertEquals("Wood, soft",lineName(formula.lines.single(),result))
        assertEquals(0.2,FormulaEngine.mix(formula.lines,result).pure,1e-9)
        val md = "# Trial\n| Material | Grams |\n| --- | ---: |\n| Bergamot oil | 2.5 |"
        val imported = FormulaFiles.read(Format.Markdown,md.toByteArray(),book).formulas.last()
        assertEquals("Trial",imported.name)
        assertEquals(2.5,imported.lines.single().grams,0.0)
    }

    @Test fun markdownRetainsNestedBaseAndHonorsEditedTable() {
        val parent = Formula("parent","Accord blend",listOf(Line("001",5.0,base=true)))
        val nested = book.copy(formulas=book.formulas+parent,selected=parent.id)
        val copy = FormulaFiles.read(Format.Markdown,FormulaFiles.write(Format.Markdown,nested),book)
        val line = copy.formulas.first { it.id==copy.selected }.lines.single()
        assertTrue(line.base)
        assertNotEquals("001",line.ref)
        val edited = FormulaFiles.write(Format.Markdown,book).decodeToString().replace("| 3.0 |","| 4.0 |")
        val changed = FormulaFiles.read(Format.Markdown,edited.toByteArray(),book)
        assertEquals(4.0,changed.formulas.last().lines.first().grams,0.0)
    }
}
