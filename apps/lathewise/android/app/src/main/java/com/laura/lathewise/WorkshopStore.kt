package com.laura.lathewise

import android.content.Context
import android.util.AtomicFile
import androidx.compose.runtime.*
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID

fun Profile.json() = JSONObject().apply {
    put("startZ",start.z); put("startX",start.x); put("bore",bore)
    put("elements",JSONArray().apply {
        elements.forEach { e -> put(JSONObject().apply {
            put("kind",e.kind.name); put("x",e.x); put("z",e.z); put("corner",e.corner.name)
            put("size",e.size); put("radius",e.radius); put("cw",e.cw)
            put("endAt",e.endAt.name); put("degrees",e.degrees); put("cx",e.centerX); put("cz",e.centerZ); put("alternate",e.alternate)
        }) }
    })
}
fun parseProfile(json: JSONObject): Profile {
    val rows=json.getJSONArray("elements")
    return Profile(V(json.getDouble("startZ"),json.getDouble("startX")/2),(0 until rows.length()).map {
        val e=rows.getJSONObject(it)
        Element(Kind.valueOf(e.getString("kind")),e.getDouble("x"),e.getDouble("z"),Corner.valueOf(e.getString("corner")),
            e.getDouble("size"),e.getDouble("radius"),e.getBoolean("cw"),EndAt.valueOf(e.optString("endAt","TARGET")),
            e.optDouble("degrees",15.0),e.optDouble("cx",0.0),e.optDouble("cz",0.0),e.optBoolean("alternate",false))
    },json.getBoolean("bore"))
}
data class SavedJob(val id: String,val name: String,val type: String,val data: String)

class WorkshopStore(ctx: Context) {
    private val prefs=ctx.getSharedPreferences("workshop",Context.MODE_PRIVATE)
    private val file=AtomicFile(File(ctx.filesDir,"jobs.json"))
    private val values=mutableStateMapOf<String,String>().apply {
        prefs.all.forEach { (k,v) -> if(v is String) put(k,v) }
    }
    operator fun get(key: String,default: String) = values[key] ?: default
    fun set(key: String,value: String) {
        // Flush finished edits before returning so force-stop cannot lose the current drawing.
        prefs.edit().putString(key,value).commit()
        values[key]=value
    }
    var profile by mutableStateOf(runCatching { parseProfile(JSONObject(get("profile",""))) }.getOrElse { template(0) })
        private set
    fun change(p: Profile) {
        // Axial moves inherit the current diameter; faces inherit the current Z.
        // When the preceding end is automatic, resolveEnd uses the following element's fixed coordinate.
        var start: V? = p.start
        val linked = p.elements.mapIndexed { i,e ->
            val point = start
            if (point == null) e else {
                val aligned = when (e.kind) {
                    Kind.CYLINDER -> e.copy(x=point.x)
                    Kind.FACE -> e.copy(z=point.z)
                    else -> e
                }
                start = runCatching { resolveEnd(point,aligned,p.elements.getOrNull(i+1)) }.getOrNull()
                aligned
            }
        }
        val updated=p.copy(elements=linked)
        set("profile",updated.json().toString())
        profile=updated
    }
    val jobs=mutableStateListOf<SavedJob>()
    init {
        if(file.baseFile.exists() || File(file.baseFile.path+".bak").exists()) {
            val rows=JSONArray(file.readFully().toString(Charsets.UTF_8))
            repeat(rows.length()) {
                val j=rows.getJSONObject(it)
                jobs+=SavedJob(j.getString("id"),j.getString("name"),j.getString("type"),j.getString("data"))
            }
        }
    }
    private fun write(list: List<SavedJob>) {
        val rows=JSONArray()
        list.forEach { j -> rows.put(JSONObject().put("id",j.id).put("name",j.name).put("type",j.type).put("data",j.data)) }
        val stream=file.startWrite()
        try { stream.write(rows.toString().toByteArray()); file.finishWrite(stream) }
        catch (e: Exception) { file.failWrite(stream); throw e }
        jobs.clear(); jobs.addAll(list)
    }
    fun save(name: String,type: String) {
        val data=if(type=="Profile") {
            val cutting=JSONObject(values.filterKeys { it.startsWith("cut.") })
            for ((key,default) in listOf("nose" to "0.8","tip" to (if(profile.bore) "2" else "3"),"comp" to "true",
                "dialect" to "FANUC","cycle" to "Auto","controlComp" to "false")) cutting.put(key,get(key,default))
            profile.json().put("cutting",cutting).toString()
        } else JSONObject(values.filterKeys { it.startsWith("thread.") }).toString()
        write(jobs+SavedJob(UUID.randomUUID().toString(),name,type,data))
    }
    fun rename(id: String,name: String) = write(jobs.map { if(it.id==id) it.copy(name=name) else it })
    fun delete(id: String) = write(jobs.filterNot { it.id==id })
    fun load(job: SavedJob) {
        val data=JSONObject(job.data)
        if(job.type=="Profile") {
            change(parseProfile(data))
            data.optJSONObject("cutting")?.let { cutting ->
                values.keys.filter { it.startsWith("cut.") && !cutting.has(it) }.toList().forEach {
                    prefs.edit().remove(it).commit()
                    values.remove(it)
                }
                cutting.keys().forEach { k -> set(k,cutting.getString(k)) }
            }
        } else {
            val editor=prefs.edit()
            values.keys.filter { it.startsWith("thread.") }.toList().forEach { values.remove(it); editor.remove(it) }
            data.keys().forEach { k -> val v=data.getString(k); values[k]=v; editor.putString(k,v) }
            editor.commit()
        }
    }
}
