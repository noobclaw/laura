package com.laura.spindle

import android.content.Context
import android.media.MediaDataSource
import android.net.Uri
import android.provider.DocumentsContract
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.io.FilterInputStream
import java.io.IOException
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.InetAddress
import java.net.ProtocolException
import java.net.Proxy
import java.net.URI
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import okhttp3.OkHttpClient
import okhttp3.Request

class Credentials(ctx: Context) {
    private val prefs = ctx.getSharedPreferences("credentials", Context.MODE_PRIVATE)
    private val alias = "spindle-webdav"
    @Synchronized private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
            generateKey()
        }
    }
    fun put(id: String, user: String, password: String) {
        if (user.isEmpty() && password.isEmpty()) return
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        cipher.updateAAD(id.toByteArray())
        val data = cipher.iv + cipher.doFinal("$user:$password".toByteArray())
        check(prefs.edit().putString(id, Base64.encodeToString(data, Base64.NO_WRAP)).commit())
    }
    fun header(id: String): String? {
        val value = prefs.getString(id, null) ?: return null
        val data = Base64.decode(value, Base64.DEFAULT)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, data, 0, 12))
        cipher.updateAAD(id.toByteArray())
        return "Basic " + Base64.encodeToString(cipher.doFinal(data, 12, data.size - 12), Base64.NO_WRAP)
    }
    fun remove(id: String) { prefs.edit().remove(id).apply() }
}

class DavClient(private val source: Source, private val auth: String?) {
    private val base = DavListing.root(source.location)
    private fun checkAddress(uri: URI) {
        require(DavListing.inside(base, uri))
        if (uri.scheme == "http") {
            require(InetAddress.getAllByName(uri.host).all {
                it.isSiteLocalAddress || it.isLinkLocalAddress || it.isLoopbackAddress ||
                    (it.address.size == 16 && (it.address[0].toInt() and 0xfe) == 0xfc)
            }) { "HTTPS required" }
        }
    }
    private fun open(uri: URI): HttpURLConnection {
        checkAddress(uri)
        return (uri.toURL().openConnection(Proxy.NO_PROXY) as HttpURLConnection).apply {
            connectTimeout = 8000
            readTimeout = 8000
            instanceFollowRedirects = false
            useCaches = false
            setRequestProperty("Accept-Encoding", "identity")
            auth?.let { setRequestProperty("Authorization", it) }
        }
    }
    private fun listing(uri: URI): List<DavEntry> {
        val connection = open(uri)
        val xml = try {
            try {
                connection.requestMethod = "PROPFIND"
            } catch (_: ProtocolException) {
                // Some Android URL handlers restrict method names. Use the same origin and TLS policy.
                val request = Request.Builder().url(uri.toASCIIString()).method("PROPFIND", null).header("Depth", "1")
                auth?.let { request.header("Authorization", it) }
                return davTransport.newCall(request.build()).execute().use { response ->
                    if (!response.isSuccessful) throw IOException("HTTP ${response.code}")
                    DavListing.parse(readXml(requireNotNull(response.body).byteStream()), base, uri)
                }
            }
            connection.setRequestProperty("Depth", "1")
            if (connection.responseCode !in 200..299) throw IOException("HTTP ${connection.responseCode}")
            connection.inputStream.use(::readXml)
        } finally {
            connection.disconnect()
        }
        return DavListing.parse(xml, base, uri)
    }
    fun scan(emit: (List<Song>) -> Unit) {
        val folders = ArrayDeque<URI>().apply { add(base) }
        val visited = mutableSetOf<String>()
        while (folders.isNotEmpty()) {
            val uri = folders.removeFirst()
            if (!visited.add(uri.path)) continue
            val entries = listing(uri)
            entries.filter { it.directory }.forEach { folders.add(it.url) }
            emit(entries.filter { !it.directory && PathInference.audio(it.path) }.map {
                PathInference.guess(source.id, it.path, it.url.toASCIIString(), it.bytes)
            })
        }
    }

    fun stream(song: Song, offset: Long = 0): InputStream {
        val conn = open(URI(song.location))
        try {
            if (offset > 0) conn.setRequestProperty("Range", "bytes=$offset-")
            val code = conn.responseCode
            if (code !in listOf(200, 206)) throw IOException("HTTP $code")
            val input = conn.inputStream
            if (offset > 0 && code == 200) {
                var left = offset
                while (left > 0) {
                    val skipped = input.skip(left)
                    if (skipped > 0) left -= skipped
                    else if (input.read() < 0) throw IOException("End of file") else left--
                }
            }
            return object : FilterInputStream(input) {
                override fun close() { try { super.close() } finally { conn.disconnect() } }
            }
        } catch (e: Exception) {
            conn.disconnect()
            throw e
        }
    }

    fun media(song: Song) = object : MediaDataSource() {
        private var input: InputStream? = null
        private var next = -1L
        @Synchronized override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
            if (song.size >= 0 && position >= song.size) return -1
            if (next != position || input == null) {
                input?.close()
                input = stream(song, position).buffered(65536)
            }
            val count = requireNotNull(input).read(buffer, offset, size)
            next = position + count
            return count
        }
        override fun getSize() = song.size
        @Synchronized override fun close() { input?.close(); input = null }
    }

    companion object {
        private val davTransport = OkHttpClient.Builder().proxy(Proxy.NO_PROXY).followRedirects(false)
            .followSslRedirects(false).build()
        private fun readXml(input: InputStream): String {
            val bytes = java.io.ByteArrayOutputStream()
            val buffer = ByteArray(16384)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                if (bytes.size() + count > 32 * 1024 * 1024) throw IOException("Listing too large")
                bytes.write(buffer, 0, count)
            }
            return bytes.toString("UTF-8")
        }
    }
}

fun scanFolder(ctx: Context, source: Source, emit: (List<Song>) -> Unit) {
    val tree = Uri.parse(source.location)
    val folders = ArrayDeque<Pair<String, String>>()
    folders.add(DocumentsContract.getTreeDocumentId(tree) to "")
    val visited = mutableSetOf<String>()
    val columns = arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME,
        DocumentsContract.Document.COLUMN_MIME_TYPE, DocumentsContract.Document.COLUMN_SIZE)
    while (folders.isNotEmpty()) {
        val (id, prefix) = folders.removeFirst()
        if (!visited.add(id)) continue
        val uri = DocumentsContract.buildChildDocumentsUriUsingTree(tree, id)
        val batch = mutableListOf<Song>()
        val cursor = ctx.contentResolver.query(uri, columns, null, null, null) ?: throw IOException("Folder unavailable")
        cursor.use {
            while (it.moveToNext()) {
                val child = it.getString(0)
                val name = it.getString(1) ?: continue
                if (name.startsWith('.') || name.startsWith('@')) continue
                val path = prefix + name
                if (it.getString(2) == DocumentsContract.Document.MIME_TYPE_DIR) folders.add(child to "$path/")
                else if (PathInference.audio(path)) batch += PathInference.guess(source.id, path,
                    DocumentsContract.buildDocumentUriUsingTree(tree, child).toString(), if (it.isNull(3)) -1 else it.getLong(3))
            }
        }
        emit(batch)
    }
}
