package com.annyong.tapkeyboard

import android.annotation.SuppressLint
import android.content.Context
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Shader
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View

/** One slot in the suggestion strip above the keys. */
class StripItem(val text: String, val main: Boolean = false, val emoji: Boolean = false)   // emoji: added after the word

/** Draws the suggestion strip and the keys, and reports where each finger lands (in dp). */
@SuppressLint("ViewConstructor")
class KeyboardView(ctx: Context, private val host: Host) : View(ctx) {
    interface Host {
        val layer: Layer
        val shift: Int
        /** Show a full-stop key (fields where double-space doesn't type one). */
        val dot: Boolean
        val strip: List<StripItem>
        /** A finger landed at (x, y) dp on a keyboard [w] dp wide. Returns the key it was read as. */
        fun onTap(x: Float, y: Float, w: Float): Key?
        fun onDeleteRepeat()
        fun onStrip(i: Int)
        /** The thumbprint button (top left): opens the Thumbprint app. */
        fun onLogo()
        /** The emoji button (top right): opens or closes the emoji panel. */
        fun onEmoji()
        /** Which emoji tab is showing (0 = recently used). */
        val emojiTab: Int
        /** The keys as they are now (letters, symbols or the emoji panel) for a keyboard [w] dp wide. */
        fun geometry(w: Float): Geometry
    }

    private val d = resources.displayMetrics.density
    private val stripH = 44f
    private val night get() = (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    /** The theme picked in the app's Settings, read on every draw so a change shows the next time the keyboard opens. */
    private var pal = Brain.theme.palette(night)
    private val logoW = 44f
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

    /** Fills [r] with one colour, or a top-left to bottom-right gradient when [colors] has two. */
    private fun paintArea(c: Canvas, colors: LongArray, l: Float, t: Float, r: Float, b: Float) {
        if (colors.size >= 2) {
            fill.shader = LinearGradient(l, t, r, b, rgba(colors[0]), rgba(colors[1]), Shader.TileMode.CLAMP)
            c.drawRect(l, t, r, b, fill)
            fill.shader = null
        } else if (colors.isNotEmpty()) { fill.color = rgba(colors[0]); c.drawRect(l, t, r, b, fill) }
    }

    override fun onDraw(c: Canvas) {
        pal = Brain.theme.palette(night)
        paintArea(c, pal.bg, 0f, 0f, width.toFloat(), height.toFloat())
        paintArea(c, pal.stripBg, 0f, 0f, width.toFloat(), stripH * d)
        drawStrip(c)
        val g = host.geometry(widthDp)
        val emoji = host.layer == Layer.EMOJI
        val now = SystemClock.uptimeMillis()
        val top = stripH * d
        for (k in g.keys) {
            rect.set(k.x * d, top + k.y * d, (k.x + k.w) * d, top + (k.y + k.h) * d)
            val hit = (lit[k.id] ?: 0) > now
            val isRet = k.id == "ret"
            val isFn = k.kind == Kind.FN && !isRet && !(k.id == "shift" && host.shift > 0)
            if (emoji && (k.kind == Kind.SYM || k.id.startsWith("tab"))) {
                // Emoji and tabs sit on the background like Apple's panel; the open tab gets a key behind it.
                if (hit || k.id == "tab${host.emojiTab}") { fill.color = rgba(if (hit) pal.hit else pal.key); c.drawRoundRect(rect, 6 * d, 6 * d, fill) }
                text.color = rgba(pal.keyText); text.typeface = Typeface.DEFAULT
                text.textSize = (if (k.kind == Kind.SYM) 28 else 20) * d
                c.drawText(k.label, rect.centerX(), rect.centerY() - (text.descent() + text.ascent()) / 2, text)
                continue
            }
            if (!isFn && !isRet) { fill.color = rgba(pal.shadow); rect.offset(0f, 1f * d); c.drawRoundRect(rect, 6 * d, 6 * d, fill); rect.offset(0f, -1f * d) }
            fill.color = rgba(when { hit -> pal.hit; isRet -> pal.ret; isFn -> pal.fn; else -> pal.key })
            c.drawRoundRect(rect, 6 * d, 6 * d, fill)
            var label = k.label
            if (k.kind == Kind.LETTER && host.shift > 0) label = label.uppercase()
            if (k.id == "shift" && host.shift == 2) label = "⇪"
            text.color = rgba(when { isRet -> pal.retText; k.kind == Kind.FN -> pal.fnText; else -> pal.keyText })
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
        drawThumbprint(c, logoW * d / 2, stripH * d / 2, 22 * d, rgba(pal.mark))
        // The emoji button (top right), the same size as the thumbprint button.
        text.textSize = 22 * d; text.typeface = Typeface.DEFAULT; text.color = rgba(pal.mark)
        c.drawText(if (host.layer == Layer.EMOJI) "⌨️" else "🙂", width - logoW * d / 2, stripH * d / 2 - (text.descent() + text.ascent()) / 2, text)
        if (items.isEmpty()) return
        val x0 = logoW * d
        val slot = (width - x0 - logoW * d) / 3f
        for ((i, it) in items.withIndex()) {
            if (i > 2) break
            text.color = rgba(if (it.main) pal.stripMain else pal.stripText)
            text.typeface = if (it.main) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
            text.textSize = 17 * d
            var s = it.text
            while (s.length > 2 && text.measureText(s) > slot - 12 * d) s = s.dropLast(2) + "…"
            c.drawText(s, x0 + slot * i + slot / 2, stripH * d / 2 - (text.descent() + text.ascent()) / 2, text)
            if (i > 0) { fill.color = rgba(pal.stripText); c.drawRect(x0 + slot * i, 12 * d, x0 + slot * i + 1, (stripH - 12) * d, fill) }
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
                if (y < stripH * d) {
                    if (x < logoW * d) host.onLogo()
                    else if (x > width - logoW * d) host.onEmoji()
                    else host.onStrip(((x - logoW * d) / ((width - 2 * logoW * d) / 3f)).toInt().coerceIn(0, 2))
                    invalidate(); return true
                }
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
