package com.laura.spindle

import java.net.URI
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class SpindleCoreTest {
    @get:Rule val temp = TemporaryFolder()
    private fun guess(path: String) = PathInference.guess("nas",path,path)

    @Test fun inferTrackBeforeReadingMetadata() {
        val track = guess("Artist/Album/01 Track.flac")
        assertEquals("Artist",track.artist)
        assertEquals("Album",track.album)
        assertEquals(1,track.number)
        assertEquals("Track",track.title)
        val disc = guess("Jazz/Miles Davis/Kind of Blue/CD1/1-04 All Blues.m4a")
        assertEquals(4,disc.number)
        assertEquals("Kind of Blue",disc.album)
        assertEquals("All Blues",disc.title)
        assertEquals("Glory Box",guess("Portishead - Dummy/04 Glory_Box.flac").title)
        assertEquals("Portishead",guess("Portishead - Dummy/04 Glory_Box.flac").artist)
        assertNull(guess("Prince/1999.mp3").number)
        assertEquals("Unknown Album",guess("loose.mp3").album)
        assertTrue(PathInference.audio("artist/A+ B.OPUS"))
        assertFalse(PathInference.audio("cover.jpg"))
    }

    @Test fun albumsMergeAcrossSourcesByAlbumAndArtist() {
        val a = guess("A/Blue/02 Café.mp3")
        val b = guess("a/blue/01 First.flac").copy(source="folder")
        val c = guess("B/Blue/01 Third.wav")
        val index = LibraryIndex(listOf(a,b,c))
        assertEquals(2,index.albums.size)
        assertEquals(listOf(b,a),index.albums.getValue(a.albumKey))
        assertEquals(a,index.search("cafe").songs.single())
        assertEquals(2,index.search("BLUE").albums.size)
        assertTrue("B" in index.search("b").artists)
    }

    private val root = URI("https://nas.local:5443/Music/")
    private fun entry(href: String, props: String, status: String = "200 OK") = """
        <D:response><D:href>$href</D:href><D:propstat><D:prop>$props</D:prop>
        <D:status>HTTP/1.1 $status</D:status></D:propstat></D:response>"""
    @Test fun multistatusEncodingAndOriginBoundaries() {
        val props = "<D:resourcetype/><D:getcontentlength>4200</D:getcontentlength>"
        val href = "/Music/%E4%B9%90%E9%98%9F+A%20%23%25.flac"
        val xml = "<D:multistatus xmlns:D=\"DAV:\">" +
            entry(root.toASCIIString(),"") + entry(href,props) +
            entry("Records/","<D:resourcetype><D:collection/></D:resourcetype>") +
            entry("missing.mp3",props,"404 Not Found") + entry("@eaDir/","") +
            entry("https://other.local/Music/private.mp3",props) + entry("/secret.mp3",props) +
            entry("%2e%2e/private.mp3",props) + entry("A%2FB.mp3",props) + "</D:multistatus>"
        val result = DavListing.parse(xml,root,root)
        assertEquals(listOf("乐队+A #%.flac","Records"),result.map { it.path })
        assertEquals(href,result.first().url.rawPath)
        assertEquals(4200L,result.first().bytes)
        assertTrue(result.last().directory)
        assertEquals(URI("http://nas.local:5005/Music/"),DavListing.root("nas.local:5005/Music"))
        assertThrows(IllegalArgumentException::class.java) { DavListing.root("https://user:secret@nas.local/music") }
        assertThrows(IllegalArgumentException::class.java) { DavListing.parse("<!DOCTYPE root><root/>",root,root) }
    }

    @Test fun removingItemsReturnsFreeSlots() {
        val demo = Demo.shelf.sources.single()
        val extra = Source("nas","Music","https://nas.local/")
        val sources = mutableListOf(demo)
        assertTrue(Limits.source(false,sources))
        sources += extra
        assertFalse(Limits.source(false,sources))
        sources.remove(extra)
        assertTrue(Limits.source(false,sources))
        val playlists = mutableListOf("Evening","Morning")
        assertFalse(Limits.playlist(false,playlists.size))
        playlists.removeAt(0)
        assertTrue(Limits.playlist(false,playlists.size))
        val downloads = (1..20).toMutableSet()
        assertFalse(Limits.download(false,downloads.size,0,1))
        downloads.remove(12)
        assertTrue(Limits.download(false,downloads.size,0,1))
        assertFalse(Limits.download(false,downloads.size,1,1))
        assertTrue(Limits.download(true,20,10,99))
        assertTrue(Limits.source(true,listOf(demo,extra)))
        assertTrue(Limits.playlist(true,10))
    }

    @Test fun shuffleCyclesAndQueueEdits() {
        val ids = (1..8).map(Int::toString)
        val queue = PlayQueue()
        queue.select(ids,ids[3])
        queue.order=Order.SHUFFLE
        val first = listOf(queue.current) + List(7) { queue.advance() }
        val second = List(8) {queue.advance()}
        assertEquals(ids.toSet(),first.toSet())
        assertEquals(ids.toSet(),second.toSet())
        assertNotEquals(first.last(),second.first())
        queue.order=Order.ONE
        assertEquals(queue.current,queue.advance())
        queue.select(ids,ids.last()); queue.order=Order.LIST
        assertEquals(ids.first(),queue.advance())
        queue.move(0,1)
        assertEquals(listOf("2","1"),queue.ids.take(2))
    }

    @Test fun durationsAndSizes() {
        assertEquals("00:00",clockText(-2))
        assertEquals("01:42",clockText(102000))
        assertEquals("23 B",byteText(23))
        assertEquals("2.0 KiB",byteText(2048))
        assertEquals("1.5 MiB",byteText(1572864))
    }

    @Test fun indexedLocalSearchWithinInteractionBudget() {
        val songs = List(12000) { i -> guess("Artist${i % 100}/Album${i % 300}/${i} Night.flac") }
        val index = LibraryIndex(songs)
        repeat(4) { index.search("11999") }
        val timings = List(9) {
            val start = System.nanoTime()
            val result = index.search("11999")
            val elapsed = System.nanoTime() - start
            assertEquals(1, result.songs.size)
            elapsed
        }
        assertTrue("Median search exceeded 150 ms", timings.sorted()[4] <= 150_000_000L)
    }

    @Test fun eightDistinctPlayablePcmMasters() {
        assertEquals(8,Demo.shelf.songs.size)
        val fingerprints = Demo.shelf.songs.map { song ->
            val file = Demo.file(temp.root,song)
            val bytes = file.readBytes()
            assertEquals("RIFF",String(bytes,0,4,Charsets.US_ASCII))
            assertEquals("WAVE",String(bytes,8,4,Charsets.US_ASCII))
            val header = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
            assertEquals(1,header.getShort(20).toInt())
            assertEquals(22050,header.getInt(24))
            assertEquals(20*22050*2,header.getInt(40))
            assertEquals(44+header.getInt(40),bytes.size)
            assertTrue((44 until 544).any {bytes[it].toInt()!=0})
            bytes.contentHashCode()
        }
        assertEquals(8,fingerprints.toSet().size)
    }
}
