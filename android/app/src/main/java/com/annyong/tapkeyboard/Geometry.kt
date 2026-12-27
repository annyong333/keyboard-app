package com.annyong.tapkeyboard

import kotlin.math.abs
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.sign

enum class Kind { LETTER, SPACE, SYM, FN }
enum class Layer { LETTERS, SYM1, SYM2, EMOJI, NUMPAD }

/**
 * One key. [ch] is set for the keys the learning model knows (a-z and space); [out] is the text a key types.
 * [half] lets wide keys (space) measure sideways distance from their centre line rather than a single point.
 */
class Key(
    val id: String, val ch: Char?, val out: String?, val kind: Kind,
    val x: Float, val y: Float, val w: Float, val h: Float, val row: Int, val label: String, val half: Float,
) {
    val cx = x + w / 2
    val cy = y + h / 2
}

/** Key positions in dp for a keyboard [W] dp wide. Same proportions as the web lab, so learned offsets carry the same meaning.
 *  [dot] adds a full-stop key, for fields where double-space doesn't type one (email, web addresses, passwords, numbers). */
class Geometry private constructor(val W: Float, val layer: Layer, val dot: Boolean, private val emojis: List<String> = emptyList()) {
    val side = 3f; val gap = 6f; val keyH = 42f; val rowGap = 12f; val top = 8f
    val keyW = (W - 2 * side - 9 * gap) / 10
    val px = keyW + gap
    val py = keyH + rowGap
    val height = top + 4 * keyH + 3 * rowGap + 8
    val keys = ArrayList<Key>()
    val byCh = HashMap<Char, Key>()

    private fun add(id: String, ch: Char?, out: String?, kind: Kind, x: Float, r: Int, w: Float, label: String) {
        keys.add(Key(id, ch, out, kind, x, top + r * py, w, keyH, r, label, max(0f, (w - keyW) / 2)))
    }

    private fun row(chars: String, r: Int, x0: Float) {
        chars.forEachIndexed { i, c ->
            val s = c.toString()
            if (layer == Layer.LETTERS) add(s, c, s, Kind.LETTER, x0 + i * px, r, keyW, s)
            else add(s, null, s, Kind.SYM, x0 + i * px, r, keyW, s)
        }
    }

    init { if (layer == Layer.EMOJI) buildEmoji() else if (layer == Layer.NUMPAD) buildNumpad() else buildKeys() }

    /** The number pad, for PINs, codes, card numbers and dates: big keys in a phone-style grid, 0 under 8 (same as the iPhone pad). */
    private fun buildNumpad() {
        val cw = (W - 2 * side - 3 * gap) / 4
        val grid = listOf(
            listOf(Triple("1", "1", "1"), Triple("2", "2", "2"), Triple("3", "3", "3"), Triple("-", "-", "-")),
            listOf(Triple("4", "4", "4"), Triple("5", "5", "5"), Triple("6", "6", "6"), Triple("/", "/", "/")),
            listOf(Triple("7", "7", "7"), Triple("8", "8", "8"), Triple("9", "9", "9"), Triple("del", null, "⌫")),
            listOf(Triple("abc", null, "ABC"), Triple("0", "0", "0"), Triple(".", ".", "."), Triple("ret", null, "return")),
        )
        for ((r, row) in grid.withIndex()) for ((c, k) in row.withIndex())
            add(k.first, null, k.second, if (k.second == null) Kind.FN else Kind.SYM, side + c * (cw + gap), r, cw, k.third)
    }

    private fun buildKeys() {
        val fnW = keyW * 1.33f
        when (layer) {
            Layer.LETTERS -> {
                row("qwertyuiop", 0, side)
                row("asdfghjkl", 1, side + px / 2)
                add("shift", null, null, Kind.FN, side, 2, fnW, "⇧")
                row("zxcvbnm", 2, side + 1.5f * px)
            }
            else -> {
                row(if (layer == Layer.SYM1) "1234567890" else "[]{}#%^*+=", 0, side)
                row(if (layer == Layer.SYM1) "-/:;()\$&@\"" else "_\\|~<>€£¥•", 1, side)
                if (layer == Layer.SYM1) add("sym2", null, null, Kind.FN, side, 2, fnW, "#+=")
                else add("sym1", null, null, Kind.FN, side, 2, fnW, "123")
                val x0 = side + fnW + gap
                val w = (W - 2 * side - 2 * fnW - 2 * gap - 4 * gap) / 5
                ".,?!'".forEachIndexed { i, c -> add("p$c", null, c.toString(), Kind.SYM, x0 + i * (w + gap), 2, w, c.toString()) }
            }
        }
        add("del", null, null, Kind.FN, W - side - fnW, 2, fnW, "⌫")
        // Bottom row: layer switch, space, return. No comma key (Bill kept hitting it by accident and types commas from
        // the 123 page); double-space types a full stop, so there's no full-stop key either, except in fields where
        // double-space doesn't (see [dot]). Same as the iPhone layout.
        val f2 = keyW * 1.3f
        val retW = keyW * 1.9f
        add(if (layer == Layer.LETTERS) "123" else "abc", null, null, Kind.FN, side, 3, f2, if (layer == Layer.LETTERS) "123" else "ABC")
        val spX = side + f2 + gap
        val retX = W - side - retW
        var x = retX
        if (dot) { x -= gap + keyW; add(".", null, ".", Kind.SYM, x, 3, keyW, ".") }
        add(" ", ' ', " ", Kind.SPACE, spX, 3, x - gap - spX, "space")
        add("ret", null, null, Kind.FN, retX, 3, retW, "return")
        for (k in keys) if (k.ch != null) byCh[k.ch] = k
    }

    /** The emoji panel: 4 rows of 8 emoji above a row of ABC, the tabs and delete (same as the iPhone panel). */
    private fun buildEmoji() {
        val cw = (W - 2 * side) / 8; val chH = (3 * py - rowGap) / 4
        for ((i, e) in emojis.take(32).withIndex()) {
            keys.add(Key("e$i", null, e, Kind.SYM, side + (i % 8) * cw, top + (i / 8) * chH, cw, chH, i / 8, e, 0f))
        }
        val tabs = listOf(Emoji.RECENT_ICON) + Emoji.TABS.map { it.icon }
        val f2 = keyW * 1.3f; val y3 = top + 3 * py
        keys.add(Key("abc", null, null, Kind.FN, side, y3, f2, keyH, 4, "ABC", 0f))
        val tx = side + f2 + gap; val tw = (W - 2 * side - 2 * f2 - 2 * gap) / tabs.size
        for ((i, t) in tabs.withIndex()) keys.add(Key("tab$i", null, null, Kind.FN, tx + i * tw, y3, tw, keyH, 4, t, 0f))
        keys.add(Key("del", null, null, Kind.FN, W - side - f2, y3, f2, keyH, 4, "⌫", 0f))
    }

    /** The plain keyboard: each key owns its rectangle plus half the gap around it. */
    fun standardHit(x: Float, y: Float): Key {
        if (layer == Layer.EMOJI) {   // rows of different heights here: the nearest key in both directions
            fun d(k: Key): Float { val a = max(0f, abs(x - k.cx) - k.w / 2); val b = max(0f, abs(y - k.cy) - k.h / 2); return a * a + b * b }
            return keys.minBy { d(it) }
        }
        val r = floor((y - top + rowGap / 2) / py).toInt().coerceIn(0, 3)
        var best = keys[0]; var bd = Float.MAX_VALUE
        for (k in keys) {
            if (k.row != r) continue
            val d = max(0f, abs(x - k.cx) - k.w / 2)
            if (d < bd) { bd = d; best = k }
        }
        return best
    }

    companion object {
        private val cache = HashMap<String, Geometry>()
        @Synchronized
        fun of(W: Float, layer: Layer = Layer.LETTERS, dot: Boolean = false): Geometry {
            val w = Math.round(W).toFloat()
            return cache.getOrPut("$w/$layer/$dot") { Geometry(w, layer, dot) }
        }

        /** The emoji panel showing [emojis] (up to 32), with a tab for "recently used" and one per category. Not cached. */
        fun emoji(W: Float, emojis: List<String>) = Geometry(Math.round(W).toFloat(), Layer.EMOJI, false, emojis)

        /** Offset of a tap from a key's centre (wide keys measure x from their centre line). */
        fun offsetTo(k: Key, x: Float, y: Float): DoubleArray {
            val ax = x - k.cx
            return doubleArrayOf((sign(ax) * max(0f, abs(ax) - k.half)).toDouble(), (y - k.cy).toDouble())
        }
    }
}
