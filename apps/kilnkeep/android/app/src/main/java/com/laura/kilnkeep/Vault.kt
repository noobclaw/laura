package com.laura.kilnkeep

import android.util.AtomicFile
import org.json.JSONArray
import org.json.JSONObject
import java.io.*
import java.security.DigestInputStream
import java.security.MessageDigest
import java.util.zip.*

private const val MANIFEST = "manifest.json"
private const val LIMIT = 32 * 1024 * 1024
private val hashPattern = Regex("[0-9a-f]{64}")
private fun ByteArray.hex() = joinToString("") { "%02x".format(it.toInt() and 255) }
private fun digest() = MessageDigest.getInstance("SHA-256")
private fun String.sha() = digest().digest(toByteArray()).hex()

private fun Record.json(): JSONObject = JSONObject().apply {
    put("id",id); put("kind",kind); put("name",name); put("stage",stage)
    put("clay",clay); put("wet",wet); put("fired",fired); put("base",base)
    put("dip",dip); put("accent",accent); put("cone",cone); put("notes",notes); put("art",art)
    put("photos",JSONArray(photos.map { JSONObject().put("hash",it.hash).put("stage",it.stage) }))
    put("materials",JSONArray(materials.map {
        JSONObject().put("name",it.name).put("parts",it.parts).put("extra",it.extra)
    }))
}
private fun <T> JSONArray.readRows(f: (JSONObject) -> T) = List(length()) { f(getJSONObject(it)) }
private fun JSONObject.record() = Record(
    getString("id"),getString("kind"),getString("name"),getString("stage"),getString("clay"),
    getString("wet"),getString("fired"),getString("base"),getString("dip"),getString("accent"),
    getString("cone"),getString("notes"),getString("art"),
    getJSONArray("photos").readRows { Photo(it.getString("stage"),it.getString("hash")) },
    getJSONArray("materials").readRows { Material(it.getString("name"),it.getDouble("parts"),it.getBoolean("extra")) }
)
private fun List<Record>.checked(): List<Record> {
    require(all { it.valid } && distinctBy { it.id }.size == size)
    return this
}
fun List<Record>.hashes() = flatMap { row -> row.photos.map { it.hash } }.toSet()
object ManifestCodec {
    fun encode(rows: List<Record>): ByteArray {
        val body = JSONArray(rows.checked().map { it.json() }).toString()
        val data = JSONObject().put("version",1).put("sha256",body.sha()).put("records",body).toString().toByteArray()
        require(data.size <= LIMIT)
        return data
    }
    fun decode(data: ByteArray): List<Record> {
        require(data.size <= LIMIT)
        val manifest = JSONObject(data.toString(Charsets.UTF_8))
        require(manifest.getInt("version") == 1)
        val body = manifest.getString("records")
        require(body.sha() == manifest.getString("sha256"))
        return JSONArray(body).readRows { it.record() }.checked()
    }
}
private fun InputStream.transfer(out: OutputStream, max: Long): Long {
    val buffer = ByteArray(65536)
    var total = 0L
    while (true) {
        val n = read(buffer)
        if (n < 0) return total
        total += n
        require(total <= max)
        out.write(buffer,0,n)
    }
}
private fun InputStream.metadata() = ByteArrayOutputStream().also { transfer(it,LIMIT.toLong()) }.toByteArray()

class Vault(private val root: File) {
    private val db by lazy { AtomicFile(File(root,"studio.json")) }
    private val photos = File(root,"photos").apply { mkdirs() }
    fun photo(hash: String): File {
        require(hashPattern.matches(hash))
        return File(photos,hash)
    }
    fun load(): List<Record> {
        if (!db.baseFile.exists() && !File(db.baseFile.path+".bak").exists()) return emptyList()
        return ManifestCodec.decode(db.readFully()).also { rows ->
            require(rows.hashes().all { photo(it).isFile })
        }
    }
    fun commit(rows: List<Record>) {
        require(rows.hashes().all { photo(it).isFile })
        val data = ManifestCodec.encode(rows)
        val out = db.startWrite()
        try { out.write(data); out.fd.sync(); db.finishWrite(out) }
        catch (e: Exception) { db.failWrite(out); throw e }
        check(db.readFully().contentEquals(data))
    }

    // Immutable, content-addressed originals. A failed import never changes live references.
    fun attach(input: InputStream, expected: String? = null): String {
        val temp = File.createTempFile("photo",".tmp",photos)
        try {
            val md = digest()
            temp.outputStream().use { out ->
                require(DigestInputStream(input,md).transfer(out,512L*1024*1024) > 0)
                out.fd.sync()
            }
            val hash = md.digest().hex()
            require(expected == null || expected == hash)
            check(temp.renameTo(photo(hash)))
            return hash
        } finally { temp.delete() }
    }
    fun export(rows: List<Record>, output: OutputStream, zip: Boolean) {
        if (!zip) {
            output.write(ManifestCodec.encode(rows.map { it.copy(photos=emptyList()) }))
            return
        }
        ZipOutputStream(output.buffered()).use { stream ->
            stream.putNextEntry(ZipEntry(MANIFEST))
            stream.write(ManifestCodec.encode(rows))
            stream.closeEntry()
            for (hash in rows.hashes()) {
                stream.putNextEntry(ZipEntry("photos/$hash"))
                val md = digest()
                DigestInputStream(photo(hash).inputStream(),md).use { it.copyTo(stream) }
                check(md.digest().hex() == hash)
                stream.closeEntry()
            }
        }
    }
    fun read(input: InputStream, zip: Boolean): List<Record> {
        if (!zip) return ManifestCodec.decode(input.metadata()).also { require(it.hashes().isEmpty()) }
        ZipInputStream(input.buffered()).use { stream ->
            require(stream.nextEntry?.name == MANIFEST)
            val rows = ManifestCodec.decode(stream.metadata())
            val required = rows.hashes().toMutableSet()
            while (true) {
                val entry = stream.nextEntry ?: break
                val hash = entry.name.removePrefix("photos/")
                require(entry.name == "photos/$hash" && required.remove(hash))
                attach(stream,hash)
                stream.closeEntry()
            }
            require(required.isEmpty())
            return rows
        }
    }
}
