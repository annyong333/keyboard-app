package com.annyong.tapkeyboard

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class AutocorrectTest {
    private val dict = Dictionary(File("src/main/assets/dictionary.json").readText())
    private val W = 390f
    private val g = Geometry.of(W)
    private val p = TapModel().params(g)

    /** Taps landing on the centres of the keys for [s]. */
    private fun taps(s: String) = s.map { val k = g.byCh[it]!!; Tap(k.cx, k.cy, W) }

    @Test fun dictionaryLoads() { assertTrue(dict.freq.size > 30_000); assertTrue(dict.has("the")) }

    @Test fun fixesANeighbourKeySlip() { assertEquals("the", Autocorrect.suggest(dict, taps("thw"), p, 1)[0]) }

    @Test fun leavesACorrectWordAlone() {
        for (w in listOf("hello", "people", "because", "friend")) assertEquals(w, Autocorrect.suggest(dict, taps(w), p, 1)[0])
    }

    @Test fun fixesASkippedLetter() { assertEquals("because", Autocorrect.suggest(dict, taps("becuse"), p, 1)[0]) }

    @Test fun keyCentresReadAsThatKey() {
        for (k in g.keys) assertEquals(k.id, g.standardHit(k.cx, k.cy).id)
        for (c in "abcdefghijklmnopqrstuvwxyz") { val k = g.byCh[c]!!; assertEquals(c, TapModel.decode(g, p, k.cx, k.cy, ' ').ch) }
    }

    @Test fun alignHandlesAStrayTap() {
        val t = taps("thxe")
        val pos = Autocorrect.align("the", t)
        assertEquals(listOf(0, 1, -1, 2), pos.toList())
    }

    @Test fun learningShiftsTheZone() {
        val m = TapModel()
        val k = g.byCh['f']!!
        repeat(30) { m.learn(TapModel.ALPHA.indexOf('f'), 0.0, 8.0, m.params(g)) }
        assertTrue(m.params(g).z[TapModel.ALPHA.indexOf('f')].my > 6.0)
        // a tap low on f, which a plain keyboard reads as the c below it, is now read as f
        assertEquals('c', TapModel.decode(g, p, k.cx, k.cy + 30f, ' ').ch)
        assertEquals('f', TapModel.decode(g, m.params(g), k.cx, k.cy + 30f, ' ').ch)
    }

    @Test fun modelSurvivesSaving() {
        val m = TapModel(); m.learn(3, 1.0, 2.0, m.params(g))
        val m2 = TapModel(); m2.load(org.json.JSONObject(m.toJson().toString()))
        assertEquals(m.sx[3], m2.sx[3], 1e-9); assertEquals(m.gw, m2.gw, 1e-9)
    }

    // Apostrophe words (Bill's first real-phone test: "im" became "in", and "its" never became "it's").
    @Test fun wordGluedToANumberIsLeftAlone() {
        assertTrue(Autocorrect.continuesWord("1"))
        assertTrue(Autocorrect.continuesWord("autocorr"))
        assertFalse(Autocorrect.continuesWord("I think "))
        assertFalse(Autocorrect.continuesWord(""))
        assertFalse(Autocorrect.continuesWord(null))
    }

    // Bill: "K ill be in and out" stayed "ill"; typing "I'll" gave "I'all"; "autocorrected" became "autocorrect".
    @Test fun illAndIdAreUsuallyContractions() {
        assertEquals("I'll", Contractions.spell("ill", "k"))
        assertEquals("I'll", Contractions.spell("ill", null))
        assertEquals("ill", Contractions.spell("ill", "feeling"))
        assertEquals("I'll", Contractions.alternative("ill", "feeling"))
        assertEquals("id", Contractions.spell("id", "your"))
        assertEquals("I'd", Contractions.spell("id", "so"))
    }

    // Bill: "february" and "tuesday" weren't capitalised.
    @Test fun daysAndMonthsAreCapitalised() {
        assertEquals("Tuesday", Contractions.spell("tuesday", "on"))
        assertEquals("February", Contractions.spell("february", "in"))
        assertEquals("TV", Contractions.spell("tv", "the"))
        assertEquals("may", Contractions.spell("may", "it"))          // "it may rain"
        assertEquals("May", Contractions.spell("may", "in"))
        assertEquals("march", Contractions.spell("march", "we"))
        assertEquals("March", Contractions.spell("march", "next"))
    }

    // Bill: "helen and russell ... netflix house with caroline and sophie" all stayed lowercase.
    @Test fun namesAndBrandsAreCapitalised() {
        for ((w, s) in listOf("helen" to "Helen", "russell" to "Russell", "caroline" to "Caroline", "sophie" to "Sophie",
            "netflix" to "Netflix", "iphone" to "iPhone")) assertEquals(s, Contractions.spell(w, "and"))
        for (w in listOf("will", "grace", "bill", "rose", "mark", "hope")) assertEquals(w, Contractions.spell(w, "and"))
        assertTrue(Names.ALSO_WORDS.intersect(Names.COMMON).isEmpty())
        assertEquals("Health", Contractions.spell("health", "apple"))
        assertEquals("health", Contractions.spell("health", "my"))
        assertEquals("apple", Contractions.spell("apple", "an"))
    }

    // Bill's dictionary had picked up "ll", "rd", "st", "th" from before those were handled; "th" there stops "the" fixes.
    @Test fun wordFragmentsNeverJoinTheDictionary() {
        for (w in listOf("ll", "rd", "st", "th")) assertTrue(w in Contractions.FRAGMENTS)
        assertFalse("lol" in Contractions.FRAGMENTS)
    }

    @Test fun endOfAContractionIsLeftAlone() {
        assertTrue(Autocorrect.continuesWord("I'"))
        assertTrue(Autocorrect.continuesWord("I’"))
        assertFalse(Autocorrect.continuesWord("'"))
        assertFalse(Autocorrect.continuesWord("she said '"))
    }

    @Test fun wordWithACommonEndingIsKept() {
        assertTrue(Autocorrect.isInflected("zoomed", dict))
        assertTrue(Autocorrect.isInflected("vibing", dict))
        assertFalse(Autocorrect.isInflected("corrected", dict))   // in the dictionary already
        assertFalse(Autocorrect.isInflected("becuse", dict))
    }

    // The deep dive: one decision for "what does this word become" (see Harness.kt for the measurements).
    @Test fun correctionKeepsWhatYouMeant() {
        fun fix(s: String, byHand: Boolean = false) = Autocorrect.correction(dict, taps(s.lowercase()), p, s, byHand)
        assertEquals("because", fix("becuse"))
        assertEquals("the", fix("thw"))
        for (w in listOf("lol", "idk", "tbh", "venmo", "sooo", "hahaha", "zoomed", "bold", "tool", "d"))
            assertEquals(w, null, fix(w))
        assertEquals(null, fix("Zoe", byHand = true))          // a capital you pressed shift for: a name
        assertEquals("saturday", fix("Saturdat", byHand = true))  // ...but not when the fix has a capital too
        assertTrue(Autocorrect.continuesWord("bill@gmail."))   // "com" in an address
        assertTrue(Autocorrect.continuesWord("#"))
        assertFalse(Autocorrect.continuesWord("("))
        assertTrue(Autocorrect.isInflected("facetimed", dict)); assertTrue(Autocorrect.isInflected("tiktoks", dict))
        assertFalse(Autocorrect.isInflected("pading", dict))   // "padding" doubles the d, so this is a typo
        assertFalse(Autocorrect.isInflected("mathes", dict))
    }

    // Bill: "Can it learn from the context instead of just saying after one time then never do it again?"
    @Test fun undosWeighContext() {
        val h = Habits()
        fun fix(s: String, prev: String?) = Autocorrect.correction(dict, taps(s), p, s, false) { h.penalty(prev, s, it) }
        assertEquals("because", fix("becuse", "so"))
        h.undone("so", "becuse", "because")
        assertEquals(null, fix("becuse", "so"))               // undone after "so": not after "so" again
        assertEquals("because", fix("becuse", "and"))         // one undo elsewhere doesn't stop it
        h.undone("well", "becuse", "because"); h.undone("but", "becuse", "because")
        assertEquals(null, fix("becuse", "and"))              // undone again and again: stops everywhere
        repeat(4) { h.kept("and", "becuse", "because") }
        assertEquals("because", fix("becuse", "and"))         // ...until you keep it often enough
        // Tallies fade: an undo four months ago counts a quarter as much.
        val old = Habits(); old.undone("so", "fo", "of", today = Habits.today() - 120)
        assertEquals(0.75, old.evidence("so", "fo", "of"), 0.01)
        val back = Habits(); back.load(org.json.JSONObject(h.toJson().toString()))
        assertEquals(h.evidence("and", "becuse", "because"), back.evidence("and", "becuse", "because"), 1e-9)
    }

    // Bill: "Mathys" (Mathys Tel) kept becoming "maths". Kept once, it's left alone; fixed by hand, it's taken back out.
    @Test fun keptNameIsLeftAloneUntilTakenBack() {
        val d = Dictionary(File("src/main/assets/dictionary.json").readText())
        fun fix(w: String) = Autocorrect.correction(d, taps(w), p, w, false)
        assertEquals("maths", fix("mathys"))
        d.addPersonal("mathys")
        assertEquals(null, fix("mathys"))
        d.removePersonal("mathys")
        assertEquals("maths", fix("mathys"))
        d.removePersonal("maths")                     // a real dictionary word is never taken out
        assertTrue(d.has("maths"))
    }

    @Test fun unknownWordIsNotSwappedForAPoorFit() {
        for (w in listOf("smashburger", "earshot")) assertEquals(w, null, Autocorrect.correction(dict, taps(w), p, w, false))
        assertEquals("from", Autocorrect.correction(dict, taps("frim"), p, "frim", false))
    }

    // Bill's screenshot: "Household just autocorrected to" Housbehold, a slip he'd once kept by mistake.
    @Test fun aKeptSlipIsNeverUsedAsAFix() {
        val d = Dictionary(File("src/main/assets/dictionary.json").readText())
        fun fix(w: String) = Autocorrect.correction(d, taps(w), p, w, false)
        d.addPersonal("housbehold"); d.addPersonal("mathys")
        for (w in listOf("housbhold", "housebhold", "housrhold", "houshold")) {
            assertTrue(w, fix(w) != "housbehold")
            assertFalse(w, "housbehold" in Autocorrect.suggest(d, taps(w), p, 3))
        }
        assertEquals("household", fix("housebhold"))
        assertEquals(null, fix("housbehold"))              // typed exactly, it's still yours to keep
        assertEquals("mathys", fix("mathyd"))              // a name you kept is still a fix
        d.removePersonal("housbehold")
        assertEquals("household", fix("housbehold"))
        for (w in listOf("smashburger", "facetimed", "mathys")) assertFalse(w, d.looksLikeSlip(w))
    }

    // Bill's screenshot: "a d workouts inthe new tear" should read "and workouts in the new year".
    @Test fun missedSpaceIsSplit() {
        fun fix(s: String) = Autocorrect.correction(dict, taps(s.lowercase()), p, s, false)
        assertEquals("in the", fix("inthe"))
        assertEquals("of the", fix("ofthe"))
        assertEquals("i think", fix("ithink"))
        assertEquals("thank you", fix("thankyou"))
        for (w in listOf("outlook", "today", "into", "smashburger", "earshot", "lol", "idk")) assertEquals(w, null, fix(w))
        assertEquals(null, Autocorrect.correction(dict, taps("inthe"), p, "Inthe", true))   // a capital you pressed: a name
    }

    @Test fun spaceForALetterIsJoined() {
        assertEquals("and", Autocorrect.join(dict, "a", "d"))
        assertEquals("once", Autocorrect.join(dict, "o", "ce"))
        assertEquals("young", Autocorrect.join(dict, "you", "g"))
        for ((a, b) in listOf("plan" to "b", "vitamin" to "d", "a" to "lot", "i" to "m", "in" to "the")) assertEquals("$a $b", null, Autocorrect.join(dict, a, b))
    }

    @Test fun commonPairTipsANearMiss() {
        val t = g.byCh['t']!!
        val nearY = listOf(Tap(t.cx + 0.4f * g.px, t.cy, W)) + taps("ear")
        fun fix(taps: List<Tap>, prev: String?) = Autocorrect.correction(dict, taps, p, "tear", false, Autocorrect.pairBonus(prev))
        assertEquals("year", fix(nearY, "new"))
        assertEquals(null, fix(nearY, "a"))              // no pair: a real word stays
        assertEquals(null, fix(taps("tear"), "new"))     // right on the t: you meant it
    }

    // Bill: "i keep accidentally tapping the comma key ... i don't think i need it on the main keyboard".
    @Test fun bottomRowHasNoCommaOrFullStop() {
        val row = g.keys.filter { it.row == 3 }.associateBy { it.id }
        assertFalse("." in row); assertFalse("," in row)
        assertEquals(row["ret"]!!.x, row[" "]!!.x + row[" "]!!.w + 6f, 0.01f)   // space reaches return
        assertTrue(Geometry.of(W, Layer.SYM1).keys.any { it.out == "," })       // commas live on the 123 page
        val pad = Geometry.of(W, Layer.NUMPAD)
        assertEquals("0123456789-/.".map { it.toString() }.toSet(), pad.keys.mapNotNull { it.out }.toSet())
        assertEquals("0", pad.standardHit(pad.keys.first { it.id == "8" }.cx, pad.keys.first { it.id == "0" }.cy).id)   // 0 under 8
        for (id in listOf("del", "abc", "ret")) assertTrue(pad.keys.any { it.id == id })
        assertTrue("." in Geometry.of(W, Layer.LETTERS, dot = true).keys.map { it.id })
    }

    @Test fun emojiPanelLaysOutAndHits() {
        val e = Geometry.emoji(W, Emoji.TABS[0].list)
        assertEquals(32, e.keys.count { it.kind == Kind.SYM })
        assertEquals(Emoji.TABS.size + 1, e.keys.count { it.id.startsWith("tab") })
        for (k in e.keys) assertEquals(k.id, e.standardHit(k.cx, k.cy).id)
        for (t in Emoji.TABS) assertEquals(t.name, 32, t.list.toSet().size)
    }

    @Test fun practiceScoresLettersNotWords() {
        val s = Practice.score("think it", "thinl it")
        assertEquals(7, s.total); assertEquals(1, s.mistakes); assertEquals(listOf('k'), s.missed)
        assertEquals(setOf(4), s.wrongTyped)
        val m = Practice.score("the", "te")          // a missing letter
        assertEquals(1, m.mistakes); assertEquals(listOf('h'), m.missed)
        assertEquals(0, Practice.score("I'm here", "I’m here").mistakes)   // curly apostrophe counts
        assertEquals("e ×2, r", Practice.tally(listOf('e', 'r', 'e')))
    }

    @Test fun themeColoursConvertToArgb() {
        assertEquals(0xFF5B3FD0.toInt(), rgba(0x5B3FD0FFL))
        assertEquals(0x3DFFFFFF, rgba(0xFFFFFF3DL))
        assertEquals("classic", Theme.named(null).id)
    }

    @Test fun imIsNotReadAsIn() {
        val t = taps("im").toMutableList()
        val m = g.byCh['m']!!; val n = g.byCh['n']!!
        t[1] = Tap(m.cx + 0.3f * (n.cx - m.cx), m.cy, W)      // the m tap leans toward n
        assertEquals("im", Autocorrect.suggest(dict, t, p, 1)[0])
        assertEquals("I'm", Contractions.spell("im", "so"))
        assertEquals("in", Autocorrect.suggest(dict, taps("in"), p, 1)[0])
        for (w in listOf("yes", "is", "it", "well", "were", "dont", "its")) assertEquals(w, Autocorrect.suggest(dict, taps(w), p, 1)[0])
    }

    @Test fun itsDependsOnTheWordBefore() {
        assertEquals("it's", Contractions.spell("its", null))
        assertEquals("it's", Contractions.spell("its", "think"))
        assertEquals("its", Contractions.spell("its", "on"))
        assertEquals("it's", Contractions.alternative("its", "on"))
        assertEquals(null, Contractions.previousWord("Hello. "))
        assertEquals("think", Contractions.previousWord("I think "))
        assertEquals("", Contractions.previousWord("yes, "))
    }
}
