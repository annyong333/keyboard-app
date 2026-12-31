package com.annyong.tapkeyboard

import android.inputmethodservice.InputMethodService
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.text.InputType
import android.util.Size
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InlineSuggestionsRequest
import android.view.inputmethod.InlineSuggestionsResponse
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.inline.InlinePresentationSpec
import androidx.annotation.RequiresApi
import androidx.autofill.inline.UiVersions
import androidx.autofill.inline.v1.InlineSuggestionUi

/**
 * The keyboard. Each tap is read using the key zones it has learned from you. Tapping space (or punctuation)
 * finishes a word, and autocorrect may swap it for the dictionary word your taps fit best. Backspace straight
 * after a correction undoes it. Once you've moved on from a word, its taps are lined up with the word you kept
 * and the keyboard learns from them. A word where you undid the correction teaches nothing.
 */
/** A tap you backspaced over: the letter it was read as, and the letter you typed in its place. */
data class Fix(val tap: Tap, val was: Char, val meant: Char)

class TapKeyboardService : InputMethodService(), KeyboardView.Host {
    /** A finished word, kept until the next one so it can still be undone. */
    private class Word(
        val taps: List<Tap>, val typed: String, val shown: String, val sep: String, val corrected: Boolean,
        /** What backspace puts back: what you typed, with its apostrophe if it needs one ("im" → "I'm"). */
        val revertTo: String,
        /** Taps you backspaced over and retyped as another letter: the tap and the letter you meant. */
        val fixes: List<Fix> = emptyList(),
        /** The word before it (null at the start of a sentence), and its change-log entry if it has one. */
        val prev: String? = null,
        val change: Change? = null,
    ) {
        var canRevert = corrected
        var reverted = false
        var settled = false
    }

    private var view: KeyboardView? = null
    private val cur = StringBuilder()          // the word being typed, as shown (with capitals)
    private val curTaps = ArrayList<Tap>()
    private val undone = HashMap<Int, Pair<Tap, Char>>()     // taps you backspaced over in this word, by position
    private val curFixes = ArrayList<Fix>()     // ...and the letter you retyped in their place
    private var resumed: Word? = null                       // the finished word you backspaced into, now being fixed
    private var glued = false                  // the word started right after a letter or number, so it's only part of a word
    private val recent = ArrayList<Word>()
    private var justSpaced = false             // last thing typed was the space after a word
    private var lastSpace = 0L
    private var lastShiftTap = 0L
    private var wordFeatures = true            // false in password, email and web-address fields
    private var rawField = false               // a field that doesn't support in-progress words (e.g. a terminal)
    private var literalField = false           // password, email, web-address or number field: gets a full-stop key

    override var layer = Layer.LETTERS
    override var shift = 0                     // 0 off, 1 next letter only, 2 caps lock
    private var userShift = false              // shift is on because you pressed it (not because a sentence starts)
    private var capByHand = false              // the word being typed started with a capital you pressed shift for
    override val dot get() = literalField
    override var emojiTab = 0
    private var shownRecent: List<String> = emptyList()   // "recently used" as it was when the tab opened (so it doesn't shuffle under your finger)

    override fun geometry(w: Float): Geometry =
        if (layer == Layer.EMOJI) Geometry.emoji(w, if (emojiTab == 0) shownRecent else Emoji.TABS[emojiTab - 1].list)
        else Geometry.of(w, layer, dot)

    /** Emoji you've picked, most recent first, topped up with the usual favourites to fill the tab. */
    private fun recentEmoji(): List<String> {
        val saved = Brain.settings.getString("recentEmoji", "")!!.split(" ").filter { it.isNotEmpty() }
        return (saved + Emoji.STARTER.filter { it !in saved }).take(Emoji.PER_PAGE)
    }

    private fun noteEmoji(e: String) {
        val saved = Brain.settings.getString("recentEmoji", "")!!.split(" ").filter { it.isNotEmpty() && it != e }
        Brain.settings.edit().putString("recentEmoji", (listOf(e) + saved).take(Emoji.PER_PAGE).joinToString(" ")).apply()
    }

    override fun onEmoji() {
        if (layer == Layer.EMOJI) { layer = Layer.LETTERS; autoCaps() }
        else { layer = Layer.EMOJI; emojiTab = 0; shownRecent = recentEmoji() }
        refresh()
    }
    override var strip: List<StripItem> = emptyList()

    override fun onCreate() { super.onCreate(); Brain.start(this) }

    /** Password-manager buttons (1Password, Google and the like) shown in the bar on login boxes, Android 11 and up. */
    private var autofill: LinearLayout? = null
    private var autofillBar: View? = null

    override fun onCreateInputView(): View {
        val kv = KeyboardView(this, this).also { view = it }
        val d = resources.displayMetrics.density
        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        val bar = HorizontalScrollView(this).apply {
            isHorizontalScrollBarEnabled = false
            visibility = View.GONE
            addView(row, ViewGroup.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.MATCH_PARENT))
        }
        autofill = row; autofillBar = bar
        return FrameLayout(this).apply {
            addView(kv)
            // Over the middle of the suggestion bar, between the thumbprint and emoji buttons.
            addView(bar, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, (44 * d).toInt(), Gravity.TOP).apply {
                leftMargin = (44 * d).toInt(); rightMargin = (44 * d).toInt()
            })
        }
    }

    @RequiresApi(Build.VERSION_CODES.R)
    override fun onCreateInlineSuggestionsRequest(uiExtras: Bundle): InlineSuggestionsRequest {
        val d = resources.displayMetrics.density
        val styles = UiVersions.newStylesBuilder().addStyle(InlineSuggestionUi.newStyleBuilder().build()).build()
        val spec = InlinePresentationSpec.Builder(Size((60 * d).toInt(), (32 * d).toInt()), Size((260 * d).toInt(), (40 * d).toInt()))
            .setStyle(styles).build()
        return InlineSuggestionsRequest.Builder(listOf(spec)).setMaxSuggestionCount(4).build()
    }

    @RequiresApi(Build.VERSION_CODES.R)
    override fun onInlineSuggestionsResponse(response: InlineSuggestionsResponse): Boolean {
        val row = autofill ?: return false
        row.removeAllViews()
        val d = resources.displayMetrics.density
        val wrap = Size(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT)
        for (s in response.inlineSuggestions) {
            s.inflate(this, wrap, mainExecutor) { v ->
                if (v != null) row.addView(v, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT)
                    .apply { marginStart = (4 * d).toInt(); marginEnd = (4 * d).toInt() })
                showAutofill()
            }
        }
        showAutofill()
        return true
    }

    /** The password buttons show while nothing is being typed, in place of the (then empty) suggestions. */
    private fun showAutofill() {
        val on = (autofill?.childCount ?: 0) > 0 && cur.isEmpty() && recent.lastOrNull()?.canRevert != true
        autofillBar?.visibility = if (on) View.VISIBLE else View.GONE
    }

    override fun onStartInput(attr: EditorInfo, restarting: Boolean) {
        super.onStartInput(attr, restarting)
        cur.clear(); curTaps.clear(); undone.clear(); curFixes.clear(); resumed = null; justSpaced = false
        recent.forEach { it.canRevert = false }
        if (!restarting) autofill?.removeAllViews()
        val cls = attr.inputType and InputType.TYPE_MASK_CLASS
        val variation = attr.inputType and InputType.TYPE_MASK_VARIATION
        rawField = attr.inputType == InputType.TYPE_NULL
        // Number, phone and date fields (PINs, codes, birthdays) get the number pad.
        layer = if (cls == InputType.TYPE_CLASS_NUMBER || cls == InputType.TYPE_CLASS_PHONE || cls == InputType.TYPE_CLASS_DATETIME) Layer.NUMPAD else Layer.LETTERS
        // Fields that only turn suggestions off (lots of chat and search boxes) aren't "literal": they keep double-space
        // for a full stop and the plain bottom row.
        literalField = cls != InputType.TYPE_CLASS_TEXT || rawField ||
            variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
            variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
            variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD ||
            variation == InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS ||
            variation == InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS ||
            variation == InputType.TYPE_TEXT_VARIATION_URI
        wordFeatures = !literalField && (attr.inputType and InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS) == 0
        shift = 0
        autoCaps()
        refresh()
    }

    override fun onStartInputView(info: EditorInfo, restarting: Boolean) {
        super.onStartInputView(info, restarting)
        refresh()
    }

    override fun onFinishInputView(finishingInput: Boolean) {
        super.onFinishInputView(finishingInput)
        settle(1)
        Brain.save()   // the keyboard was put away: keep what it learned even if the app is closed next
    }

    override fun onFinishInput() {
        settle(0)
        Brain.save()
        super.onFinishInput()
    }

    override fun onUpdateSelection(oldSelStart: Int, oldSelEnd: Int, newSelStart: Int, newSelEnd: Int, candidatesStart: Int, candidatesEnd: Int) {
        super.onUpdateSelection(oldSelStart, oldSelEnd, newSelStart, newSelEnd, candidatesStart, candidatesEnd)
        // The cursor moved away from the word being typed (you tapped elsewhere in the text): let it go as typed.
        if (cur.isNotEmpty() && (candidatesStart < 0 || newSelStart != candidatesEnd || newSelEnd != candidatesEnd)) {
            currentInputConnection?.finishComposingText()
            cur.clear(); curTaps.clear(); undone.clear(); curFixes.clear(); resumed = null
            recent.forEach { it.canRevert = false }
            refresh()
        }
    }

    // ---------- taps ----------

    override fun onTap(x: Float, y: Float, w: Float): Key? {
        val g = geometry(w)
        val std = g.standardHit(x, y)
        var key = std
        if (layer == Layer.LETTERS && std.kind != Kind.FN) {
            val prev = if (cur.isNotEmpty()) cur.last().lowercaseChar() else ' '
            val k = TapModel.decode(g, Brain.model.params(Geometry.of(w)), x, y, prev)
            if (k.kind != Kind.FN) key = k
        }
        handle(key, Tap(x, y, w))
        return key
    }

    private fun handle(k: Key, tap: Tap) {
        val ic = currentInputConnection ?: return
        when (k.kind) {
            Kind.LETTER -> {
                var c = k.ch!!
                if (cur.isEmpty()) capByHand = shift > 0 && userShift
                if (shift > 0) c = c.uppercaseChar()
                if (shift == 1) shift = 0
                justSpaced = false
                recent.forEach { it.canRevert = false }
                if (rawField) { ic.commitText(c.toString(), 1); refresh(); return }
                if (cur.isEmpty()) glued = Autocorrect.continuesWord(ic.getTextBeforeCursor(2, 0))
                // Retyping a letter you just backspaced over: the old tap was meant for this letter.
                undone.remove(cur.length)?.let { (old, was) -> if (k.ch != was) curFixes.add(Fix(old, was, k.ch!!)) }
                cur.append(c); curTaps.add(tap)
                ic.setComposingText(cur, 1)
            }
            Kind.SPACE -> {
                if (layer == Layer.SYM1 || layer == Layer.SYM2) layer = Layer.LETTERS   // space ends a run of symbols, like Apple's keyboard
                // Two quick taps of space after a word: "word " becomes "word. ", like other phone keyboards.
                val now = android.os.SystemClock.uptimeMillis()
                val before = ic.getTextBeforeCursor(2, 0)?.toString() ?: ""
                val c = before.getOrNull(0)
                if (cur.isEmpty() && justSpaced && !literalField && now - lastSpace < 450 && before.length == 2 && before[1] == ' ' &&
                    c != null && (c.isLetterOrDigit() || c == '\'' || c == '"' || c == ')')) {
                    ic.deleteSurroundingText(1, 0); ic.commitText(". ", 1)
                    recent.lastOrNull()?.canRevert = false
                    justSpaced = false; lastSpace = 0L
                } else {
                    lastSpace = now
                    if (cur.isNotEmpty()) finishWord(" ", correct = true)
                    else { ic.commitText(" ", 1); justSpaced = false }
                }
                autoCaps()
            }
            Kind.SYM -> {
                val s = k.out!!
                val endsSentence = s in listOf(".", ",", "?", "!", ":", ";")
                val prevChar = ic.getTextBeforeCursor(1, 0)?.lastOrNull()
                when {
                    cur.isNotEmpty() && endsSentence -> finishWord(s, correct = true)
                    cur.isNotEmpty() -> finishWord(s, correct = false)   // apostrophe, hyphen and the like: keep the word as typed
                    justSpaced && endsSentence -> {                       // "word ." becomes "word. "
                        ic.deleteSurroundingText(1, 0); ic.commitText("$s ", 1)
                        recent.lastOrNull()?.canRevert = false
                    }
                    else -> ic.commitText(s, 1)
                }
                justSpaced = false
                // Back to letters straight after an apostrophe or a punctuation mark, except inside a number
                // ("3.5", "1,000", "10:30") where more digits follow.
                if ((layer == Layer.SYM1 || layer == Layer.SYM2) && (s == "'" || (endsSentence && prevChar?.isDigit() != true))) layer = Layer.LETTERS
                if (layer == Layer.EMOJI) noteEmoji(s)
                autoCaps()
            }
            Kind.FN -> when (k.id) {
                "shift" -> {
                    // one tap: next letter only; two quick taps: caps lock; tap again to turn off
                    val now = SystemClock.uptimeMillis()
                    shift = when { now - lastShiftTap < 350 -> 2; shift == 0 -> 1; else -> 0 }
                    userShift = shift > 0
                    lastShiftTap = now
                }
                "del" -> delete()
                "123", "sym1" -> layer = Layer.SYM1
                "sym2" -> layer = Layer.SYM2
                "abc" -> { layer = Layer.LETTERS; autoCaps() }
                "ret" -> {
                    if (cur.isNotEmpty()) finishWord("", correct = true)
                    enter()
                    autoCaps()
                }
                else -> if (k.id.startsWith("tab")) {
                    emojiTab = k.id.removePrefix("tab").toIntOrNull() ?: 0
                    if (emojiTab == 0) shownRecent = recentEmoji()
                }
            }
        }
        refresh()
    }

    private fun enter() {
        val ic = currentInputConnection ?: return
        val ei = currentInputEditorInfo
        val action = ei.imeOptions and EditorInfo.IME_MASK_ACTION
        val multiLine = (ei.inputType and InputType.TYPE_TEXT_FLAG_MULTI_LINE) != 0
        if (!multiLine && (ei.imeOptions and EditorInfo.IME_FLAG_NO_ENTER_ACTION) == 0 &&
            action != EditorInfo.IME_ACTION_NONE && action != EditorInfo.IME_ACTION_UNSPECIFIED) {
            ic.performEditorAction(action)
        } else {
            sendDownUpKeyEvents(KeyEvent.KEYCODE_ENTER)
        }
        justSpaced = false
    }

    override fun onDeleteRepeat() { delete(); refresh() }

    private fun delete() {
        val ic = currentInputConnection ?: return
        justSpaced = false
        if (cur.isNotEmpty()) {
            val i = cur.length - 1
            undone[i] = curTaps[i] to cur[i].lowercaseChar()
            cur.deleteCharAt(i); curTaps.removeAt(i)
            if (cur.isEmpty()) ic.commitText("", 1) else ic.setComposingText(cur, 1)
            return
        }
        // Deleting past the start of the word: what comes next is a new word, not a retyped letter.
        undone.clear(); curFixes.clear(); resumed = null
        val w = recent.lastOrNull()
        if (w != null && w.canRevert) {
            val inserted = w.shown + w.sep
            if (ic.getTextBeforeCursor(inserted.length, 0)?.toString() == inserted) {
                // Undo the correction: put back what you typed.
                ic.deleteSurroundingText(inserted.length, 0)
                ic.commitText(w.revertTo + w.sep, 1)
                w.reverted = true; w.canRevert = false
                Brain.count("undos")
                val fix = letters(w.shown)
                if (fix != w.typed.lowercase()) {
                    Brain.habits.undone(w.prev, w.typed.lowercase(), fix)
                    w.change?.let { it.undone = true; it.note = "Undone, so it's now slower to make this change" + (w.prev?.let { p -> " after “$p”" } ?: "") }
                    Brain.changed()
                }
                if (w.revertTo == w.typed) Brain.keptWord(w.typed.lowercase())
                return
            }
        }
        w?.canRevert = false
        // Backspacing over the space or punctuation after the word you just typed picks that word up again, so the
        // fix you make next ("thing," → "things") is learned like one made while typing it.
        // That includes a word whose correction you just undid ("fo" → "of", undo, then fix it to "for").
        val text = if (w == null) "" else if (w.reverted) w.revertTo else w.shown
        if (w != null && !w.settled && (!w.reverted || w.revertTo == w.typed) && w.sep.isNotEmpty() && text.length == w.taps.size &&
            text.all { it.isLetter() } && ic.getSelectedText(0).isNullOrEmpty() &&
            ic.getTextBeforeCursor(text.length + w.sep.length, 0)?.toString() == text + w.sep) {
            ic.beginBatchEdit()
            ic.deleteSurroundingText(w.sep.length, 0)
            ic.deleteSurroundingText(text.length, 0)
            ic.setComposingText(text, 1)
            ic.endBatchEdit()
            recent.removeAt(recent.size - 1)
            cur.clear(); cur.append(text); curTaps.clear(); curTaps.addAll(w.taps)
            curFixes.clear(); curFixes.addAll(w.fixes); undone.clear(); glued = false
            resumed = w
            Brain.count("words", -1)
            if (w.corrected && !w.reverted) Brain.count("corrections", -1)
            return
        }
        val sel = ic.getSelectedText(0)
        if (!sel.isNullOrEmpty()) ic.commitText("", 1) else sendDownUpKeyEvents(KeyEvent.KEYCODE_DEL)
        autoCaps()
    }

    // ---------- words ----------

    /** A word's letters only, lowercased ("I'll" → "ill"), as autocorrect knows it. */
    private fun letters(s: String) = s.lowercase().filter { it in 'a'..'z' }

    private fun suggestions(k: Int): List<String> {
        val d = Brain.dict ?: return emptyList()
        val lower = cur.toString().lowercase()
        if (!wordFeatures || curTaps.size != lower.length || !lower.all { it in 'a'..'z' }) return emptyList()
        return Autocorrect.suggest(d, curTaps, params(curTaps[0].w), k)
    }

    /** Autocorrect applies to the word being typed (it's on, this field allows it, and the word isn't glued to "1" or "@"). */
    private fun fixing() = Brain.autocorrect && wordFeatures && !glued

    /** What the word being typed becomes when finished: autocorrect's fix, or the word as typed with any apostrophe
     *  it needs ("im" → "I'm", "i" → "I"). Autocorrect.correction decides; the suggestion bar shows the same. */
    private fun autoFixed(typed: String, prev: String?): String {
        val w = typed.lowercase()
        val d = Brain.dict
        val fix = if (d != null && curTaps.size == w.length && curTaps.isNotEmpty())
            Autocorrect.correction(d, curTaps, params(curTaps[0].w), typed, capByHand, Autocorrect.pairBonus(prev)) {
                Brain.habits.penalty(prev, w, it)
            } else null
        return when {
            fix != null && ' ' in fix -> {   // a missed space: "inthe" → "in the", each word shaped on its own
                val (a, b) = fix.split(' ')
                val caps = typed.length > 1 && typed.all { it.isUpperCase() }
                shape(a, typed, prev) + " " + shape(b, if (caps) b.uppercase() else b, a)
            }
            fix != null -> shape(fix, typed, prev)
            Contractions.spell(w, prev) != w -> shape(w, typed, prev)
            else -> typed
        }
    }

    private fun params(w: Float) = Brain.model.params(Geometry.of(w)).forgiving(plain(w))

    private val plainModel = TapModel()
    private val plainCache = HashMap<Float, Params>()
    private fun plain(w: Float) = plainCache.getOrPut(Math.round(w).toFloat()) { plainModel.params(Geometry.of(w)) }

    /** The word before the one being typed, lowercased; null at the start of a sentence. */
    private fun previousWord(): String? {
        var before = currentInputConnection?.getTextBeforeCursor(80, 0)?.toString() ?: ""
        if (cur.isNotEmpty() && before.endsWith(cur)) before = before.dropLast(cur.length)
        return Contractions.previousWord(before)
    }

    /** How a dictionary word should appear, given how you typed it (capitals) and the word before it (apostrophes). */
    private fun shape(word: String, typed: String, prev: String?): String {
        var s = Contractions.spell(word, prev)
        if (typed.length > 1 && typed.all { it.isUpperCase() }) s = s.uppercase()
        else if (typed.isNotEmpty() && typed[0].isUpperCase() && s.drop(1) == s.drop(1).lowercase())   // not "iPhone"
            s = s.replaceFirstChar { it.uppercaseChar() }
        return s
    }

    private fun finishWord(sep: String, correct: Boolean, chosen: String? = null) {
        val ic = currentInputConnection ?: return
        val typed = cur.toString()
        if (correct && chosen == null && fixing() && joinWords(sep)) return
        val prev = previousWord()
        val shown = chosen ?: if (correct && fixing()) autoFixed(typed, prev) else typed
        val corrected = shown != typed && chosen == null
        val asTyped = shape(typed.lowercase(), typed, prev)
        val revertTo = if (!asTyped.equals(shown, true) && !asTyped.equals(typed, true)) asTyped else typed
        if (corrected) { Brain.count("corrections"); Brain.noteMistyped(typed, shown) }
        Brain.count("words")
        ic.commitText(shown + sep, 1)
        if (prev != null && Contractions.PHRASES[prev]?.contains(letters(shown)) == true) {
            val lead = "$prev "
            val n = lead.length + shown.length + sep.length
            val before = ic.getTextBeforeCursor(n, 0)?.toString()
            if (before == lead + shown + sep) {
                ic.deleteSurroundingText(n, 0)
                ic.commitText(prev.replaceFirstChar { it.uppercaseChar() } + " " + shown + sep, 1)
            }
        }
        // The change log: words autocorrect changed, you picked from the bar, or you fixed yourself.
        val was = resumed
        val how = when {
            chosen != null && !chosen.equals(typed, true) -> "suggestion"
            corrected -> "autocorrect"
            curFixes.isNotEmpty() || (was != null && !letters(shown).equals(letters(was.shown), true)) -> "you"
            else -> null
        }
        // A word from your dictionary that you've now fixed by hand or swapped from the bar: it was a kept slip.
        val orig = (if (was == null) typed else if (was.reverted) was.revertTo else was.shown).lowercase()
        if ((how == "suggestion" || how == "you") && orig != shown.lowercase() && orig in Brain.personal) Brain.forgetWord(orig)
        val change = if (how != null && wordFeatures) Brain.logChange(prev, was?.typed ?: typed, shown, how,
            curFixes.joinToString(", ") { "${it.was}→${it.meant}" }) else null
        recent.add(Word(ArrayList(curTaps), typed, shown, sep, corrected, revertTo, ArrayList(curFixes), prev, change))
        cur.clear(); curTaps.clear(); undone.clear(); curFixes.clear(); resumed = null
        justSpaced = sep == " "
        settle(1)
    }

    /** Space tapped instead of the letter above it ("a d" → "and"): joins the word being finished onto the one before
     *  it when, with c, v, b, n or m between them, they make a common word (see Autocorrect.join). Backspace undoes
     *  it like any correction. True if it joined them. */
    private fun joinWords(sep: String): Boolean {
        val ic = currentInputConnection ?: return false
        val d = Brain.dict ?: return false
        val last = recent.lastOrNull() ?: return false
        if (last.reverted || last.sep != " " || last.taps.isEmpty()) return false
        val typed = cur.toString()
        val a = last.typed.lowercase()
        val b = typed.lowercase()
        if (!a.all { it in 'a'..'z' } || !b.all { it in 'a'..'z' }) return false
        val joined = Autocorrect.join(d, a, b) ?: return false
        val lead = last.shown + " "
        if (ic.getTextBeforeCursor(lead.length + typed.length, 0)?.toString() != lead + typed) return false
        val shown = shape(joined, last.typed, last.prev)
        ic.beginBatchEdit()
        ic.setComposingText("", 1)
        ic.deleteSurroundingText(lead.length, 0)
        ic.commitText(shown + sep, 1)
        ic.endBatchEdit()
        recent.removeAt(recent.size - 1)
        Brain.count("corrections")
        val both = "${last.typed} $typed"
        val change = if (wordFeatures) Brain.logChange(last.prev, both, shown, "autocorrect", "") else null
        // No taps: the space tap can't be lined up with a letter, so the joined word teaches nothing.
        recent.add(Word(emptyList(), both, shown, sep, true, "${last.shown} $typed", emptyList(), last.prev, change))
        cur.clear(); curTaps.clear(); undone.clear(); curFixes.clear(); resumed = null
        justSpaced = sep == " "
        settle(1)
        return true
    }

    /** Learn from finished words, all but the newest [keep] (which you might still undo). */
    private fun settle(keep: Int) {
        val model = Brain.model
        var n = 0
        for (i in 0 until recent.size - keep) {
            val w = recent[i]
            if (w.settled) continue
            w.settled = true
            if (w.reverted || w.taps.isEmpty()) continue
            val fix = letters(w.shown)
            if (w.corrected && fix != w.typed.lowercase()) Brain.habits.kept(w.prev, w.typed.lowercase(), fix)
            val before = n
            val target = w.shown.lowercase().filter { it in 'a'..'z' }
            if (target.isEmpty()) continue
            // Only learn from real words: a typo left as typed (autocorrect off, or no fix found) would teach the wrong keys.
            val d = Brain.dict
            if (d != null && !d.has(target)) continue
            val pos = Autocorrect.align(target, w.taps)
            for ((j, t) in w.taps.withIndex()) {
                val q = pos[j]
                if (q < 0) continue
                val ch = target[q]
                if (Autocorrect.far(t, ch)) continue
                val g = Geometry.of(t.w)
                val o = Geometry.offsetTo(g.byCh[ch]!!, t.x, t.y)
                model.learn(TapModel.ALPHA.indexOf(ch), o[0], o[1], model.params(g))
                Brain.noteTap(ch, (o[0] / g.px).toFloat(), (o[1] / g.py).toFloat())
                Brain.width = t.w
                n++
            }
            // Your own fixes: each tap you backspaced over teaches the key you meant. These are the taps a plain
            // keyboard gets wrong, so they're the most useful ones to learn from.
            for ((t, _, ch) in w.fixes) {
                if (ch !in target || Autocorrect.far(t, ch)) continue
                val g = Geometry.of(t.w)
                val o = Geometry.offsetTo(g.byCh[ch]!!, t.x, t.y)
                model.learn(TapModel.ALPHA.indexOf(ch), o[0], o[1], model.params(g))
                Brain.noteTap(ch, (o[0] / g.px).toFloat(), (o[1] / g.py).toFloat())
                Brain.noteMissed(ch)
                n++
            }
            w.change?.learned = n - before
        }
        while (recent.size > 3) recent.removeAt(0)
        Brain.learned(n)
    }

    override fun onLogo() {
        // Opens the app on its Settings tab (themes and the rest), like the iPhone version.
        startActivity(android.content.Intent(this, MainActivity::class.java)
            .putExtra(MainActivity.EXTRA_TAB, MainActivity.TAB_SETTINGS)
            .addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK or android.content.Intent.FLAG_ACTIVITY_SINGLE_TOP))
    }

    override fun onStrip(i: Int) {
        val item = strip.getOrNull(i) ?: return
        if (cur.isEmpty()) {
            // The only thing shown with no word in progress is the undo for the last correction.
            if (recent.lastOrNull()?.canRevert == true) delete()
            refresh(); return
        }
        val typed = cur.toString()
        if (item.emoji) {   // the word as space would leave it, then the emoji
            finishWord(" ", correct = true)
            currentInputConnection?.commitText(item.text + " ", 1)
            noteEmoji(item.text)
            recent.lastOrNull()?.canRevert = false; justSpaced = false
        } else if (i == 0) {
            finishWord(" ", correct = false, chosen = typed)
            Brain.keptWord(typed.lowercase())
        } else {
            finishWord(" ", correct = false, chosen = item.text)
        }
        autoCaps()
        refresh()
    }

    // ---------- display ----------

    private fun autoCaps() {
        if (layer != Layer.LETTERS || shift == 2 || !wordFeatures || cur.isNotEmpty()) return
        val ic = currentInputConnection ?: return
        val ei = currentInputEditorInfo ?: return
        shift = if (ic.getCursorCapsMode(ei.inputType) != 0) 1 else 0
        userShift = false
    }

    private fun refresh() {
        strip = when {
            cur.isNotEmpty() -> {
                val typed = cur.toString(); val prev = previousWord()
                val raw = suggestions(3)
                val all = raw.map { shape(it, typed, prev) }.toMutableList()
                // A word that can go either way ("its" / "it's"): offer the other spelling too. ("" as the previous
                // word means "mid-sentence, no hint", so the alternative is spelled exactly as given.)
                val alt = raw.firstOrNull()?.let { Contractions.alternative(it, prev) }
                if (alt != null) { val a = shape(alt, typed, ""); if (a !in all) all.add(minOf(1, all.size), a) }
                // What space will turn it into (highlighted), so the bar never promises something else.
                val fix = if (fixing()) autoFixed(typed, prev).takeIf { it != typed } else null
                var list = all.filter { it != typed }.take(2)
                if (fix != null && fix !in list) list = listOf(fix) + list.take(1)
                var items = list.map { StripItem(it, main = it == fix) }
                // An emoji for the word ("pizza" → 🍕) takes the last slot; tapping it adds it after the word.
                val e = if (wordFeatures) Emoji.WORDS[(fix ?: typed).lowercase()] ?: Emoji.WORDS[typed.lowercase()] else null
                if (e != null) items = listOfNotNull(items.firstOrNull { it.main } ?: items.firstOrNull()) + StripItem(e, emoji = true)
                listOf(StripItem("“$typed”")) + items
            }
            recent.lastOrNull()?.canRevert == true -> listOf(StripItem("“${recent.last().typed}”"))
            else -> emptyList()
        }
        showAutofill()
        view?.invalidate()
    }
}
