package com.annyong.tapkeyboard

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Everything the keyboard knows about you, shared by the keyboard and the settings screen.
 * It lives only on this phone: the app has no internet permission, so nothing you type can leave the device.
 */
object Brain {
    val model = TapModel()
    @Volatile var dict: Dictionary? = null
    private var started = false
    private lateinit var file: File
    lateinit var settings: SharedPreferences
    lateinit var stats: SharedPreferences
    /** Words you kept by undoing autocorrect, with how many times; at 2 they join your dictionary. */
    private val kept = HashMap<String, Int>()
    val personal = LinkedHashSet<String>()
    private var unsaved = 0

    @Synchronized
    fun start(ctx: Context) {
        if (started) return
        started = true
        val app = ctx.applicationContext
        settings = app.getSharedPreferences("settings", Context.MODE_PRIVATE)
        stats = app.getSharedPreferences("stats", Context.MODE_PRIVATE)
        file = File(app.filesDir, "brain.json")
        try {
            if (file.exists()) {
                val o = JSONObject(file.readText())
                model.load(o.getJSONObject("model"))
                o.optJSONArray("personal")?.let { a -> for (i in 0 until a.length()) personal.add(a.getString(i)) }
                o.optJSONObject("kept")?.let { k -> for (w in k.keys()) kept[w] = k.getInt(w) }
            }
        } catch (e: Exception) { model.reset() }
        Thread {
            val d = Dictionary(app.assets.open("dictionary.json").bufferedReader().use { it.readText() })
            for (w in personal) d.addPersonal(w)
            dict = d
        }.start()
    }

    val autocorrect get() = settings.getBoolean("autocorrect", true)
    val haptics get() = settings.getBoolean("haptics", true)

    fun count(name: String, by: Int = 1) { stats.edit().putInt(name, stats.getInt(name, 0) + by).apply() }
    fun stat(name: String) = stats.getInt(name, 0)

    /** You undid a correction to keep this word. */
    @Synchronized
    fun keptWord(w: String) {
        if (!Regex("[a-z]{2,}").matches(w) || dict?.has(w) == true) return
        val n = (kept[w] ?: 0) + 1
        kept[w] = n
        if (n >= 2) { personal.add(w); kept.remove(w); dict?.addPersonal(w) }
        changed()
    }

    @Synchronized
    fun learned(n: Int) { if (n > 0) { count("learned", n); unsaved += n; if (unsaved >= 40) save() } }

    @Synchronized
    fun changed() { unsaved++; if (unsaved >= 40) save() }

    @Synchronized
    fun save() {
        if (!started) return
        unsaved = 0
        val o = JSONObject()
            .put("v", 1)
            .put("model", model.toJson())
            .put("personal", JSONArray(personal.toList()))
            .put("kept", JSONObject(kept as Map<*, *>))
        val tmp = File(file.parentFile, "brain.json.tmp")
        tmp.writeText(o.toString())
        tmp.renameTo(file)
    }

    @Synchronized
    fun resetLearning() {
        model.reset()
        stats.edit().putInt("learned", 0).apply()
        save()
    }
}
