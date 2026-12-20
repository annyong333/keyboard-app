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

    // For the Progress tab (same data as the iPhone version records).
    /** Per day ("2026-12-12"): words, corrections, undos, learned. */
    val days = HashMap<String, IntArray>()
    /** Each letter's last taps, as offsets from the key centre in key widths / heights. */
    val recent = HashMap<Char, ArrayDeque<FloatArray>>()
    /** Taps learned from, per letter a-z. */
    val keyTaps = IntArray(26)
    /** Times a letter was mistyped (found when autocorrect fixed a word). */
    val keyErrors = IntArray(26)
    /** Keyboard width in dp, to draw the model at the right scale. */
    @Volatile var width = 0f
    /** What autocorrect has learned from the changes you undid or kept, by context. */
    val habits = Habits()
    /** The change log for the Progress tab, oldest first; only the last [LOG_SIZE] are kept. */
    val changes = ArrayDeque<Change>()
    private var nextChange = 1
    const val LOG_SIZE = 200
    private const val RECENT_PER_KEY = 60
    private val DAY_FIELDS = listOf("words", "corrections", "undos", "learned")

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
                o.optJSONArray("personal")?.let { a -> for (i in 0 until a.length()) a.getString(i).let { if (it !in Contractions.FRAGMENTS) personal.add(it) } }
                o.optJSONObject("kept")?.let { k -> for (w in k.keys()) kept[w] = k.getInt(w) }
                o.optJSONObject("days")?.let { ds -> for (k in ds.keys()) { val a = ds.getJSONArray(k); days[k] = IntArray(4) { a.optInt(it) } } }
                o.optJSONObject("recent")?.let { r ->
                    for (k in r.keys()) {
                        val a = r.getJSONArray(k); val q = ArrayDeque<FloatArray>()
                        for (i in 0 until a.length() / 2) q.add(floatArrayOf(a.getDouble(2 * i).toFloat(), a.getDouble(2 * i + 1).toFloat()))
                        recent[k[0]] = q
                    }
                }
                o.optJSONArray("keyTaps")?.let { a -> if (a.length() == 26) for (i in 0 until 26) keyTaps[i] = a.getInt(i) }
                o.optJSONArray("keyErrors")?.let { a -> if (a.length() == 26) for (i in 0 until 26) keyErrors[i] = a.getInt(i) }
                width = o.optDouble("width", 0.0).toFloat()
                habits.load(o.optJSONObject("habits"))
                o.optJSONArray("changes")?.let { a -> for (i in 0 until a.length()) runCatching { changes.add(Change.from(a.getJSONObject(i))) } }
                nextChange = o.optInt("nextChange", (changes.lastOrNull()?.id ?: 0) + 1)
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
    /** The keyboard's look (a [Theme] id), picked in the app's Settings. */
    val theme get() = Theme.named(settings.getString("theme", Theme.DEFAULT_ID))

    @Synchronized
    fun count(name: String, by: Int = 1) {
        stats.edit().putInt(name, stats.getInt(name, 0) + by).apply()
        val f = DAY_FIELDS.indexOf(name)
        if (f >= 0) days.getOrPut(dayKey()) { IntArray(4) }[f] += by
    }

    fun dayKey(t: Long = System.currentTimeMillis()): String =
        java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(java.util.Date(t))

    /** One tap the keyboard learned from: where it landed relative to the key, in key widths and heights. */
    @Synchronized
    fun noteTap(c: Char, dx: Float, dy: Float) {
        val i = c - 'a'
        if (i !in 0 until 26) return
        keyTaps[i]++
        val q = recent.getOrPut(c) { ArrayDeque() }
        q.add(floatArrayOf(dx, dy))
        while (q.size > RECENT_PER_KEY) q.removeFirst()
    }

    /** You fixed a tap on this letter yourself, with backspace. */
    @Synchronized
    fun noteMissed(c: Char) {
        val i = c - 'a'
        if (i in 0 until 26) { keyErrors[i]++; count("handFixes") }
    }

    /** Autocorrect fixed a word: the letters you meant but missed. */
    @Synchronized
    fun noteMistyped(typed: String, meant: String) {
        val t = typed.lowercase(); val m = meant.lowercase()
        if (t.length != m.length) return
        for (j in t.indices) if (t[j] != m[j]) { val i = m[j] - 'a'; if (i in 0 until 26) keyErrors[i]++ }
    }
    fun stat(name: String) = stats.getInt(name, 0)

    /** You kept this word (undid a correction, or tapped it in quotes): it joins your dictionary straight away. */
    @Synchronized
    fun keptWord(w: String) {
        if (!Regex("[a-z]{2,}").matches(w) || w in Contractions.FRAGMENTS || dict?.has(w) == true) return
        personal.add(w); kept.remove(w); dict?.addPersonal(w)
        changed()
    }

    /** You fixed a word from your dictionary by hand (a slip you'd kept by mistake): take it back out. */
    @Synchronized
    fun forgetWord(w: String) {
        if (!personal.remove(w)) return
        dict?.removePersonal(w)
        changed()
    }

    /** Start a change-log entry: a word autocorrect changed, you picked from the bar, or you fixed with backspace. */
    @Synchronized
    fun logChange(prev: String?, typed: String, shown: String, how: String, fixes: String = ""): Change {
        val c = Change(nextChange++, System.currentTimeMillis(), prev, typed, shown, how, fixes = fixes)
        changes.addLast(c)
        while (changes.size > LOG_SIZE) changes.removeFirst()
        changed()
        return c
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
            .put("days", JSONObject().apply { for ((k, v) in days) put(k, JSONArray(v.toList())) })
            .put("recent", JSONObject().apply {
                for ((c, q) in recent) put(c.toString(), JSONArray().apply { for (p in q) { put(p[0].toDouble()); put(p[1].toDouble()) } })
            })
            .put("keyTaps", JSONArray(keyTaps.toList()))
            .put("keyErrors", JSONArray(keyErrors.toList()))
            .put("width", width.toDouble())
            .put("habits", habits.toJson())
            .put("changes", JSONArray().apply { for (c in changes) put(c.toJson()) })
            .put("nextChange", nextChange)
        val tmp = File(file.parentFile, "brain.json.tmp")
        tmp.writeText(o.toString())
        tmp.renameTo(file)
    }

    @Synchronized
    fun resetLearning() {
        model.reset()
        stats.edit().clear().apply()
        days.clear(); recent.clear(); keyTaps.fill(0); keyErrors.fill(0)
        habits.clear(); changes.clear()
        save()
    }
}
