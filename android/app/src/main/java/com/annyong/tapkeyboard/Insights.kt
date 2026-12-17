package com.annyong.tapkeyboard

import java.text.SimpleDateFormat
import java.util.Locale
import kotlin.math.sqrt

/** Turns what the keyboard has recorded into things worth showing (a port of the iPhone app's Insights.swift). */
object Insights {
    val words get() = Brain.stat("words")
    val learned get() = Brain.stat("learned")
    val corrections get() = Brain.stat("corrections")
    val undos get() = Brain.stat("undos")
    val personal: List<String> get() = synchronized(Brain) { Brain.personal.toList() }

    class Day(val key: String, val date: Long, val words: Int, val clean: Double, val learned: Int)

    /** The change log, newest first. */
    val changes: List<Change> get() = synchronized(Brain) { Brain.changes.reversed() }

    /** A log entry in words: "becuse → Because" and "Autocorrect, after “so” · 3:41 PM · learned 6 taps". */
    fun describe(c: Change): Pair<String, String> {
        val title = (if (c.typed == c.shown) c.shown else "${c.typed} → ${c.shown}") + if (c.undone) "  (undone)" else ""
        val who = when (c.how) { "autocorrect" -> "Autocorrect"; "suggestion" -> "You picked it from the suggestions"; else -> "You fixed it" }
        val parts = mutableListOf(who + (c.prev?.let { " after “$it”" } ?: ""), SimpleDateFormat("MMM d, h:mm a", Locale.US).format(c.time))
        if (c.fixes.isNotEmpty()) parts.add("letters fixed: ${c.fixes}")
        if (c.learned > 0) parts.add("learned ${c.learned} tap${if (c.learned == 1) "" else "s"}")
        return title to (parts.joinToString(" · ") + if (c.note.isNotEmpty()) "\n${c.note}" else "")
    }

    /** Per day: share of words typed right first time (no correction needed), for days with at least 5 words. */
    val days: List<Day>
        get() {
            val f = SimpleDateFormat("yyyy-MM-dd", Locale.US)
            val snapshot = synchronized(Brain) { Brain.days.mapValues { it.value.clone() } }
            return snapshot.mapNotNull { (k, d) ->
                val (w, c, u, l) = d.toList()
                val date = runCatching { f.parse(k)?.time }.getOrNull()
                if (w < 5 || date == null) null
                else Day(k, date, w, 1 - maxOf(0, c - u).toDouble() / w, l)
            }.sortedBy { it.date }
        }

    /** Words typed right first time, all time. */
    val cleanRate: Double? get() = if (words >= 5) 1 - maxOf(0, corrections - undos).toDouble() / words else null
    /** Of autocorrect's changes, the share you kept. */
    val autocorrectKept: Double? get() = if (corrections >= 3) 1 - undos.toDouble() / corrections else null

    /** Keyboard width the keyboard last ran at (to draw the model at the right size). */
    val width: Float get() = if (Brain.width > 0) Brain.width else 390f

    class KeyInfo(val c: Char, val taps: Int, val errors: Int, val dx: Double, val dy: Double) {
        val errorRate get() = if (taps > 0) errors.toDouble() / taps else 0.0
        val drift get() = sqrt(dx * dx + dy * dy)

        /** "a little low and to the right", or null when it's spot on. */
        val driftWords: String?
            get() {
                val parts = ArrayList<String>()
                if (dy > 0.12) parts.add("low") else if (dy < -0.12) parts.add("high")
                if (dx > 0.12) parts.add("to the right") else if (dx < -0.12) parts.add("to the left")
                if (parts.isEmpty()) return null
                return (if (drift > 0.3) "" else "a little ") + parts.joinToString(" and ")
            }
    }

    /** Every letter: how often it's tapped, how often missed, and where the keyboard has learned you actually hit it. */
    val keys: List<KeyInfo>
        get() {
            val g = Geometry.of(width)
            val p = synchronized(Brain) { Brain.model.params(g) }
            return ('a'..'z').map { c ->
                val z = p.z[TapModel.ALPHA.indexOf(c)]
                KeyInfo(c, Brain.keyTaps[c - 'a'], Brain.keyErrors[c - 'a'], z.mx / g.px, z.my / g.py)
            }
        }

    /** Keys you miss most (at least 15 taps), worst first. */
    fun problemKeys(keys: List<KeyInfo> = this.keys) =
        keys.filter { it.taps >= 15 && it.errors > 0 }.sortedByDescending { it.errorRate }.take(5)

    /** Keys whose learned spot has moved noticeably from the printed key, most moved first. */
    fun adjusted(keys: List<KeyInfo> = this.keys) =
        keys.filter { it.taps >= 5 && it.driftWords != null }.sortedByDescending { it.drift }

    /** Recent taps for a letter (offsets in key widths / heights). */
    fun recent(c: Char): List<FloatArray> = synchronized(Brain) { Brain.recent[c]?.toList() ?: emptyList() }
}
