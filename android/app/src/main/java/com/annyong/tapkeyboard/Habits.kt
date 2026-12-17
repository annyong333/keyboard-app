package com.annyong.tapkeyboard

import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.max
import kotlin.math.pow

/**
 * What autocorrect has learned from your reactions to its changes. Each change ("bold" → "hold") keeps a tally of
 * times you undid it and times you kept it, once overall and once for the word before it ("in bold" vs "on hold").
 * Undos in the same context count most. Tallies fade (half-life [HALF_LIFE_DAYS] days), so old reactions matter less.
 * Weighed evidence, not a ban: one undo elsewhere makes the change a bit harder; repeated undos, especially after the
 * same word, stop it; keeping it pushes back the other way. Same rules on iPhone (Habits.swift).
 */
class Habits {
    class Tally(var undone: Double = 0.0, var kept: Double = 0.0, var day: Int = 0)

    val tallies = HashMap<String, Tally>()

    companion object {
        const val HALF_LIFE_DAYS = 60.0
        /** Score points (log-likelihood) of extra margin per unit of evidence against a change. */
        const val POINTS = 2.5
        private const val MAX_ENTRIES = 2000

        fun today(t: Long = System.currentTimeMillis()): Int = (t / 86_400_000L).toInt()
        private fun global(typed: String, fix: String) = "$typed>$fix"
        private fun inContext(prev: String?, typed: String, fix: String) = "${prev ?: "^"}|$typed>$fix"
    }

    private fun faded(t: Tally, today: Int): Tally {
        val f = 0.5.pow(max(0, today - t.day) / HALF_LIFE_DAYS)
        return Tally(t.undone * f, t.kept * f, today)
    }

    private fun add(key: String, today: Int, undone: Double, kept: Double) {
        val t = tallies[key]?.let { faded(it, today) } ?: Tally(day = today)
        t.undone += undone; t.kept += kept
        tallies[key] = t
        if (tallies.size > MAX_ENTRIES) {
            // Forget the weakest half.
            val keep = tallies.entries.sortedByDescending { faded(it.value, today).let { f -> f.undone + f.kept } }.take(MAX_ENTRIES / 2)
            tallies.clear(); for (e in keep) tallies[e.key] = e.value
        }
    }

    /** You undid autocorrect changing [typed] to [fix] after the word [prev] (null at the start of a sentence). */
    fun undone(prev: String?, typed: String, fix: String, today: Int = today()) {
        add(global(typed, fix), today, 1.0, 0.0); add(inContext(prev, typed, fix), today, 1.0, 0.0)
    }

    /** You kept autocorrect's change of [typed] to [fix]. */
    fun kept(prev: String?, typed: String, fix: String, today: Int = today()) {
        add(global(typed, fix), today, 0.0, 1.0); add(inContext(prev, typed, fix), today, 0.0, 1.0)
    }

    /** How strongly your past reactions argue against changing [typed] to [fix] here: 0 = no objection. */
    fun evidence(prev: String?, typed: String, fix: String, today: Int = today()): Double {
        val g = tallies[global(typed, fix)]?.let { faded(it, today) }
        val c = tallies[inContext(prev, typed, fix)]?.let { faded(it, today) }
        val here = c?.let { max(0.0, it.undone - it.kept) } ?: 0.0
        val overall = g?.let { max(0.0, it.undone - 0.5 * it.kept) } ?: 0.0
        return 2 * here + overall
    }

    /** Extra score margin autocorrect needs before making this change. */
    fun penalty(prev: String?, typed: String, fix: String): Double =
        evidence(prev, typed, fix).let { if (it < 0.25) 0.0 else POINTS * it }   // long-faded reactions no longer count

    fun clear() = tallies.clear()

    fun toJson(): JSONObject = JSONObject().apply {
        for ((k, t) in tallies) put(k, JSONArray(listOf(t.undone, t.kept, t.day)))
    }

    fun load(o: JSONObject?) {
        tallies.clear()
        if (o == null) return
        for (k in o.keys()) { val a = o.getJSONArray(k); tallies[k] = Tally(a.getDouble(0), a.getDouble(1), a.getInt(2)) }
    }
}

/** One entry in the change log shown on the Progress tab: what you typed, what it became, and what was learned. */
class Change(
    val id: Int, val time: Long, val prev: String?, val typed: String, var shown: String,
    /** "autocorrect", "suggestion" (you picked it from the bar) or "you" (you fixed it with backspace). */
    val how: String,
    var undone: Boolean = false,
    var learned: Int = 0,
    /** Letters you fixed by hand, like "f→g". */
    var fixes: String = "",
    var note: String = "",
) {
    fun toJson(): JSONObject = JSONObject().put("id", id).put("time", time).put("prev", prev ?: "").put("typed", typed)
        .put("shown", shown).put("how", how).put("undone", undone).put("learned", learned).put("fixes", fixes).put("note", note)

    companion object {
        fun from(o: JSONObject) = Change(o.getInt("id"), o.getLong("time"), o.optString("prev").ifEmpty { null }, o.getString("typed"),
            o.getString("shown"), o.getString("how"), o.optBoolean("undone"), o.optInt("learned"), o.optString("fixes"), o.optString("note"))
    }
}
