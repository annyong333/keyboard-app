package com.annyong.tapkeyboard

import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.pow

/** Where taps for one key land (centre offset in dp) and how spread out they are. */
class Zone(val mx: Double, val my: Double, val vx: Double, val vy: Double)

/** Zones for a-z and space (indexed like [LetterPairs.ALPHA]) plus one shared zone for function keys. */
class Params(val z: Array<Zone>, val fn: Zone) {
    /** Learned centres, but never a tighter spread than [plain] (overconfidence hurt whole-word accuracy in the lab). */
    fun forgiving(plain: Params) = Params(
        Array(27) { Zone(z[it].mx, z[it].my, max(z[it].vx, plain.z[it].vx), max(z[it].vy, plain.z[it].vy)) }, fn,
    )
}

/**
 * Each key keeps a recency-weighted average of where you actually hit it. Old taps fade, so a key's
 * estimate is mostly its last ~25-30 taps and the keyboard follows you as your habits change.
 * A straight port of the web lab's model.
 */
class TapModel {
    val w = DoubleArray(27); val sx = DoubleArray(27); val sy = DoubleArray(27)
    var gw = 0.0; var rxx = 0.0; var ryy = 0.0
    var decayKey = 0.96

    fun params(g: Geometry): Params {
        val dvx = (0.3 * g.px).pow(2); val dvy = (0.3 * g.py).pow(2)
        val vx = max((0.15 * g.px).pow(2), (rxx + NG * dvx) / (gw + NG))
        val vy = max((0.15 * g.py).pow(2), (ryy + NG * dvy) / (gw + NG))
        val z = Array(27) { c ->
            val kc = g.byCh[ALPHA[c]]!!
            // Keys with few taps borrow the drift of nearby keys (taps drift similarly in one area of the keyboard).
            var nx = 0.0; var ny = 0.0; var nw = 0.0
            if (c != 26) for (d in 0 until 26) {
                if (d == c || w[d] == 0.0) continue
                val kd = g.byCh[ALPHA[d]]!!
                val ux = (kd.cx - kc.cx) / (1.5 * g.px); val uy = (kd.cy - kc.cy) / g.py
                val k = exp(-(ux * ux + uy * uy) / 2)
                nx += k * sx[d]; ny += k * sy[d]; nw += k * w[d]
            }
            val bx = if (nw > 0) nx / (nw + 2) else 0.0
            val by = if (nw > 0) ny / (nw + 2) else 0.0
            Zone((sx[c] + N0 * bx) / (w[c] + N0), (sy[c] + N0 * by) / (w[c] + N0), vx, vy)
        }
        return Params(z, Zone(0.0, 0.0, vx, vy))
    }

    fun learn(c: Int, dx: Double, dy: Double, p: Params) {
        w[c] = w[c] * decayKey + 1; sx[c] = sx[c] * decayKey + dx; sy[c] = sy[c] * decayKey + dy
        val q = p.z[c]
        gw = gw * DECAY_SPREAD + 1
        rxx = rxx * DECAY_SPREAD + (dx - q.mx).pow(2)
        ryy = ryy * DECAY_SPREAD + (dy - q.my).pow(2)
    }

    fun reset() { w.fill(0.0); sx.fill(0.0); sy.fill(0.0); gw = 0.0; rxx = 0.0; ryy = 0.0 }

    fun toJson(): JSONObject = JSONObject().apply {
        put("w", JSONArray(w.toList())); put("sx", JSONArray(sx.toList())); put("sy", JSONArray(sy.toList()))
        put("g", JSONArray(listOf(gw, rxx, ryy)))
    }

    fun load(o: JSONObject) {
        val a = o.getJSONArray("w"); val b = o.getJSONArray("sx"); val c = o.getJSONArray("sy"); val g = o.getJSONArray("g")
        for (i in 0 until 27) { w[i] = a.getDouble(i); sx[i] = b.getDouble(i); sy[i] = c.getDouble(i) }
        gw = g.getDouble(0); rxx = g.getDouble(1); ryy = g.getDouble(2)
    }

    companion object {
        const val ALPHA = LetterPairs.ALPHA
        const val DECAY_SPREAD = 0.995; const val N0 = 3.0; const val NG = 10.0; const val LMW = 0.7
        private val FN_PRIOR = ln(0.02)

        /** Pick the key whose learned zone best explains the tap, weighing in which letter usually comes next. */
        fun decode(g: Geometry, p: Params, x: Float, y: Float, prev: Char): Key {
            var best = g.keys[0]; var bs = Double.NEGATIVE_INFINITY
            for (k in g.keys) {
                val ci = if (k.ch != null) ALPHA.indexOf(k.ch) else -1
                val q = if (ci >= 0) p.z[ci] else p.fn
                val o = Geometry.offsetTo(k, x, y)
                var s = -((o[0] - q.mx).pow(2) / (2 * q.vx) + (o[1] - q.my).pow(2) / (2 * q.vy))
                s += LMW * (if (k.ch != null) LetterPairs.lp(prev, k.ch) else FN_PRIOR)
                if (s > bs) { bs = s; best = k }
            }
            return best
        }
    }
}
