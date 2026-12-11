package com.annyong.tapkeyboard

import android.annotation.SuppressLint
import android.content.Context
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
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
        /** A finger landed at (x, y) dp on a keyboard [w] dp wide. Returns the key it was read as. */
        fun onTap(x: Float, y: Float, w: Float): Key?
        fun onDeleteRepeat()
        fun onStrip(i: Int)
    }

    private val d = resources.displayMetrics.density
    private val stripH = 44f
    private val night = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    private val cBg = if (night) 0xFF1C1C1E.toInt() else 0xFFD1D3D9.toInt()
    private val cKey = if (night) 0xFF5A5A5E.toInt() else 0xFFFFFFFF.toInt()
    private val cFn = if (night) 0xFF3A3A3C.toInt() else 0xFFABB0BA.toInt()
    private val cHit = if (night) 0xFF8E8E93.toInt() else 0xFFC7CBD3.toInt()
    private val cText = if (night) 0xFFFFFFFF.toInt() else 0xFF000000.toInt()
    private val cSub = if (night) 0xFF8E8E93.toInt() else 0xFF6B6F76.toInt()
    private val cShadow = if (night) 0xFF000000.toInt() else 0xFF888B90.toInt()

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
        c.drawColor(cBg)
        drawStrip(c)
        val g = Geometry.of(widthDp, host.layer)
        val now = SystemClock.uptimeMillis()
        val top = stripH * d
        for (k in g.keys) {
            rect.set(k.x * d, top + k.y * d, (k.x + k.w) * d, top + (k.y + k.h) * d)
            val hit = (lit[k.id] ?: 0) > now
            fill.color = cShadow
            rect.offset(0f, 1f * d); c.drawRoundRect(rect, 6 * d, 6 * d, fill); rect.offset(0f, -1f * d)
            fill.color = when {
                hit -> cHit
                k.kind == Kind.FN && !(k.id == "shift" && host.shift > 0) -> cFn
                else -> cKey
            }
            c.drawRoundRect(rect, 6 * d, 6 * d, fill)
            var label = k.label
            if (k.kind == Kind.LETTER && host.shift > 0) label = label.uppercase()
            if (k.id == "shift" && host.shift == 2) label = "⇪"
            text.color = cText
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
        if (items.isEmpty()) return
        val slot = width / 3f
        for ((i, it) in items.withIndex()) {
            if (i > 2) break
            text.color = if (it.main) cText else cSub
            text.typeface = if (it.main) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            text.textSize = 17 * d
            var s = it.text
            while (s.length > 2 && text.measureText(s) > slot - 12 * d) s = s.dropLast(2) + "…"
            c.drawText(s, slot * i + slot / 2, stripH * d / 2 - (text.descent() + text.ascent()) / 2, text)
            if (i > 0) { fill.color = cSub; c.drawRect(slot * i, 12 * d, slot * i + 1, (stripH - 12) * d, fill) }
        }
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
