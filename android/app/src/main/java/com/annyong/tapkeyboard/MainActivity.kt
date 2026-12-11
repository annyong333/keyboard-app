package com.annyong.tapkeyboard

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.graphics.Typeface
import android.os.Bundle
import android.provider.Settings
import android.text.InputType
import android.view.View
import android.view.inputmethod.InputMethodManager
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.Switch
import android.widget.TextView

/** The app you open from the home screen: switch the keyboard on, try it, change settings, see what it has learned. */
class MainActivity : Activity() {
    private lateinit var status: TextView
    private lateinit var stats: TextView
    private lateinit var enable: Button
    private lateinit var choose: Button

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Brain.start(this)
        val d = resources.displayMetrics.density
        val pad = (20 * d).toInt()
        val col = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(pad, pad * 2, pad, pad) }
        fun text(s: String, size: Float = 16f, bold: Boolean = false) = TextView(this).apply {
            text = s; textSize = size; if (bold) setTypeface(typeface, Typeface.BOLD)
            setPadding(0, (6 * d).toInt(), 0, (6 * d).toInt())
        }.also { col.addView(it) }

        text("Tap Keyboard", 28f, bold = true)
        text("A keyboard that learns where you actually tap. Every word you finish teaches it a little more about where your fingers land, so it gets better at reading your taps the more you use it. Everything stays on this phone: the app has no internet access at all.")
        status = text("", 16f, bold = true)
        enable = Button(this).apply { text = "1. Turn on Tap Keyboard"; setOnClickListener { startActivity(Intent(Settings.ACTION_INPUT_METHOD_SETTINGS)) } }
        col.addView(enable)
        text("Android will warn that a keyboard can see what you type. That's standard for every keyboard; this one keeps it on the phone.", 13f)
        choose = Button(this).apply { text = "2. Switch to it"; setOnClickListener { (getSystemService(INPUT_METHOD_SERVICE) as InputMethodManager).showInputMethodPicker() } }
        col.addView(choose)

        text("Try it here", 20f, bold = true)
        col.addView(EditText(this).apply {
            hint = "Type something…"; minLines = 3
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES or InputType.TYPE_TEXT_FLAG_MULTI_LINE
        })
        text("Tips: tapping space may fix a mistyped word. Tap backspace straight away, or the word in quotes above the keys, to undo it. Undo the same word twice and it's added to your dictionary.", 13f)

        text("Settings", 20f, bold = true)
        col.addView(Switch(this).apply {
            text = "Autocorrect"; textSize = 16f; isChecked = Brain.autocorrect
            setOnCheckedChangeListener { _, on -> Brain.settings.edit().putBoolean("autocorrect", on).apply() }
        })
        col.addView(Switch(this).apply {
            text = "Vibrate on each key"; textSize = 16f; isChecked = Brain.haptics
            setOnCheckedChangeListener { _, on -> Brain.settings.edit().putBoolean("haptics", on).apply() }
        })

        text("What it has learned", 20f, bold = true)
        stats = text("")
        col.addView(Button(this).apply {
            text = "Forget my tapping and start over"
            setOnClickListener {
                AlertDialog.Builder(this@MainActivity)
                    .setMessage("Forget everything it has learned about where you tap? Your settings and added words stay.")
                    .setPositiveButton("Start over") { _, _ -> Brain.resetLearning(); refresh() }
                    .setNegativeButton("Cancel", null).show()
            }
        })
        text("Version ${packageManager.getPackageInfo(packageName, 0).versionName}", 12f)
        setContentView(ScrollView(this).apply { addView(col) })
    }

    override fun onResume() { super.onResume(); refresh() }

    override fun onWindowFocusChanged(hasFocus: Boolean) { super.onWindowFocusChanged(hasFocus); if (hasFocus) refresh() }

    private fun refresh() {
        val imm = getSystemService(INPUT_METHOD_SERVICE) as InputMethodManager
        val on = imm.enabledInputMethodList.any { it.packageName == packageName }
        val current = Settings.Secure.getString(contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)?.startsWith("$packageName/") == true
        status.text = when {
            current -> "✓ Tap Keyboard is on and in use."
            on -> "Step 2: Tap Keyboard is on. Now switch to it."
            else -> "Step 1: turn on Tap Keyboard in your phone's keyboard settings."
        }
        enable.visibility = if (on) View.GONE else View.VISIBLE
        choose.visibility = if (on && !current) View.VISIBLE else View.GONE
        val words = Brain.stat("words"); val fixes = Brain.stat("corrections"); val undos = Brain.stat("undos")
        stats.text = buildString {
            append("Words typed: $words\n")
            append("Taps learned from: ${Brain.stat("learned")}\n")
            append("Autocorrections: $fixes (you undid $undos)\n")
            append("Words you've added: ${if (Brain.personal.isEmpty()) "none yet" else Brain.personal.joinToString(", ")}")
        }
    }
}
