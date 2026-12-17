package com.annyong.tapkeyboard

import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.ln
import kotlin.math.sqrt
import kotlin.random.Random

/**
 * Measures autocorrect on simulated typing, so changes are judged on thousands of words rather than the one Bill
 * last hit. Taps land near each key's centre with random spread (SD key widths; set env SD to try others).
 *  - wrongly changed: a word whose taps all landed on the right keys, changed anyway by autocorrect (common words,
 *    rarer words, and slang / app names / new words the dictionary may not know)
 *  - other: words where a tap strayed onto another key, read back right afterwards
 *  - typos fixed: a common word with one slip (neighbouring key, skipped letter, swapped pair, extra tap)
 * Writes a report to $TEMP/harness.txt and fails if autocorrect gets worse than the levels below.
 */
class Harness {
    private val dict = Dictionary(File("src/main/assets/dictionary.json").readText())
    private val W = 390f
    private val g = Geometry.of(W)
    private val p = TapModel().params(g)

    private fun neighbours(c: Char): List<Char> {
        val k = g.byCh[c]!!
        return ('a'..'z').filter { it != c && g.byCh[it]!!.let { o -> hypot((o.cx - k.cx) / g.px, (o.cy - k.cy) / g.py) < 1.2 } }
    }
    private fun Random.gauss(): Double = sqrt(-2 * ln(nextDouble(1e-9, 1.0))) * cos(2 * Math.PI * nextDouble())
    private fun tap(c: Char, r: Random, sd: Double): Tap {
        val k = g.byCh[c]!!
        return Tap((k.cx + r.gauss() * sd * g.px).toFloat(), (k.cy + r.gauss() * sd * g.py).toFloat(), W)
    }

    class Case(val intended: String, val taps: List<Tap>, val typed: String)

    private fun case(intended: String, taps: List<Tap>): Case? {
        val typed = taps.map { g.standardHit(it.x, it.y).ch ?: '?' }.joinToString("")
        return if (typed.all { it in 'a'..'z' }) Case(intended, taps, typed) else null
    }

    private fun after(c: Case) = Autocorrect.correction(dict, c.taps, p, c.typed, false) ?: c.typed
    private fun before(c: Case) = Autocorrect.suggest(dict, c.taps, p, 1).firstOrNull() ?: c.typed   // the old rule: always take the best

    @Test fun measure() {
        val r = Random(7)
        val sd = (System.getenv("SD") ?: "0.2").toDouble()
        val common = dict.freq.filter { it.value >= -12 && it.key.length in 2..10 && it.key.all { c -> c in 'a'..'z' } }.keys.sorted().filterIndexed { i, _ -> i % 4 == 0 }
        val rare = dict.freq.filter { it.value in -14.5..-13.0 && it.key.length in 3..10 }.keys.sorted().filterIndexed { i, _ -> i % 40 == 0 }
        val unknown = listOf("autocorrected", "autocorrecting", "zoomed", "vibing", "facetimed", "unfriended", "retweeted", "lol", "omg",
            "idk", "lmk", "btw", "tbh", "thx", "pls", "bc", "rn", "ur", "hmm", "tho", "bday", "jk", "np", "ty", "lmao", "sooo", "yesss",
            "hahaha", "hehe", "spotify", "venmo", "doordash", "uber", "netflix", "covid", "airpods", "iphone", "instagram", "youtube",
            "chipotle", "costco", "texted", "googled", "emojis", "smashburger", "earshot", "thumbprint")
        fun clean(words: List<String>) = words.mapNotNull { w -> case(w, w.map { tap(it, r, sd) }) }
        val cCommon = clean(common); val cRare = clean(rare); val cUnknown = clean(unknown)
        val typos = ArrayList<Case>()
        for (w in common.filter { it.length >= 4 }.filterIndexed { i, _ -> i % 2 == 0 }) {
            val i = r.nextInt(w.length)
            val chars = w.toMutableList()
            when (r.nextInt(4)) {
                0 -> chars[i] = neighbours(w[i]).random(r)
                1 -> chars.removeAt(i)
                2 -> { val j = minOf(i, w.length - 2); val t = chars[j]; chars[j] = chars[j + 1]; chars[j + 1] = t; if (chars.joinToString("") == w) continue }
                else -> chars.add(i, neighbours(w[i]).random(r))
            }
            case(w, chars.map { tap(it, r, sd) })?.let { typos.add(it) }
        }
        fun wrong(cs: List<Case>, f: (Case) -> String) = cs.filter { it.typed == it.intended }.let { e -> e.count { f(it) != it.intended } * 100.0 / e.size }
        fun slips(f: (Case) -> String) = (cCommon + cRare).filter { it.typed != it.intended }.let { e -> e.count { f(it) == it.intended } * 100.0 / e.size }
        fun fixed(f: (Case) -> String) = typos.count { f(it) == it.intended } * 100.0 / typos.size
        val out = StringBuilder("spread $sd key widths; ${cCommon.size} common, ${cRare.size} rarer, ${cUnknown.size} slang/new words, ${typos.size} typos\n")
        for ((name, f) in listOf<Pair<String, (Case) -> String>>("before" to ::before, "after " to ::after)) {
            out.append(String.format("%s  wrongly changed: common %4.1f%%  rarer %4.1f%%  slang/new %5.1f%%   typos fixed %4.1f%%  stray taps read right %4.1f%%\n",
                name, wrong(cCommon, f), wrong(cRare, f), wrong(cUnknown, f), fixed(f), slips(f)))
        }
        out.append("typos no longer fixed: " + typos.filter { before(it) == it.intended && after(it) != it.intended }.take(40).joinToString { "${it.intended}(${it.typed})" } + "\n")
        out.append("still changed: " + (cCommon + cRare + cUnknown).filter { it.typed == it.intended && after(it) != it.intended }.take(60).joinToString { "${it.intended}(${it.typed})->${after(it)}" } + "\n")
        File(System.getenv("TEMP") ?: System.getProperty("java.io.tmpdir"), "harness.txt").writeText(out.toString())
        if (sd == 0.2) {
            assertTrue(out.toString(), wrong(cCommon, ::after) <= 1.0)
            assertTrue(out.toString(), wrong(cUnknown, ::after) <= 3.0)
            assertTrue(out.toString(), fixed(::after) >= 83.0)
        }
    }
}
