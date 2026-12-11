package com.laura.spindle

import java.io.StringReader
import java.net.URI
import javax.xml.parsers.DocumentBuilderFactory
import org.w3c.dom.Element
import org.xml.sax.InputSource
import org.xml.sax.SAXException

data class DavEntry(val path: String, val url: URI, val directory: Boolean, val bytes: Long)

object DavListing {
    fun root(raw: String): URI {
        val text = raw.trim().let { if ("://" in it) it else "http://$it" }
        val url = URI(text.replace(" ", "%20").trimEnd('/') + "/")
        require(url.scheme in setOf("https", "http") && url.host != null && url.userInfo == null &&
            url.rawQuery == null && url.rawFragment == null && url.normalize() == url)
        require(safePath(url))
        return url
    }
    private fun safePath(url: URI): Boolean {
        val path = url.rawPath ?: return false
        return !path.contains("%2f", true) && url.path.split('/').none { it == "." || it == ".." || '\\' in it || '\u0000' in it }
    }
    fun inside(base: URI, url: URI): Boolean = url.scheme == base.scheme &&
        url.host.equals(base.host, true) && url.toURL().portOrDefault() == base.toURL().portOrDefault() &&
        url.userInfo == null && url.query == null && url.fragment == null && safePath(url) && url.path.startsWith(base.path)

    private fun java.net.URL.portOrDefault() = if (port < 0) defaultPort else port
    private fun Element.children(tag: String) = (0 until childNodes.length).mapNotNull {
        (childNodes.item(it) as? Element)?.takeIf { child -> child.namespaceURI == "DAV:" && child.localName == tag }
    }
    private fun Element.ok() = children("status").firstOrNull()?.textContent?.trim()?.split(Regex("\\s+"))?.getOrNull(1)?.startsWith("2") ?: true

    fun parse(xml: String, base: URI, request: URI): List<DavEntry> {
        require(!xml.contains("<!DOCTYPE", ignoreCase = true))
        val factory = DocumentBuilderFactory.newInstance().apply { isNamespaceAware = true }
        val builder = factory.newDocumentBuilder()
        builder.setEntityResolver { _, _ -> throw SAXException("External entity") }
        val doc = builder.parse(InputSource(StringReader(xml))).documentElement
        require(doc.namespaceURI == "DAV:" && doc.localName == "multistatus")
        return doc.children("response").mapNotNull { response ->
            if (!response.ok()) return@mapNotNull null
            val href = response.children("href").firstOrNull()?.textContent?.trim() ?: return@mapNotNull null
            val url = runCatching { request.resolve(href.replace(" ", "%20")) }.getOrNull() ?: return@mapNotNull null
            if (!inside(base, url)) return@mapNotNull null
            val path = url.path.trimEnd('/')
            if (path.substringBeforeLast('/', "") != request.path.trimEnd('/')) return@mapNotNull null
            val name = path.substringAfterLast('/')
            if (name.isEmpty() || name.startsWith('.') || name.startsWith('@') || name == "#recycle") return@mapNotNull null
            val props = response.children("propstat").filter { it.ok() }.flatMap { it.children("prop") }
            if (props.isEmpty()) return@mapNotNull null
            val folder = props.any { it.children("resourcetype").any { type -> type.children("collection").isNotEmpty() } }
            val bytes = props.flatMap { it.children("getcontentlength") }.firstOrNull()?.textContent?.trim()?.toLongOrNull() ?: -1L
            DavEntry(path.removePrefix(base.path), if (folder) URI(url.toASCIIString().trimEnd('/') + "/") else url, folder, bytes)
        }.distinctBy { it.path }
    }
}
