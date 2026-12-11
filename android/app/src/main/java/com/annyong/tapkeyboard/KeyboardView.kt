package com.annyong.tapkeyboard

import android.annotation.SuppressLint
import android.content.Context
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View

/** One slot in the suggestion strip above the keys. */
class StripItem(val text: String, val main: Boolean = false)

/** Draws the suggestion strip and the keys, and reports where each finger lands (in dp). */
@SuppressLint("ViewConstructor")
class KeyboardView(ctx: Context, private val host: Host) : View(ctx) {
    interface Host {
        val layer: Layer
        val shift: Int
        val strip: List<StripItem>
        /** Taps learned from so far, shown in the empty suggestion bar so you can see the keyboard learning. */
        val learnedTaps: Int
        /** When the keyboard last learned from a word (uptime ms): the thumbprint glows for a moment. */
        val lastLearned: Long
        /** A finger landed at (x, y) dp on a keyboard [w] dp wide. Returns the key it was read as. */
        fun onTap(x: Float, y: Float, w: Float): Key?
        fun onDeleteRepeat()
        fun onStrip(i: Int)
    }

    private val d = resources.displayMetrics.density
    private val stripH = 44f
    private val night = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    // Thumbprint colours: the app icon's blue-to-violet, a little deeper in dark mode.
    private val cBg0 = if (night) 0xFF171C54.toInt() else 0xFF2638A8.toInt()
    private val cBg1 = if (night) 0xFF3D1766.toInt() else 0xFF7030BE.toInt()
    private val cKey = if (night) 0x38FFFFFF else 0xFFFFFFFF.toInt()
    private val cFn = if (night) 0x1AFFFFFF else 0x3DFFFFFF
    private val cHit = if (night) 0x73FFFFFF else 0xFFCCCCF2.toInt()
    private val cText = if (night) 0xFFFFFFFF.toInt() else 0xFF000000.toInt()
    private val cOnBrand = 0xFFFFFFFF.toInt()
    private val cSub = 0xBFFFFFFF.toInt()
    private val cSpace = if (night) 0x99FFFFFF.toInt() else 0xFF5A4DA6.toInt()
    private val cShadow = 0x47000000
    private val bgPaint = Paint()
    private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND }
    private val path = Path()

    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val text = Paint(Paint.ANTI_ALIAS_FLAG).apply { textAlign = Paint.Align.CENTER }
    private val rect = RectF()
    private val lit = HashMap<String, Long>()

    private val repeater = Handler(Looper.getMainLooper())
    private var delPointer = -1
    private val repeat = object : Runnable {
        override fun run() { host.onDeleteRepeat(); repeater.postDelayed(this, 60) }
    }

    private val widthDp get() = width / d

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val w = MeasureSpec.getSize(widthMeasureSpec)
        val h = (stripH + Geometry.of(w / d).height) * d
        setMeasuredDimension(w, h.toInt())
    }

    override fun onDraw(c: Canvas) {
        bgPaint.shader = LinearGradient(0f, 0f, width.toFloat(), height.toFloat(), cBg0, cBg1, Shader.TileMode.CLAMP)
        c.drawRect(0f, 0f, width.toFloat(), height.toFloat(), bgPaint)
        drawStrip(c)
        val g = Geometry.of(widthDp, host.layer)
        val now = SystemClock.uptimeMillis()
        val top = stripH * d
        for (k in g.keys) {
            rect.set(k.x * d, top + k.y * d, (k.x + k.w) * d, top + (k.y + k.h) * d)
            val hit = (lit[k.id] ?: 0) > now
            val isFn = k.kind == Kind.FN && !(k.id == "shift" && host.shift > 0)
            if (!isFn) { fill.color = cShadow; rect.offset(0f, 1f * d); c.drawRoundRect(rect, 6 * d, 6 * d, fill); rect.offset(0f, -1f * d) }
            fill.color = when { hit -> cHit; isFn -> cFn; else -> cKey }
            c.drawRoundRect(rect, 6 * d, 6 * d, fill)
            if (k.kind == Kind.SPACE) {
                // The space bar carries the brand, so it's always clear which keyboard is up.
                text.color = cSpace; text.typeface = Typeface.DEFAULT_BOLD; text.textSize = 14 * d
                val label = "Thumbprint"; val tw = text.measureText(label); val gs = 16 * d
                val x0 = rect.centerX() - (tw + gs + 6 * d) / 2
                drawThumbprint(c, x0 + gs / 2, rect.centerY(), gs, cSpace)
                c.drawText(label, x0 + gs + 6 * d + tw / 2, rect.centerY() - (text.descent() + text.ascent()) / 2, text)
                continue
            }
            var label = k.label
            if (k.kind == Kind.LETTER && host.shift > 0) label = label.uppercase()
            if (k.id == "shift" && host.shift == 2) label = "⇪"
            text.color = if (isFn) cOnBrand else cText
            text.typeface = Typeface.DEFAULT
            text.textSize = when {
                k.kind == Kind.LETTER -> 23 * d
                k.kind == Kind.SYM -> 21 * d
                k.id == "shift" || k.id == "del" -> 21 * d
                else -> 15 * d
            }
            c.drawText(label, rect.centerX(), rect.centerY() - (text.descent() + text.ascent()) / 2, text)
        }
    }

    private fun drawStrip(c: Canvas) {
        val items = host.strip
        if (items.isEmpty()) {
            // Nothing to suggest: show the thumbprint and how much it has learned. It glows just after it learns.
            val glow = (1f - (SystemClock.uptimeMillis() - host.lastLearned) / 900f).coerceIn(0f, 1f)
            val n = host.learnedTaps
            val note = if (n == 0) "Thumbprint learns as you type" else "Learned from %,d taps".format(n)
            text.color = cSub; text.typeface = Typeface.DEFAULT; text.textSize = 15 * d
            val tw = text.measureText(note); val x0 = (width - (tw + 30 * d)) / 2
            val gs = (22 + 6 * glow) * d
            val a = (0.75f + 0.25f * glow) * 255
            drawThumbprint(c, x0 + 11 * d, stripH * d / 2, gs, (a.toInt() shl 24) or 0xFFFFFF)
            c.drawText(note, x0 + 30 * d + tw / 2, stripH * d / 2 - (text.descent() + text.ascent()) / 2, text)
            if (glow > 0) postInvalidateDelayed(40)
            return
        }
        val slot = width / 3f
        for ((i, it) in items.withIndex()) {
            if (i > 2) break
            text.color = if (it.main) cOnBrand else cSub
            text.typeface = if (it.main) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            text.textSize = 17 * d
            var s = it.text
            while (s.length > 2 && text.measureText(s) > slot - 12 * d) s = s.dropLast(2) + "…"
            c.drawText(s, slot * i + slot / 2, stripH * d / 2 - (text.descent() + text.ascent()) / 2, text)
            if (i > 0) { fill.color = 0x59FFFFFF; c.drawRect(slot * i, 12 * d, slot * i + 1, (stripH - 12) * d, fill) }
        }
    }

    /** The thumbprint mark from the app icon, drawn as a few broken rings, [size] px tall, centred on (cx, cy). */
    private fun drawThumbprint(c: Canvas, cx: Float, cy: Float, size: Float, color: Int) {
        ring.color = color; ring.strokeWidth = maxOf(1.2f * d, size / 13f)
        val rx = size * 0.40f; val ry = size * 0.5f
        for (r in RINGS) {
            path.reset()
            for (i in 0..24) {
                val a = (r[1] + (r[2] - r[1]) * i / 24f) * 2 * Math.PI
                val x = cx + rx * r[0] * Math.cos(a).toFloat(); val y = cy + ry * r[0] * Math.sin(a).toFloat()
                if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
            }
            c.drawPath(path, ring)
        }
    }

    private companion object {
        // Each ring: its size (1 = outermost) and the arc it covers, in turns (0 = right, going clockwise).
        val RINGS = arrayOf(
            floatArrayOf(0.22f, 0.30f, 0.95f), floatArrayOf(0.42f, 0.55f, 1.30f), floatArrayOf(0.42f, 0.40f, 0.48f),
            floatArrayOf(0.62f, 0.70f, 1.55f), floatArrayOf(0.62f, 0.58f, 0.64f), floatArrayOf(0.82f, 0.85f, 1.25f),
            floatArrayOf(0.82f, 1.32f, 1.70f), floatArrayOf(1.0f, 0.95f, 1.45f), floatArrayOf(1.0f, 1.52f, 1.85f),
        )
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN -> {
                val i = e.actionIndex
                val x = e.getX(i); val y = e.getY(i)
                if (y < stripH * d) { host.onStrip((x / (width / 3f)).toInt().coerceIn(0, 2)); invalidate(); return true }
                val k = host.onTap(x / d, y / d - stripH, widthDp)
                if (k != null) {
                    if (Brain.haptics) performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                    lit[k.id] = SystemClock.uptimeMillis() + 110
                    postInvalidateDelayed(120)
                    if (k.id == "del") { delPointer = e.getPointerId(i); repeater.removeCallbacks(repeat); repeater.postDelayed(repeat, 450) }
                }
                invalidate()
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_POINTER_UP -> {
                if (e.getPointerId(e.actionIndex) == delPointer) stopRepeat()
            }
            MotionEvent.ACTION_CANCEL -> stopRepeat()
        }
        return true
    }

    fun stopRepeat() { delPointer = -1; repeater.removeCallbacks(repeat) }

    override fun onDetachedFromWindow() { stopRepeat(); super.onDetachedFromWindow() }
}
