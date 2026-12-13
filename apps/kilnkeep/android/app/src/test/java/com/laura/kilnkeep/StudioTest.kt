package com.laura.kilnkeep

import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import java.io.*
import java.nio.file.Files
import java.util.zip.*

class StudioTest {
    @Test fun vectors() {
        val cases=JSONArray(requireNotNull(javaClass.getResourceAsStream("/studio_vectors.json")).bufferedReader().use { it.readText() })
        assertEquals(15,cases.length())
        for(n in 0 until cases.length()) {
            val row=cases.getJSONObject(n)
            val input=row.getJSONArray("input")
            fun i(k: Int)=input.getDouble(k)
            val actual=when(row.getString("op")) {
                "wet" -> listOf(Studio.wet(i(0),i(1)))
                "fired" -> listOf(Studio.fired(i(0),i(1)))
                "measured" -> listOf(Studio.measured(i(0),i(1)))
                "volume" -> listOf(Studio.volume(i(0),i(1)))
                "batch" -> {
                    val g=Studio.scale(i(0),listOf(Material("a",i(1)),Material("b",i(2)),Material("c",i(3),true)))
                    g+g.map(Studio::oz)+Studio.water(g.sum(),i(4))
                }
                "cones" -> {
                    val labels=row.getJSONArray("labels")
                    (0 until labels.length()).flatMap { Studio.cones.getValue(labels.getString(it)) }.map { it.toDouble() }
                }
                else -> error("Unknown vector")
            }
            val expected=row.getJSONArray("expected")
            assertEquals(expected.length(),actual.size)
            actual.forEachIndexed { k,x -> assertEquals("case $n",expected.getDouble(k),x,1e-7) }
        }
    }
    @Test fun portableFixture() {
        val folder=Files.createTempDirectory("fixture").toFile()
        try {
            val vault=Vault(folder)
            val rows=requireNotNull(javaClass.getResourceAsStream("/portable.zip")).use { vault.read(it,true) }
            assertEquals("青磁 / Café",rows.single().name)
            assertEquals("bisque",rows.single().photos.single().stage)
            assertEquals("b5ba04eaef68ecd0e2117b96450301fdc744117eaa21bb29bb14c66842b8cea1",rows.single().photos.single().hash)
            val json=ByteArrayOutputStream()
            vault.export(rows,json,false)
            assertTrue(vault.read(json.toByteArray().inputStream(),false).hashes().isEmpty())
        } finally { folder.deleteRecursively() }
    }
    @Test fun roundTripAndCorruption() {
        val folder=Files.createTempDirectory("vault").toFile()
        try {
            val vault=Vault(folder)
            val original="角 / Clay".toByteArray()
            val hash=vault.attach(original.inputStream())
            val piece=Record(name="青磁",photos=listOf(Photo("bisque",hash)))
            val rows=listOf(piece,blue)
            val encoded=ManifestCodec.encode(rows)
            assertEquals(rows,ManifestCodec.decode(encoded))
            val bad=JSONObject(encoded.toString(Charsets.UTF_8)).put("sha256","bad")
            assertThrows(Exception::class.java) { ManifestCodec.decode(bad.toString().toByteArray()) }
            val out=ByteArrayOutputStream()
            vault.export(rows,out,true)
            val other=Vault(File(folder,"other"))
            assertEquals(rows,other.read(out.toByteArray().inputStream(),true))
            assertArrayEquals(original,other.photo(hash).readBytes())
            for(tamper in listOf(false,true)) {
                val buffer=ByteArrayOutputStream()
                ZipOutputStream(buffer).use { z ->
                    z.putNextEntry(ZipEntry("manifest.json")); z.write(encoded); z.closeEntry()
                    if(tamper) { z.putNextEntry(ZipEntry("photos/$hash")); z.write(1); z.closeEntry() }
                }
                assertThrows(Exception::class.java) { other.read(buffer.toByteArray().inputStream(),true) }
                assertArrayEquals(original,other.photo(hash).readBytes())
            }
            assertEquals(rows,merged(rows,rows))
            val conflict=merged(rows,listOf(piece.copy(name="new")))
            assertEquals(3,conflict.size)
            assertEquals(3,conflict.map { it.id }.distinct().size)
        } finally { folder.deleteRecursively() }
    }
}
