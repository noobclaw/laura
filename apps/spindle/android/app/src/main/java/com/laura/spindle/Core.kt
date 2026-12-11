package com.laura.spindle

import java.text.Normalizer
import java.util.Locale
import java.util.UUID
import kotlinx.serialization.Serializable

const val DEMO = "demo"
const val FAVORITES = "favorites"

@Serializable
data class Source(val id: String, val name: String, val location: String, val folder: Boolean = false)

@Serializable
data class Song(
    val source: String, val path: String, val location: String,
    val artist: String, val album: String, val title: String, val number: Int? = null,
    val albumArtist: String = artist, val size: Long = -1, val art: String = "",
    val duration: Int = 0, val added: Long = System.currentTimeMillis(),
    val tagged: Boolean = false
) {
    @kotlinx.serialization.Transient
    val id: String = UUID.nameUUIDFromBytes("$source/$path".toByteArray()).toString()
    val albumKey: Pair<String, String> get() = album.lowercase(Locale.ROOT) to albumArtist.lowercase(Locale.ROOT)
}

@Serializable
data class SongList(val id: String, val name: String, val songs: List<String> = emptyList())

@Serializable
data class Shelf(
    val sources: List<Source>, val songs: List<Song>,
    val lists: List<SongList> = emptyList(), val favorites: List<String> = emptyList()
)

object PathInference {
    private val disc = Regex("""(cd|disc|disk|side)\s*[0-9a-z]{1,2}""", RegexOption.IGNORE_CASE)
    private val numbered = Regex("""^(?:\d{1,2}-)?(\d{1,3})(?:\s*[-._)]\s*|\s+)(.+)$""")
    private val formats = setOf("mp3", "m4a", "aac", "flac", "wav", "ogg", "opus")
    fun audio(path: String) = path.substringAfterLast('.', "").lowercase(Locale.ROOT) in formats
    fun guess(source: String, path: String, location: String, size: Long = -1): Song {
        val parts = path.split('/').filter(String::isNotEmpty)
        var folders = parts.dropLast(1)
        if (folders.lastOrNull()?.matches(disc) == true) folders = folders.dropLast(1)
        val base = parts.last().substringBeforeLast('.').trim()
        val match = numbered.matchEntire(base)
        val title = (match?.groupValues?.get(2) ?: base).replace('_', ' ').trim()
        val pair = folders.singleOrNull()?.split(" - ", limit = 2)
        val artist = folders.dropLast(1).lastOrNull() ?: pair?.takeIf { it.size == 2 }?.first() ?: "Unknown Artist"
        val album = pair?.last() ?: folders.lastOrNull() ?: "Unknown Album"
        return Song(source, path, location, artist, album, title, match?.groupValues?.get(1)?.toInt(), size = size)
    }
}

class LibraryIndex(songs: List<Song>) {
    val albums = songs.groupBy { it.albumKey }.mapValues { (_, items) ->
        items.sortedWith(compareBy({ it.number ?: Int.MAX_VALUE }, { it.path }))
    }
    val artists = songs.groupBy { it.artist }
    private fun fold(value: String) = marks.replace(Normalizer.normalize(value, Normalizer.Form.NFKD), "").lowercase(Locale.ROOT)
    private val marks = Regex("\\p{M}+")
    private val trackText = songs.map { fold("${it.title}\n${it.album}\n${it.artist}") to it }
    private val albumText = albums.values.map { fold("${it.first().album}\n${it.first().albumArtist}") to it }
    private val artistText = artists.keys.map { fold(it) to it }
    data class Hits(val songs: List<Song>, val albums: List<List<Song>>, val artists: List<String>)
    fun search(query: String): Hits {
        val q = fold(query.trim())
        fun <T> matches(index: List<Pair<String, T>>, limit: Int) =
            index.asSequence().filter { q in it.first }.take(limit).map { it.second }.toList()
        return if (q.isEmpty()) Hits(emptyList(), emptyList(), emptyList())
        else Hits(matches(trackText, 60), matches(albumText, 20), matches(artistText, 10))
    }
}

object Limits {
    fun source(pro: Boolean, sources: List<Source>) = pro || sources.none { it.id != DEMO }
    fun playlist(pro: Boolean, count: Int) = pro || count < 2
    fun download(pro: Boolean, complete: Int, reserved: Int, adding: Int) = pro || complete + reserved + adding <= 20
}

enum class Order { LIST, SHUFFLE, ONE }

class PlayQueue {
    var ids = emptyList<String>()
        private set
    var current: String? = null
        private set
    var order = Order.LIST
        set(value) {
            field = value
            remaining = ids.filterNot { it == current }.shuffled()
        }
    private var remaining = emptyList<String>()
    fun select(items: List<String>, start: String) {
        ids = items.distinct()
        current = start
        remaining = ids.filterNot { it == start }.shuffled()
    }
    fun move(index: Int, offset: Int) {
        if (index !in ids.indices || index + offset !in ids.indices) return
        ids = ids.toMutableList().apply { add(index + offset, removeAt(index)) }
    }
    fun advance(direction: Int = 1, automatic: Boolean = true): String? {
        if (ids.isEmpty()) return null
        current = when {
            automatic && order == Order.ONE -> current
            order == Order.SHUFFLE && direction > 0 -> {
                if (remaining.isEmpty()) {
                    val first = ids.filterNot { it == current }.randomOrNull() ?: ids.first()
                    remaining = listOf(first) + ids.filterNot { it == first }.shuffled()
                }
                remaining.first().also { remaining = remaining.drop(1) }
            }
            else -> ids[Math.floorMod(ids.indexOf(current) + direction, ids.size)]
        }
        return current
    }
}

fun clockText(ms: Int): String {
    val s = ms.coerceAtLeast(0) / 1000
    return String.format(Locale.ROOT, "%02d:%02d", s / 60, s % 60)
}

fun byteText(bytes: Long): String {
    if (bytes < 1024) return "$bytes B"
    val unit = if (bytes >= 1024L * 1024 * 1024) 3 else if (bytes >= 1024L * 1024) 2 else 1
    return String.format(Locale.ROOT, "%.1f %s", bytes.toDouble() / (1L shl (10 * unit)), listOf("", "KiB", "MiB", "GiB")[unit])
}
