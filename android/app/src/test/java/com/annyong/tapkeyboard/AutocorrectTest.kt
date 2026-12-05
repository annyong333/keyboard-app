package com.annyong.tapkeyboard

import org.junit.Assert.assertEquals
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
}
