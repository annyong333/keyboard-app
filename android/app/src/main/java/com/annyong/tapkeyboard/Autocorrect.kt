package com.annyong.tapkeyboard

import org.json.JSONObject
import kotlin.math.PI
import kotlin.math.hypot
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.pow
import kotlin.math.sqrt

/** One tap, in dp, on a keyboard [w] dp wide. */
class Tap(val x: Float, val y: Float, val w: Float)

/** About 38,600 everyday English words with how common each is (a log share of all words). */
class Dictionary(json: String) {
    val freq = HashMap<String, Double>(50_000)
    val byLen = HashMap<Int, ArrayList<String>>()

    init {
        val o = JSONObject(json)
        for (k in o.keys()) {
            val lp = k.toDouble()
            for (word in o.getString(k).split(" ")) if (word.isNotEmpty()) {
                freq[word] = lp; byLen.getOrPut(word.length) { ArrayList() }.add(word)
            }
        }
        for ((w, lp) in Contractions.FREQUENCY + Slang.FREQUENCY) if ((freq[w] ?: Double.NEGATIVE_INFINITY) < lp) {   // apostrophe words, slang
            if (!freq.containsKey(w)) byLen.getOrPut(w.length) { ArrayList() }.add(w)
            freq[w] = lp
        }
        for (list in byLen.values) list.sortByDescending { freq[it] }   // common words first
    }

    fun has(w: String) = freq.containsKey(w)

    private val added = HashSet<String>()

    /** Words you've chosen to keep: autocorrect leaves them alone and can suggest them. One that looks like a slip
     *  kept by mistake ("housbehold") is left alone too, but never suggested or used as a fix. */
    @Synchronized
    fun addPersonal(w: String) {
        if (has(w)) return
        val slip = looksLikeSlip(w)
        freq[w] = -8.0; added.add(w)
        if (!slip) byLen.getOrPut(w.length) { ArrayList() }.add(0, w)
    }

    /** A long word one letter away (wrong, missing, extra or swapped) from a real dictionary word. Short words are
     *  let off, since real names often look like that ("mathys" and "maths"). Same rule on iPhone. */
    @Synchronized
    fun looksLikeSlip(w: String): Boolean {
        if (w.length < 8 || Autocorrect.isInflected(w, this)) return false
        fun real(s: String) = freq.containsKey(s) && s !in added
        for (i in 0..w.length) {
            val a = w.substring(0, i); val b = w.substring(i)
            if (b.isNotEmpty() && real(a + b.drop(1))) return true
            if (b.length > 1 && real(a + b[1] + b[0] + b.drop(2))) return true
            for (c in 'a'..'z') if (real(a + c + b) || (b.isNotEmpty() && real(a + c + b.drop(1)))) return true
        }
        return false
    }

    /** Takes back a word added with [addPersonal] (never a real dictionary word). */
    @Synchronized
    fun removePersonal(w: String) {
        if (freq[w] != -8.0) return
        freq.remove(w); added.remove(w); byLen[w.length]?.remove(w)
    }
}

/**
 * When you finish a word, every dictionary word of a similar length is scored by how well your taps fit its letters
 * (using the same key zones as the keyboard) plus how common the word is. Skipped letters, stray extra taps and two
 * swapped letters are allowed, each at a cost. A straight port of the web lab's noisy-channel autocorrect.
 */
object Autocorrect {
    /** The word being started is glued to the text before it ("1" then "st"), so it's only part of a word:
     *  autocorrect leaves it alone, or "1st" would become "1sit". */
    fun continuesWord(before: CharSequence?): Boolean {
        if (before.isNullOrEmpty()) return false
        val c = before.last()
        // After an apostrophe that follows a letter ("I'" then "ll") it's the end of a contraction, so it counts too.
        if (c == '\'' || c == '’') return before.getOrNull(before.length - 2)?.isLetterOrDigit() == true
        // Glued to a letter, number or the inside of an address or tag: "1st", "gmail.com", "@sam", "#tbt", "and/or".
        return c.isLetterOrDigit() || c in "@._/#\\"
    }

    /** How much better (log-probability) another word must fit than a dictionary word you typed exactly before
     *  autocorrect swaps it. Measured with Harness.kt: cuts the real words wrongly swapped ("bold" → "hold") by
     *  more than half and costs no typo fixes. Same value on iPhone. */
    const val DICT_MARGIN = 3.0
    /** For a word the dictionary doesn't know: leave it when even the best fix fits the taps far worse than the
     *  word as typed ("smashburger" isn't a mistyped "hamburger"). Harness.kt: costs no typo fixes worth having. */
    const val UNKNOWN_MARGIN = -8.0

    private val REPEAT = Regex("(.)\\1\\1$")
    private val LAUGH = Regex("^(?:ha|he|ah|lo)+[hl]?$")

    /** A last letter held for effect ("sooo", "yesss", "nooo"), or laughter ("hahaha", "hehe"). Left as typed. */
    fun isStretched(w: String) = REPEAT.containsMatchIn(w) || (w.length >= 4 && LAUGH.matches(w))

    /** Missing space: a word the dictionary doesn't know that is two common words run together ("inthe"). Each part
     *  must be at least this common, and the pair together this common; the split also costs this much against
     *  a one-word fix, since a missed space is rarer than a missed key. Same values on iPhone. */
    const val SPLIT_PART = -9.0
    const val SPLIT_PAIR = -13.0
    const val SPLIT_COST = 3.0
    /** A fix that makes a common pair with the word before ("new tear" → "new year", see Contractions.PAIRS) gets
     *  this much extra. A real word still needs the usual margin, so only a tap near the other key tips it. */
    const val PAIR_BONUS = 4.0

    /** Extra score for a candidate after [prev]: [PAIR_BONUS] when they're a common pair. */
    fun pairBonus(prev: String?): (String) -> Double = { w -> if (prev != null && Contractions.PAIRS[prev]?.contains(w) == true) PAIR_BONUS else 0.0 }

    /** Best way to read [w] as two words ("inthe" → "in" and "the") with their combined score, or null. One-letter
     *  parts are only "a" and "i". */
    fun split(dict: Dictionary, w: String): Pair<Pair<String, String>, Double>? = synchronized(dict) {
        var best: Pair<Pair<String, String>, Double>? = null
        for (i in 1 until w.length) {
            val a = w.substring(0, i)
            val b = w.substring(i)
            if ((a.length == 1 && a != "a" && a != "i") || (b.length == 1 && b != "a" && b != "i")) continue
            val fa = dict.freq[a] ?: continue
            val fb = dict.freq[b] ?: continue
            if (fa < SPLIT_PART || fb < SPLIT_PART || fa + fb < SPLIT_PAIR) continue
            if (best == null || fa + fb > best.second) best = (a to b) to (fa + fb)
        }
        best
    }

    /** Space hit instead of a letter on the bottom row: the keys just above the space bar. */
    private const val ABOVE_SPACE = "cvbnm"
    /** A joined word must be at least this common ("and", not some rare word that happens to fit). */
    const val JOIN_MIN = -9.0

    /** A word you typed as a lone letter or a non-word is a real word on its own (one letter: only "a" and "i"). */
    fun isWord(dict: Dictionary, w: String) = if (w.length == 1) w == "a" || w == "i" else dict.has(w)

    /** Space tapped for the letter above it: the two pieces either side ("a" and "d") with c, v, b, n or m between them
     *  make a common word ("and"). Only when at least one piece isn't a word by itself. Null if none. */
    fun join(dict: Dictionary, a: String, b: String): String? {
        if (a.isEmpty() || b.isEmpty() || (isWord(dict, a) && isWord(dict, b))) return null
        return synchronized(dict) {
            ABOVE_SPACE.map { a + it + b }.filter { (dict.freq[it] ?: -99.0) >= JOIN_MIN }.maxByOrNull { dict.freq[it]!! }
        }
    }

    /**
     * What autocorrect turns a finished word into (a lowercase dictionary word, or two of them with a space when you
     * missed one: "in the"), or null to leave it as typed.
     * The one place this is decided: the keyboard and its suggestion bar both ask here. [typed] is as shown
     * (with capitals); [byHand] means you pressed shift for its first letter yourself, so it's likely a name.
     * [bonus] gives extra score to a candidate for the word before it ([pairBonus]); [penalty] gives, for a candidate
     * fix, extra margin learned from your undos. Both zero by default.
     */
    fun correction(dict: Dictionary, taps: List<Tap>, p: Params, typed: String, byHand: Boolean,
                   bonus: (String) -> Double = { 0.0 }, penalty: (String) -> Double = { 0.0 }): String? {
        val w = typed.lowercase()
        if (w.length < 2 || taps.size != w.length || !w.all { it in 'a'..'z' }) return null   // "d" isn't a mistyped "do"
        val capped = byHand && typed[0].isUpperCase()          // "Zoe", "OK": capitalised on purpose
        if (isStretched(w) || isInflected(w, dict)) return null
        val known = dict.has(w)
        // A few candidates, so a common pair with the word before can lift one that fits a little worse to the top.
        val best = scored(dict, taps, p, 4).map { it.first to it.second + bonus(it.first) }.maxByOrNull { it.second }
        // Two words run together, read exactly as typed: wins when it scores at least as well as any one-word fix.
        val sp = if (!known && !capped) split(dict, w) else null
        if (sp != null && (best == null || fitWord(tapTable(taps, p), w) + sp.second - SPLIT_COST >= best.second))
            return "${sp.first.first} ${sp.first.second}"
        if (best == null || best.first == w) return null
        if (capped && best.first !in Contractions.CAPITALIZED) return null   // ...unless the fix is too ("Saturdat")
        // A real word you typed exactly is kept unless another fits clearly better; an unknown word unless the fix
        // fits at least passably ("smashburger" stays). Once you've undone this change (see Habits), the fix must
        // beat what you typed by the [penalty]'s margin.
        val pen = penalty(best.first)
        val margin = if (pen > 0) (if (known) DICT_MARGIN else 0.0) + pen else if (known) DICT_MARGIN else UNKNOWN_MARGIN
        if (best.second - (literal(dict, taps, p, w) + bonus(w)) < margin) return null
        return best.first
    }

    /** Endings that turn a word into another real word ("autocorrect" → "autocorrected"). */
    private val ENDINGS = listOf("s", "es", "d", "ed", "ing", "er", "ers", "ly")

    /** A word the dictionary doesn't have, but that is one it does have (or one you've kept) plus a common ending:
     *  it's a real word, so autocorrect leaves it alone rather than cutting it back to the shorter word. */
    fun isInflected(word: String, dict: Dictionary): Boolean {
        val w = word.lowercase()
        if (w.length < 5 || !w.all { it in 'a'..'z' } || dict.has(w)) return false
        // Only spellings English actually uses, so typos like "pading", "mathes" or "tickking" still get fixed.
        for (e in ENDINGS) {
            if (!w.endsWith(e)) continue
            val stem = w.dropLast(e.length)
            val ok = when (e) {
                "s" -> !stem.endsWith("s") && dict.has(stem)                                       // "emojis"
                "es" -> (ES_AFTER.containsMatchIn(stem) && dict.has(stem)) ||                         // "matches"
                    (stem.endsWith("i") && dict.has(stem.dropLast(1) + "y"))                         // "tries"
                "d" -> stem.endsWith("e") && dict.has(stem)                                         // "facetimed"
                "ly" -> dict.has(stem)
                else -> (dict.has(stem) && !doubles(stem)) ||                                       // "zoomed", not "pading"
                    (e != "ed" && dict.has(stem + "e")) ||                                          // "vibing"
                    (stem.length >= 3 && stem.last() == stem[stem.length - 2] && doubles(stem.dropLast(1)) && dict.has(stem.dropLast(1))) ||   // "stopped"
                    (e != "ing" && stem.endsWith("i") && dict.has(stem.dropLast(1) + "y"))           // "tried"
            }
            if (ok) return true
        }
        return false
    }

    private val ES_AFTER = Regex("(s|x|z|ch|sh|[^aeiou]o)$")
    private val VOWEL_RUN = Regex("[aeiou]+")

    /** One syllable ending consonant-vowel-consonant ("pad", "stop"): English doubles its last letter before -ed/-ing/-er. */
    private fun doubles(s: String): Boolean {
        if (s.length < 3) return false
        val a = s[s.length - 3]; val b = s[s.length - 2]; val c = s.last()
        return VOWEL_RUN.findAll(s).count() == 1 && a !in "aeiou" && b in "aeiou" && c !in "aeiouwxy"
    }

    private val SKIP = ln(0.01); private val EXTRA = ln(0.01); private val SWAP = ln(0.01)
    private const val FREQ = 1.0
    private const val MAX_EDIT = 2
    private const val LETTERS = "abcdefghijklmnopqrstuvwxyz"

    /** Log-density of each tap under each letter's zone (taps x 26), plus column 26: a tap landing anywhere at random. */
    fun tapTable(taps: List<Tap>, p: Params): Array<DoubleArray> = Array(taps.size) { i ->
        val t = taps[i]; val g = Geometry.of(t.w); val row = DoubleArray(27)
        for (c in 0 until 26) {
            val q = p.z[c]; val o = Geometry.offsetTo(g.byCh[LETTERS[c]]!!, t.x, t.y)
            row[c] = -((o[0] - q.mx).pow(2) / (2 * q.vx) + (o[1] - q.my).pow(2) / (2 * q.vy)) - ln(2 * PI * sqrt(q.vx * q.vy))
        }
        row[26] = -ln((g.W * g.height).toDouble())
        row
    }

    private var buf = DoubleArray(0)

    fun fitWord(T: Array<DoubleArray>, word: String): Double {
        val n = T.size; val m = word.length; val M = m + 1
        if (buf.size < (n + 1) * M) buf = DoubleArray((n + 1) * M * 2)
        val D = buf
        val cc = IntArray(m) { word[it] - 'a' }
        for (i in 0..n) for (j in 0..m) {
            if (i == 0 && j == 0) { D[0] = 0.0; continue }
            var v = Double.NEGATIVE_INFINITY
            if (i > 0 && j > 0) v = D[(i - 1) * M + j - 1] + T[i - 1][cc[j - 1]]
            if (j > 0) v = max(v, D[i * M + j - 1] + SKIP)
            if (i > 0) v = max(v, D[(i - 1) * M + j] + EXTRA + T[i - 1][26])
            if (i > 1 && j > 1) v = max(v, D[(i - 2) * M + j - 2] + T[i - 2][cc[j - 1]] + T[i - 1][cc[j - 2]] + SWAP)
            D[i * M + j] = v
        }
        return D[n * M + m]
    }

    /** Best few dictionary words for a run of taps, best first. */
    @Synchronized
    fun suggest(dict: Dictionary, taps: List<Tap>, p: Params, k: Int = 3): List<String> = scored(dict, taps, p, k).map { it.first }

    /** Score of the word exactly as typed: how well the taps fit its letters, plus how common it is. */
    @Synchronized
    fun literal(dict: Dictionary, taps: List<Tap>, p: Params, typed: String): Double =
        fitWord(tapTable(taps, p), typed) + (synchronized(dict) { dict.freq[typed] } ?: -16.0)

    /** Best few dictionary words for a run of taps with their scores, best first. */
    @Synchronized
    fun scored(dict: Dictionary, taps: List<Tap>, p: Params, k: Int = 3): List<Pair<String, Double>> {
        if (taps.isEmpty()) return emptyList()
        val T = tapTable(taps, p)
        val n = taps.size
        val out = ArrayList<Pair<String, Double>>()
        // No word can fit better than every tap landing on its best letter: once even that plus a word's
        // frequency can't beat the k-th best so far, rarer words of that length are skipped.
        var best = 0.0
        for (row in T) { var m = EXTRA + row[26]; for (c in 0 until 26) if (row[c] > m) m = row[c]; best += m }
        synchronized(dict) {
            for (len in max(1, n - MAX_EDIT)..(n + MAX_EDIT)) {
                for (w in dict.byLen[len] ?: continue) {
                    val fr = FREQ * dict.freq[w]!!
                    if (out.size >= k && best + fr < out.last().second) break
                    val s = fitWord(T, w) + fr
                    if (out.size < k || s > out.last().second) {
                        out.add(w to s); out.sortByDescending { it.second }
                        if (out.size > k) out.removeAt(out.size - 1)
                    }
                }
            }
        }
        return out
    }

    // ---------- lining up a finished word's taps with its letters (for learning) ----------
    private val SKIP_COST = doubleArrayOf(0.0, 4.0, 9.0, 15.0)
    private const val EXTRA_COST = 7.0

    private fun fitCost(g: Geometry, ch: Char, t: Tap): Double {
        val o = Geometry.offsetTo(g.byCh[ch]!!, t.x, t.y)
        val sx = 0.5 * g.px; val sy = 0.55 * g.py
        return 0.5 * ((o[0] / sx).pow(2) + (o[1] / sy).pow(2))
    }

    /** For each tap, the index of the letter in [word] it was aimed at, or -1 for a stray tap. Uses plain key positions. */
    fun align(word: String, taps: List<Tap>): IntArray {
        val L = word.length; val n = taps.size
        var dp = DoubleArray(L + 1) { Double.POSITIVE_INFINITY }; dp[0] = 0.0
        val backFrom = Array(n) { IntArray(L + 1) { -1 } }; val backQ = Array(n) { IntArray(L + 1) { -1 } }
        for (i in 0 until n) {
            val t = taps[i]; val g = Geometry.of(t.w)
            val nd = DoubleArray(L + 1) { Double.POSITIVE_INFINITY }
            for (pp in 0..L) {
                val c0 = dp[pp]; if (c0 == Double.POSITIVE_INFINITY) continue
                if (c0 + EXTRA_COST < nd[pp]) { nd[pp] = c0 + EXTRA_COST; backFrom[i][pp] = pp; backQ[i][pp] = -1 }
                for (s in SKIP_COST.indices) {
                    val q = pp + s; if (q >= L) break
                    val c = c0 + SKIP_COST[s] + fitCost(g, word[q], t)
                    if (c < nd[q + 1]) { nd[q + 1] = c; backFrom[i][q + 1] = pp; backQ[i][q + 1] = q }
                }
            }
            dp = nd
        }
        var cur = 0; var bc = Double.POSITIVE_INFINITY
        for (pp in 0..L) if (dp[pp] < bc) { bc = dp[pp]; cur = pp }
        val pos = IntArray(n)
        for (i in n - 1 downTo 0) { pos[i] = backQ[i][cur]; cur = backFrom[i][cur] }
        return pos
    }

    /** True when a tap is clearly aimed somewhere else (more than ~2 keys away): such taps teach nothing. */
    fun far(t: Tap, ch: Char): Boolean {
        val g = Geometry.of(t.w); val o = Geometry.offsetTo(g.byCh[ch]!!, t.x, t.y)
        return hypot(o[0] / g.px, o[1] / g.py) > 2.2
    }
}
