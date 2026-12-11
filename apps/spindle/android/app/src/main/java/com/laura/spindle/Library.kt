package com.laura.spindle

import android.app.Application
import android.content.Context
import android.content.Intent
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.util.AtomicFile
import java.io.File
import java.io.IOException
import java.util.UUID
import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

class SpindleApp : Application() {
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val prefs by lazy { getSharedPreferences("settings", MODE_PRIVATE) }
    val playStore by lazy { PlayBilling(this) { result, items -> scope.launch { billing.updated(result, items) } } }
    val billing: ProBillingRepository by lazy {
        ProBillingRepository(playStore, prefs.getBoolean("pro", false)) { prefs.edit().putBoolean("pro", it).apply() }
    }
    val library by lazy { Library(this) }
    val transport by lazy { Transport(this) }
}

class Library(private val app: SpindleApp) {
    private val json = Json { ignoreUnknownKeys = true }
    private val file = AtomicFile(File(app.filesDir, "shelf.json"))
    private val writes = Channel<Shelf>(Channel.CONFLATED)
    private val scope = app.scope
    val credentials = Credentials(app)
    private val prefs = app.getSharedPreferences("downloads", Context.MODE_PRIVATE)
    val notice = MutableStateFlow("")
    val shelf = MutableStateFlow(loadShelf())
    val scanning = MutableStateFlow(emptySet<String>())
    val artwork = File(app.filesDir, "artwork").apply { mkdirs() }
    private val offline = File(app.filesDir, "offline").apply { mkdirs() }
    val completed = MutableStateFlow(offline.listFiles().orEmpty().filter { !it.name.endsWith(".part") }.associate { it.name to it.length() })
    val pending = MutableStateFlow(prefs.getString("queue", "").orEmpty().split(',').filter { it.isNotBlank() })
    private val scanJobs = mutableMapOf<String, Job>()
    private val workerScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var downloading = false
    private val pro get() = app.billing.state.value.pro

    private fun loadShelf(): Shelf {
        if (!file.baseFile.exists() && !File(file.baseFile.path + ".bak").exists()) return Demo.shelf
        return try {
            json.decodeFromString<Shelf>(file.readFully().decodeToString())
        } catch (_: Exception) {
            if (file.baseFile.isFile) runCatching {
                file.baseFile.copyTo(File(app.filesDir, "shelf-recovery-" + System.currentTimeMillis() + ".json"))
            }
            notice.value = "storage_error"
            Demo.shelf
        }
    }
    init {
        workerScope.launch {
            for (snapshot in writes) {
                try {
                    val bytes = json.encodeToString(snapshot).toByteArray()
                    val output = file.startWrite()
                    try { output.write(bytes); file.finishWrite(output) }
                    catch (e: IOException) { file.failWrite(output); throw e }
                } catch (_: IOException) { notice.value = "storage_error" }
            }
        }
        scope.launch { yield(); downloadNext() }
    }
    private fun edit(transform: (Shelf) -> Shelf) {
        val next = transform(shelf.value)
        shelf.value = next
        writes.trySend(next)
    }
    fun add(name: String, location: String, folder: Boolean, user: String = "", password: String = ""): Boolean {
        if (!Limits.source(pro, shelf.value.sources)) return false
        val address = if (folder) location else DavListing.root(location).toASCIIString()
        val id = UUID.randomUUID().toString()
        val source = Source(id, name.trim().ifBlank { if (folder) "SAF" else "WebDAV" }, address, folder)
        if (folder) app.contentResolver.takePersistableUriPermission(Uri.parse(address), Intent.FLAG_GRANT_READ_URI_PERMISSION)
        else credentials.put(id, user, password)
        edit { it.copy(sources = it.sources + source) }
        scan(source)
        return true
    }

    private fun Shelf.withSongs(kept: List<Song>): Shelf {
        val ids = kept.mapTo(HashSet()) { it.id }
        return copy(songs = kept, favorites = favorites.filter { it in ids },
            lists = lists.map { list -> list.copy(songs = list.songs.filter { it in ids }) })
    }
    fun remove(source: Source) {
        if (source.id == DEMO) return
        scanJobs[source.id]?.cancel()
        val removed = shelf.value.songs.filter { it.source == source.id }
        removeDownloads(removed.map { it.id }.toSet())
        edit { s -> s.withSongs(s.songs.filterNot { it.source == source.id }).copy(sources = s.sources - source) }
        credentials.remove(source.id)
        if (source.folder && shelf.value.sources.none { it.location == source.location }) runCatching {
            app.contentResolver.releasePersistableUriPermission(Uri.parse(source.location), Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
    }

    fun scan(source: Source) {
        if (source.id in scanning.value || source.id == DEMO) return
        scanning.value += source.id
        scanJobs[source.id] = scope.launch {
            try {
                val seen = mutableSetOf<String>()
                withContext(Dispatchers.IO) {
                    val emit: (List<Song>) -> Unit = { batch ->
                        ensureActive()
                        if (batch.isNotEmpty()) runBlocking(Dispatchers.Main.immediate) {
                            if (source in shelf.value.sources) {
                                seen.addAll(batch.map { it.id })
                                val existing = shelf.value.songs.associateBy { it.id }
                                val changed = batch.filter { it.id !in existing || it.size != existing[it.id]?.size }
                                if (changed.isNotEmpty()) {
                                    val ids = changed.mapTo(HashSet()) { it.id }
                                    val replacements = changed.map { song ->
                                        existing[song.id]?.let { old -> song.copy(added = old.added, art = old.art) } ?: song
                                    }
                                    removeDownloads(ids.intersect(completed.value.keys))
                                    edit { s -> s.copy(songs = s.songs.filterNot { it.id in ids } + replacements) }
                                }
                            }
                        }
                    }
                    if (source.folder) scanFolder(app, source, emit) else dav(source).scan(emit)
                }
                val missing = shelf.value.songs.filter { it.source == source.id && it.id !in seen }.mapTo(HashSet()) { it.id }
                if (missing.isNotEmpty()) {
                    removeDownloads(missing)
                    edit { s -> s.withSongs(s.songs.filterNot { it.id in missing }) }
                }
                val untagged = shelf.value.songs.filter { it.source == source.id && !it.tagged }
                for (batch in untagged.chunked(8)) {
                    val enriched = withContext(Dispatchers.IO) { batch.associate { it.id to enrich(source, it) } }
                    edit { s -> s.copy(songs = s.songs.map { enriched[it.id] ?: it }) }
                }
            } catch (e: CancellationException) { throw e }
            catch (e: Exception) { notice.value = if (e.message in listOf("HTTP 401", "HTTP 403")) "auth_error" else "source_error" }
            finally { scanning.value -= source.id; scanJobs.remove(source.id) }
        }
    }

    fun dav(source: Source) = DavClient(source, credentials.header(source.id))
    fun cached(song: Song): File? = File(offline, song.id).takeIf { it.isFile }
    fun local(song: Song): File? = cached(song) ?: if (song.source == DEMO) Demo.file(app.filesDir, song) else null

    private fun enrich(source: Source, song: Song): Song {
        val reader = MediaMetadataRetriever()
        var network: android.media.MediaDataSource? = null
        return try {
            val local = cached(song)
            when {
                local != null -> reader.setDataSource(local.absolutePath)
                source.folder -> reader.setDataSource(app, Uri.parse(song.location))
                else -> { network = dav(source).media(song); reader.setDataSource(network) }
            }
            fun tag(key: Int) = reader.extractMetadata(key)?.trim()?.takeIf(String::isNotEmpty)
            val picture = reader.embeddedPicture
            val art = if (picture != null) {
                val name = UUID.nameUUIDFromBytes(picture).toString()
                val target = File(artwork, name)
                if (!target.isFile) {
                    val temp = File.createTempFile("art", ".part", artwork)
                    try { temp.writeBytes(picture); check(temp.renameTo(target) || target.exists()) } finally { temp.delete() }
                }
                name
            } else song.art
            val artist = tag(MediaMetadataRetriever.METADATA_KEY_ARTIST) ?: song.artist
            song.copy(title = tag(MediaMetadataRetriever.METADATA_KEY_TITLE) ?: song.title, artist = artist,
                album = tag(MediaMetadataRetriever.METADATA_KEY_ALBUM) ?: song.album,
                albumArtist = tag(MediaMetadataRetriever.METADATA_KEY_ALBUMARTIST) ?: artist,
                number = tag(MediaMetadataRetriever.METADATA_KEY_CD_TRACK_NUMBER)?.substringBefore('/')?.toIntOrNull() ?: song.number,
                duration = tag(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toIntOrNull() ?: song.duration,
                art = art, tagged = true)
        } catch (_: Exception) { song }
        finally { runCatching { reader.release() }; network?.close() }
    }

    fun createList(name: String): Boolean {
        if (!Limits.playlist(pro, shelf.value.lists.size)) return false
        if (name.isNotBlank()) edit { it.copy(lists = it.lists + SongList(UUID.randomUUID().toString(), name.trim())) }
        return true
    }
    fun deleteList(id: String) = edit { it.copy(lists = it.lists.filterNot { list -> list.id == id }) }
    fun toggleInList(id: String, song: Song) = edit { s ->
        fun toggle(ids: List<String>) = if (song.id in ids) ids - song.id else ids + song.id
        if (id == FAVORITES) s.copy(favorites = toggle(s.favorites))
        else s.copy(lists = s.lists.map { if (it.id == id) it.copy(songs = toggle(it.songs)) else it })
    }
    fun enqueue(songs: List<Song>): Boolean {
        val new = songs.map { it.id }.distinct().filterNot { it in completed.value || it in pending.value }
        if (!Limits.download(pro, completed.value.size, pending.value.size, new.size)) return false
        setPending(pending.value + new)
        downloadNext()
        return true
    }
    private fun setPending(ids: List<String>) {
        pending.value = ids
        prefs.edit().putString("queue", ids.joinToString(",")).apply()
    }
    fun removeDownloads(ids: Set<String>) {
        setPending(pending.value.filterNot { it in ids })
        val removed = ids.filter { val f = File(offline, it); !f.exists() || f.delete() }
        completed.value -= removed.toSet()
    }
    private fun downloadNext() {
        if (downloading || pending.value.isEmpty()) return
        downloading = true
        scope.launch {
            try {
                while (pending.value.isNotEmpty()) {
                    val id = pending.value.first()
                    val song = shelf.value.songs.firstOrNull { it.id == id }
                    val source = shelf.value.sources.firstOrNull { it.id == song?.source }
                    val tmp = File(offline, "$id.part")
                    try {
                        if (song != null && source != null && cached(song) == null) {
                            withContext(Dispatchers.IO) {
                                val stream = when {
                                    source.id == DEMO -> Demo.file(app.filesDir, song).inputStream()
                                    source.folder -> requireNotNull(app.contentResolver.openInputStream(Uri.parse(song.location)))
                                    else -> dav(source).stream(song)
                                }
                                stream.use { input -> tmp.outputStream().use { output -> input.copyTo(output) } }
                                check(tmp.length() > 0 && (song.size < 0 || tmp.length() == song.size))
                            }
                            if (id in pending.value) {
                                val target = File(offline, id)
                                check(tmp.renameTo(target))
                                completed.value += id to target.length()
                            }
                        }
                    } catch (e: CancellationException) { throw e }
                    catch (_: Exception) { notice.value = "download_error" }
                    finally { tmp.delete(); setPending(pending.value - id) }
                }
            } finally { downloading = false }
        }
    }
}
