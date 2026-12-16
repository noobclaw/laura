package com.laura.reefledger

import java.security.MessageDigest
import java.security.SecureRandom
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

val codec = Json { encodeDefaults = true }
@Serializable
private data class Archive(val version: Int, val salt: String, val payload: String, val sha256: String)

object Backup {
    private fun digest(data: ByteArray) = MessageDigest.getInstance("SHA-256").digest(data)
    private fun encode(data: ByteArray) = Base64.getEncoder().encodeToString(data)
    private fun decode(s: String) = Base64.getDecoder().decode(s)
    private fun cipher(mode: Int, pass: String, salt: ByteArray, nonce: ByteArray): Cipher {
        require(pass.codePointCount(0, pass.length) >= 8 && salt.size == 16 && nonce.size == 12)
        val spec = PBEKeySpec(pass.toCharArray(), salt, 600000, 256)
        val key = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec)
        spec.clearPassword()
        return Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(mode, SecretKeySpec(key.encoded, "AES"), GCMParameterSpec(128, nonce))
        }
    }

    fun export(book: Ledger, pass: String): String {
        val random = SecureRandom()
        val salt = ByteArray(16).also(random::nextBytes)
        val nonce = ByteArray(12).also(random::nextBytes)
        val raw = codec.encodeToString(book.checked()).toByteArray()
        val sealed = nonce + cipher(Cipher.ENCRYPT_MODE, pass, salt, nonce).doFinal(raw)
        return codec.encodeToString(Archive(1, encode(salt), encode(sealed), encode(digest(sealed))))
    }

    fun preview(text: String, pass: String): Ledger {
        val archive = codec.decodeFromString<Archive>(text)
        require(archive.version == 1)
        val data = decode(archive.payload)
        require(data.size >= 28 && MessageDigest.isEqual(digest(data), decode(archive.sha256)))
        val raw = cipher(Cipher.DECRYPT_MODE, pass, decode(archive.salt), data.copyOf(12))
            .doFinal(data, 12, data.size - 12)
        return codec.decodeFromString<Ledger>(raw.decodeToString(throwOnInvalidSequence = true)).checked()
    }
}

object Csv {
    private val columns = listOf("type","id","tank","name","liters","gal","sg","fahrenheit",
        "light","skimmer","pump","doser","epoch_ms","note","sample","ppt","celsius","Alk","Ca","Mg","NO3","PO4","pH","percent")
    private val keys = parameters + "%"
    private fun bit(b: Boolean) = if (b) "1" else "0"
    private fun flag(s: String): Boolean {
        require(s == "1" || s == "0")
        return s == "1"
    }

    fun export(book: Ledger) = buildString {
        fun row(cells: List<String>) {
            append(cells.joinToString(",") { s ->
                val safe = if (s.firstOrNull() in listOf('=', '+', '-', '@', '\'', '\t', '\r', '\n', ' ') && s.toDoubleOrNull() == null) "'$s" else s
                "\"" + safe.replace("\"","\"\"") + "\""
            })
            append("\r\n")
        }
        row(columns)
        book.tanks.forEach { t ->
            row(listOf("tank", t.id, "", t.name, t.volume.toString(), bit(t.gal), bit(t.useSG), bit(t.fahrenheit)) +
                t.hardware + List(12) { "" })
        }
        book.entries.forEach { e ->
            row(listOf(e.kind, e.id, e.tank) + List(9) { "" } + listOf(e.time.toString(), e.note, bit(e.sample)) +
                keys.map { e.values[it]?.toString().orEmpty() })
        }
    }

    fun preview(text: String): Ledger {
        val tanks = mutableListOf<Tank>()
        val entries = mutableListOf<Entry>()
        val row = mutableListOf<String>()
        val field = StringBuilder()
        var header = true
        var quoted = false
        var closed = false
        val source = text.removePrefix("\uFEFF") + "\n"
        var i = 0
        while (i < source.length) {
            val c = source[i++]
            if (quoted) {
                if (c != '"') field.append(c)
                else if (source.getOrNull(i) == '"') { field.append('"'); i++ }
                else { quoted = false; closed = true }
            } else if (c == ',' || c == '\n' || c == '\r') {
                row.add(field.toString().removePrefix("'"))
                field.clear()
                closed = false
                if (c == ',') continue
                if (row.size == 1 && row[0].isEmpty()) { row.clear(); continue }
                require(row.size == columns.size)
                if (header) { require(row == columns); header = false }
                else if (row[0] == "tank") {
                    require(row[2].isEmpty() && row.drop(12).all { it.isEmpty() })
                    tanks.add(Tank(row[1], row[3], row[4].toDouble(), flag(row[5]), flag(row[6]), flag(row[7]), row.slice(8..11)))
                } else {
                    require(row.slice(3..11).all { it.isEmpty() })
                    val values = keys.zip(row.drop(15)).filter { it.second.isNotEmpty() }.associate { it.first to it.second.toDouble() }
                    entries.add(Entry(row[1], row[2], row[12].toLong(), row[0], values, row[13], flag(row[14])))
                }
                row.clear()
            } else {
                require(!closed)
                if (c == '"') { require(field.isEmpty()); quoted = true } else field.append(c)
            }
        }
        require(!header && !quoted)
        return Ledger(tanks, entries).checked()
    }
}
