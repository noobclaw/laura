package com.noobclaw.accord

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

val json = Json { ignoreUnknownKeys = true; encodeDefaults = true }

class Notebook(context: Context) {
    private val prefs = context.getSharedPreferences("atelier", Context.MODE_PRIVATE)
    var book by mutableStateOf(prefs.getString("book", null)?.let { json.decodeFromString<Book>(it) }
        ?: StarterBook.create())
        private set
    val formula get() = book.formulas.first { it.id == book.selected }
    fun save(next: Book) {
        prefs.edit().putString("book", json.encodeToString(next)).apply()
        book = next
    }
    fun replace(formula: Formula) {
        val next = book.copy(formulas = book.formulas.map { if (it.id == formula.id) formula else it })
        validateBook(next)
        save(next)
    }
    fun forSheet(lines: List<Line>): Book {
        if (lines.none { it.ref == "water" } || book.materials.any { it.id == "water" }) return book
        val water = Material("water","Distilled water",Tier.CARRIER,"Other",solvent="Distilled water")
        return book.copy(materials = book.materials + water)
    }

    fun complete(lines: List<Line>, pro: Boolean) {
        val source = forSheet(lines)
        val mix = FormulaEngine.mix(lines, source)
        val batch = Batch(newId(), formula.name, System.currentTimeMillis(), mix.total,
            cost = if (pro) FormulaEngine.cost(mix, source) else null,
            sheet = lines.map { Weighed(lineName(it,source),it.grams,it.dilution,it.solvent) })
        val usage = FormulaEngine.stockUsage(mix, source)
        val materials = if (!pro) book.materials else source.materials.map { m ->
            val used = usage[m.id]
            if (used == null || m.stock == null) m else m.copy(stock = (m.stock - used).coerceAtLeast(0.0))
        }
        save(book.copy(materials = materials, completed = book.completed + 1,
            batches = if (pro) listOf(batch) + book.batches else book.batches))
    }
}

fun validateBook(book: Book) {
    require(book.formulas.isNotEmpty() && book.formulas.any { it.id == book.selected })
    require(book.drops.isFinite() && book.drops > 0 && book.completed >= 0)
    require(book.formulas.distinctBy { it.id }.size == book.formulas.size)
    require(book.materials.distinctBy { it.id }.size == book.materials.size)
    require(book.materials.any { it.id == "alcohol" && it.tier == Tier.CARRIER })
    book.materials.forEach { m ->
        require(m.name.isNotBlank() && m.dilution in 0.0..1.0)
        require(m.solvent in solvents || (m.tier == Tier.CARRIER && m.solvent == "Distilled water"))
        require(listOfNotNull(m.stock, m.cost, m.limit).all { it.isFinite() && it >= 0 })
    }
    book.formulas.forEach { f ->
        require(f.name.isNotBlank() && f.lines.all {
            it.grams.isFinite() && it.grams > 0 && it.dilution in 0.0..1.0 && it.solvent in solvents && it.flag in flags
        })
        require(FormulaEngine.mix(f.lines, book).total.isFinite())
    }
}
