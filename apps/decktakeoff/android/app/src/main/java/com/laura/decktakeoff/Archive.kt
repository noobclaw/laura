package com.laura.decktakeoff

import org.json.JSONArray
import org.json.JSONObject

fun encodeRevision(rev:DeckRevision):JSONObject {
    rev.verify(rev.lines)
    return JSONObject().put("name",rev.name).put("number",rev.number)
        .put("supplier",rev.deck.supplier).put("metric",rev.deck.metric)
        .put("inputs",JSONObject(rev.deck.inputs))
        .put("lines",JSONArray(rev.lines.map {
            JSONObject().put("key",it.key).put("qty",it.qty).put("cents",it.cents).put("spec",it.spec)
        }))
}

fun decodeRevision(data:JSONObject):DeckRevision {
    val fields=data.getJSONObject("inputs")
    val deck=Deck(defaults.mapValues { fields.getInt(it.key) },data.getString("supplier"),data.getBoolean("metric"))
    val lines=data.getJSONArray("lines")
    val rev=DeckRevision(data.getString("name"),data.getInt("number"),deck,List(lines.length()) {
        val row=lines.getJSONObject(it)
        Line(row.getString("key"),row.getInt("qty"),row.getInt("cents"),row.getString("spec"))
    })
    rev.verify(rev.lines)
    return rev
}
