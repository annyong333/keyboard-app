package com.annyong.tapkeyboard

import android.app.KeyguardManager
import android.content.Intent
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.provider.Settings
import android.text.InputType
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/** The app you open from the home screen: Progress, Practice and Settings tabs, like the iPhone app. */
class MainActivity : ComponentActivity() {
    companion object {
        const val EXTRA_TAB = "tab"
        const val TAB_PROGRESS = 0
        const val TAB_PRACTICE = 1
        const val TAB_SETTINGS = 2
        val BRAND = Color(0xFF5C3DCC)
    }

    private var tab by mutableIntStateOf(TAB_PROGRESS)
    private val practice = PracticeState()   // kept here so switching tabs doesn't lose your practice session
    /** Bumped whenever the app comes back to the front, so the screens re-read what the keyboard recorded. */
    private var version by mutableIntStateOf(0)

    /** The change log and learned words show real words you typed, so they stay hidden until the phone's fingerprint,
     *  face or screen lock says it's you, and hide again when the app leaves the screen. */
    private var unlocked by mutableStateOf(false)
    private var checking = false   // the lock screen is up (which takes the app off screen; that mustn't hide them again)
    private val confirm = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        checking = false; if (it.resultCode == RESULT_OK) unlocked = true
    }

    private fun unlock() {
        val km = getSystemService(KeyguardManager::class.java)
        if (km == null || !km.isDeviceSecure) { unlocked = true; return }   // no screen lock: nothing to check against
        val title = "Show what Thumbprint learned"
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            val i = km.createConfirmDeviceCredentialIntent(title, null)
            if (i == null) unlocked = true else { checking = true; confirm.launch(i) }
            return
        }
        val b = BiometricPrompt.Builder(this).setTitle(title).setSubtitle("The words you typed and what it learned from them")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R)
            b.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL)
        else @Suppress("DEPRECATION") b.setDeviceCredentialAllowed(true)
        checking = true
        b.build().authenticate(CancellationSignal(), mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult?) { checking = false; unlocked = true }
            override fun onAuthenticationError(code: Int, msg: CharSequence?) { checking = false }
        })
    }

    override fun onStop() { super.onStop(); if (!checking) unlocked = false }

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()   // lets the screens know when the keyboard is up (to hide the tab bar, like the iPhone app)
        super.onCreate(savedInstanceState)
        Brain.start(this)
        tab = intent.getIntExtra(EXTRA_TAB, TAB_PROGRESS)
        setContent {
            @OptIn(ExperimentalLayoutApi::class) val typing = WindowInsets.isImeVisible
            val dark = isSystemInDarkTheme()
            MaterialTheme(colorScheme = if (dark) darkColorScheme(primary = Color(0xFFA68CFF)) else lightColorScheme(primary = BRAND)) {
                Scaffold(bottomBar = {
                    if (!typing) NavigationBar {
                        NavigationBarItem(tab == TAB_PROGRESS, { tab = TAB_PROGRESS }, { Icon(Icons.Filled.Info, null) }, label = { Text("Progress") })
                        NavigationBarItem(tab == TAB_PRACTICE, { tab = TAB_PRACTICE }, { Icon(Icons.Filled.Edit, null) }, label = { Text("Practice") })
                        NavigationBarItem(tab == TAB_SETTINGS, { tab = TAB_SETTINGS }, { Icon(Icons.Filled.Settings, null) }, label = { Text("Settings") })
                    }
                }) { pad ->
                    Box(Modifier.padding(pad).imePadding().fillMaxSize()) {
                        val v = version
                        when (tab) {
                            TAB_PROGRESS -> ProgressScreen(v, unlocked, ::unlock)
                            TAB_PRACTICE -> PracticeScreen(practice)
                            else -> SettingsScreen(v) { version++ }
                        }
                    }
                }
            }
        }
    }

    // The keyboard's thumbprint button opens the app on its Settings tab.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.hasExtra(EXTRA_TAB)) tab = intent.getIntExtra(EXTRA_TAB, tab)
    }

    override fun onResume() { super.onResume(); version++ }
    override fun onWindowFocusChanged(hasFocus: Boolean) { super.onWindowFocusChanged(hasFocus); if (hasFocus) version++ }
}

// ---------- shared bits ----------

@Composable
private fun Title(s: String) = Text(s, style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold,
    modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 24.dp, bottom = 8.dp))

/** A titled group, like a section in the iPhone app's lists. */
@Composable
private fun section(header: String? = null, footer: String? = null, content: @Composable () -> Unit) {
    run {
        Column(Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
            if (header != null) Text(header.uppercase(), style = MaterialTheme.typography.labelMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(start = 4.dp, bottom = 6.dp))
            Card(Modifier.fillMaxWidth()) { Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) { content() } }
            if (footer != null) Text(footer, style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.padding(start = 4.dp, top = 6.dp, end = 4.dp))
        }
    }
}

@Composable
private fun Secondary(s: String) = Text(s, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)

private fun percent(v: Double?) = v?.let { "${Math.round(it * 100)}%" } ?: "–"

/** A simple line chart of values (0-100) over days, with the y axis running from [lo] to [hi]. */
@Composable
private fun DayChart(points: List<Pair<Long, Double>>, lo: Double, hi: Double, brand: Color) {
    val grid = MaterialTheme.colorScheme.outlineVariant
    val label = MaterialTheme.colorScheme.onSurfaceVariant
    val tm = rememberTextMeasurer()
    Canvas(Modifier.fillMaxWidth().height(170.dp)) {
        val left = 40.dp.toPx(); val bottom = size.height - 6.dp.toPx(); val top = 8.dp.toPx(); val right = size.width - 8.dp.toPx()
        fun y(v: Double) = (bottom - (v.coerceIn(lo, hi) - lo) / (hi - lo) * (bottom - top)).toFloat()
        val step = if (hi - lo >= 40) 10.0 else 5.0   // round labels: 50, 60, … or 80, 85, …
        var v = lo
        while (v <= hi + 1e-9) {
            drawLine(grid, Offset(left, y(v)), Offset(right, y(v)), 1f)
            drawLabel(tm, "${v.toInt()}%", Offset(0f, y(v) - 8.dp.toPx()), label)
            v += step
        }
        if (points.isEmpty()) return@Canvas
        val t0 = points.first().first; val t1 = points.last().first
        fun x(t: Long) = if (t1 == t0) (left + right) / 2 else left + (t - t0).toFloat() / (t1 - t0) * (right - left)
        val path = Path()
        points.forEachIndexed { i, (t, v) -> if (i == 0) path.moveTo(x(t), y(v)) else path.lineTo(x(t), y(v)) }
        drawPath(path, brand, style = Stroke(2.5.dp.toPx()))
        for ((t, v) in points) drawCircle(brand, 4.dp.toPx(), Offset(x(t), y(v)))
    }
}

private fun DrawScope.drawLabel(tm: TextMeasurer, s: String, at: Offset, color: Color, size: Int = 11, bold: Boolean = false) =
    drawText(tm, s, at, TextStyle(color = color, fontSize = size.sp, fontWeight = if (bold) FontWeight.Medium else FontWeight.Normal))

// ---------- Progress ----------

@Composable
private fun ProgressScreen(version: Int, unlocked: Boolean, unlock: () -> Unit) {
    val ctx = LocalContext.current
    val keys = remember(version) { Insights.keys }
    val problems = remember(version) { Insights.problemKeys(keys) }
    val adjusted = remember(version) { Insights.adjusted(keys) }
    val days = remember(version) { Insights.days }
    val brand = MaterialTheme.colorScheme.primary
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        Title("Progress")
        if (Insights.words == 0) {
            section {
                Text("Nothing learned yet", fontWeight = FontWeight.SemiBold)
                Text(if (keyboardState(ctx) == KeyboardState.IN_USE) "Type a few sentences with Thumbprint, then come back to see what it has learned."
                     else "Turn on Thumbprint in the Settings tab, type a few sentences with it, then come back to see what it has learned.")
            }
            return@Column
        }
        section(footer = "“Right first time” means no autocorrect fix was needed. “Fixes kept” counts autocorrect changes you didn't undo.") {
            Row { Stat("%,d".format(Insights.learned), "taps learned", brand); Stat("%,d".format(Insights.words), "words typed", brand) }
            Row { Stat(percent(Insights.cleanRate), "words right first time", brand); Stat(percent(Insights.autocorrectKept), "of fixes kept", brand) }
        }
        if (days.isNotEmpty()) section("Accuracy by day") {
            DayChart(days.map { it.date to it.clean * 100 }, 50.0, 100.0, brand)
            Secondary("Share of words typed right first time, for days with at least 5 words. It should rise as Thumbprint learns your taps.")
        }
        section("Where you tap") {
            Heatmap(keys, problems.map { it.c }.toSet(), brand)
            Secondary("Small dots are your recent taps. The big dot is where Thumbprint has learned you aim for that key, which is how it reads your taps. Orange keys are the ones you miss most.")
        }
        if (problems.isNotEmpty()) section("Keys you miss most") {
            for (k in problems) KeyRow(k.c) {
                Text("Missed ${k.errors} of ${k.taps} taps (${percent(k.errorRate)})")
                k.driftWords?.let { Secondary("You tend to hit it $it.") }
            }
        }
        if (adjusted.isNotEmpty()) section("What it has adjusted") {
            for (k in adjusted.take(8)) KeyRow(k.c) {
                Text("You hit it ${k.driftWords}, so Thumbprint now reads taps there as ${k.c.uppercaseChar()}.")
            }
        }
        val changes = remember(version) { Insights.changes }
        val personal = Insights.personal
        if (!unlocked && (changes.isNotEmpty() || personal.isNotEmpty())) section("What it learned from your typing",
            footer = "The words autocorrect changed, the fixes you made, and the words it added to your dictionary. Hidden until you check it's you.") {
            Button(onClick = unlock) { Text("Show what it learned") }
        }
        if (unlocked && changes.isNotEmpty()) section("Recent changes",
            footer = "Words autocorrect changed, you picked from the suggestions, or fixed with backspace, and what Thumbprint learned from each. Kept only on this phone, and not in password, email or web-address boxes.") {
            for (c in changes.take(50)) {
                val (title, detail) = Insights.describe(c)
                Column {
                    Text(title, fontWeight = FontWeight.SemiBold)
                    Secondary(detail)
                }
            }
        }
        if (unlocked && personal.isNotEmpty()) section("Words it added to your dictionary",
            footer = "Words you kept by undoing a correction or tapping them in quotes. Autocorrect leaves them alone now; fix one by hand and it’s taken back out.") {
            Text(personal.sorted().joinToString(", "))
        }
        Spacer(Modifier.height(16.dp))
    }
}

@Composable
private fun androidx.compose.foundation.layout.RowScope.Stat(value: String, label: String, brand: Color) {
    Column(Modifier.weight(1f)) {
        Text(value, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold, color = brand)
        Secondary(label)
    }
}

@Composable
private fun KeyRow(c: Char, content: @Composable () -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(c.uppercaseChar().toString(), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold, modifier = Modifier.width(32.dp))
        Column { content() }
    }
}

/** The letter keys, with a dot for each of your recent taps and a marker where the keyboard has learned you aim. */
@Composable
private fun Heatmap(keys: List<Insights.KeyInfo>, highlight: Set<Char>, brand: Color) {
    val keyFill = MaterialTheme.colorScheme.surface
    val label = MaterialTheme.colorScheme.onSurfaceVariant
    val tm = rememberTextMeasurer()
    val byChar = keys.associateBy { it.c }
    val recent = remember(keys) { ('a'..'z').associateWith { Insights.recent(it) } }
    Canvas(Modifier.fillMaxWidth().height(150.dp)) {
        val g = Geometry.of(size.width / density)
        val s = density
        for (k in g.keys) {
            val c = k.ch ?: continue
            if (k.kind != Kind.LETTER) continue
            val l = k.x * s; val t = (k.y - g.top) * s
            drawRoundRect(keyFill, Offset(l, t), Size(k.w * s, k.h * s), CornerRadius(6 * s))
            if (c in highlight) drawRoundRect(Color(0xFFFF9500), Offset(l, t), Size(k.w * s, k.h * s), CornerRadius(6 * s), style = Stroke(2 * s))
            drawLabel(tm, c.uppercaseChar().toString(), Offset(l + k.w * s / 2 - 4 * s, t + 1 * s), label, 12, bold = true)
            for (p in recent[c] ?: emptyList()) {
                val x = (k.cx + p[0] * g.px) * s; val y = (k.cy - g.top + p[1] * g.py) * s
                drawCircle(brand.copy(alpha = 0.35f), 2.5f * s, Offset(x, y))
            }
            val info = byChar[c]
            if (info != null && info.taps > 0) {
                val x = (k.cx + info.dx * g.px).toFloat() * s; val y = (k.cy - g.top + info.dy * g.py).toFloat() * s
                drawCircle(brand, 4.5f * s, Offset(x, y))
                drawCircle(Color.White, 4.5f * s, Offset(x, y), style = Stroke(1.5f * s))
            }
        }
    }
}

// ---------- Practice ----------

private class PracticeResult(val typed: String, val score: Practice.Score)

/** The Practice tab's state, owned by the activity so it survives switching tabs. */
private class PracticeState {
    var index by mutableIntStateOf(Practice.phrases.indices.random())
    var typed by mutableStateOf("")
    var last by mutableStateOf<PracticeResult?>(null)
    val session = mutableStateListOf<PracticeResult>()
    var history by mutableStateOf(loadPracticeHistory())
}

private fun loadPracticeHistory(): List<Triple<Long, Int, Int>> = runCatching {
    val a = JSONArray(Brain.settings.getString("practiceLetters", "[]"))
    (0 until a.length()).map { val o = a.getJSONObject(it); Triple(o.getLong("t"), o.getInt("right"), o.getInt("total")) }
}.getOrDefault(emptyList())

private fun savePracticeHistory(h: List<Triple<Long, Int, Int>>) {
    val a = JSONArray()
    for ((t, r, n) in h.takeLast(2000)) a.put(JSONObject().put("t", t).put("right", r).put("total", n))
    Brain.settings.edit().putString("practiceLetters", a.toString()).apply()
}

@Composable
private fun PracticeScreen(st: PracticeState) {
    val ctx = LocalContext.current
    var index by st::index
    var typed by st::typed
    var last by st::last
    val session = st.session
    var history by st::history
    val box = remember {
        // A plain Android text box, marked "no suggestions", so Thumbprint turns autocorrect off here and each letter is
        // scored on what your taps typed (Compose's own text field can't ask for that).
        EditText(ctx).apply {
            hint = "Tap here and type it with Thumbprint"
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
            imeOptions = EditorInfo.IME_ACTION_DONE
            setText(st.typed)
            addTextChangedListener(object : android.text.TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
                override fun afterTextChanged(s: android.text.Editable?) { st.typed = s?.toString() ?: "" }
            })
        }
    }
    fun next() {
        box.setText("")
        var n = index
        while (n == index) n = Practice.phrases.indices.random()
        index = n
    }
    fun check() {
        if (typed.isBlank()) return
        val s = Practice.score(Practice.phrases[index], typed)
        val r = PracticeResult(typed, s)
        last = r; session.add(r)
        history = history + Triple(System.currentTimeMillis(), maxOf(0, s.total - s.mistakes), s.total)
        savePracticeHistory(history)
        next()
    }
    box.setOnEditorActionListener { _, action, _ -> if (action == EditorInfo.IME_ACTION_DONE) { check(); true } else false }
    val brand = MaterialTheme.colorScheme.primary

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        Title("Practice")
        section("Type this", footer = "Use the Thumbprint keyboard. Autocorrect is off here, so the score shows how well Thumbprint reads your taps. Type at your normal speed and don't fix mistakes.") {
            Text(Practice.phrases[index], style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.SemiBold)
            AndroidView({ box }, Modifier.fillMaxWidth())
            Row(verticalAlignment = Alignment.CenterVertically) {
                Button(::check, enabled = typed.isNotBlank()) { Text("Check") }
                Spacer(Modifier.weight(1f))
                TextButton(::next) { Text("Skip") }
            }
        }
        last?.let { r ->
            val s = r.score
            section("Last phrase") {
                Text(if (s.mistakes == 0) "Every letter right" else "${s.mistakes} letter${if (s.mistakes == 1) "" else "s"} wrong out of ${s.total} (${s.percent}% right)",
                    fontWeight = FontWeight.SemiBold, color = if (s.mistakes == 0) Color(0xFF34C759) else Color(0xFFFF9500))
                if (s.mistakes > 0) {
                    Text(highlighted(r.typed, s.wrongTyped), fontFamily = FontFamily.Monospace)
                    if (s.missed.isNotEmpty()) Secondary("Meant to type: " + Practice.tally(s.missed))
                }
            }
        }
        if (session.isNotEmpty()) section("This session") {
            val total = session.sumOf { it.score.total }; val wrong = session.sumOf { it.score.mistakes }
            Text("${session.size} phrase${if (session.size == 1) "" else "s"} · $wrong of $total letters wrong (${if (total > 0) maxOf(0, total - wrong) * 100 / total else 0}% right)")
            val missed = session.flatMap { it.score.missed }
            if (missed.isNotEmpty()) Secondary("Letters you missed: " + Practice.tally(missed))
        }
        val daily = history.groupBy { startOfDay(it.first) }.map { (day, es) ->
            day to es.sumOf { it.second }.toDouble() / maxOf(1, es.sumOf { it.third }) * 100
        }.sortedBy { it.first }
        if (daily.size >= 2) section("Letters right, by day") { DayChart(daily, 80.0, 100.0, brand) }
        Spacer(Modifier.height(16.dp))
    }
}

private fun startOfDay(t: Long): Long = Calendar.getInstance().apply {
    timeInMillis = t; set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
}.timeInMillis

/** What you typed, with the wrong letters in red. */
private fun highlighted(typed: String, wrong: Set<Int>): AnnotatedString = buildAnnotatedString {
    var k = 0
    for (ch in typed) {
        if (Practice.isLetter(ch)) {
            if (k in wrong) withStyle(SpanStyle(color = Color.Red, fontWeight = FontWeight.Bold)) { append(ch) } else append(ch)
            k++
        } else append(ch)
    }
}

// ---------- Settings ----------

private enum class KeyboardState { OFF, ON, IN_USE }

private fun keyboardState(ctx: android.content.Context): KeyboardState {
    val imm = ctx.getSystemService(InputMethodManager::class.java)
    val on = imm.enabledInputMethodList.any { it.packageName == ctx.packageName }
    val current = Settings.Secure.getString(ctx.contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)?.startsWith("${ctx.packageName}/") == true
    return when { current -> KeyboardState.IN_USE; on -> KeyboardState.ON; else -> KeyboardState.OFF }
}

@Composable
private fun SettingsScreen(version: Int, changed: () -> Unit) {
    val ctx = LocalContext.current
    val state = remember(version) { keyboardState(ctx) }
    var theme by remember(version) { mutableStateOf(Brain.theme.id) }
    var autocorrect by remember(version) { mutableStateOf(Brain.autocorrect) }
    var haptics by remember(version) { mutableStateOf(Brain.haptics) }
    var confirmReset by remember { mutableStateOf(false) }
    val brand = MaterialTheme.colorScheme.primary

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
        Title("Thumbprint")
        section("Turn on Thumbprint", footer = "Android warns that a keyboard can see what you type. That's standard for every keyboard; this one keeps it on the phone.") {
            when (state) {
                KeyboardState.IN_USE -> Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Filled.CheckCircle, null, tint = brand); Spacer(Modifier.width(8.dp))
                    Text("Thumbprint is on and in use.", fontWeight = FontWeight.SemiBold)
                }
                KeyboardState.ON -> {
                    Text("Step 2: Thumbprint is on. Now switch to it.")
                    Button({ ctx.getSystemService(InputMethodManager::class.java).showInputMethodPicker() }) { Text("Switch to Thumbprint") }
                }
                KeyboardState.OFF -> {
                    Text("Step 1: turn on Thumbprint in your phone's keyboard settings.")
                    Button({ ctx.startActivity(Intent(Settings.ACTION_INPUT_METHOD_SETTINGS)) }) { Text("Turn on Thumbprint") }
                }
            }
        }
        if (state == KeyboardState.IN_USE) section("Try it here") {
            val tryBox = remember {
                EditText(ctx).apply {
                    hint = "Type something…"; minLines = 2
                    inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES or InputType.TYPE_TEXT_FLAG_MULTI_LINE
                }
            }
            AndroidView({ tryBox }, Modifier.fillMaxWidth())
        }
        section {
            Text("A keyboard that learns where you actually tap. Every word you finish teaches it a little more about where your fingers land, so it reads your taps better the more you use it.")
        }
        section("Keyboard theme", footer = "Shows the next time the keyboard opens. Tap the thumbprint at the top left of the keyboard to come back here.") {
            for (t in Theme.ALL) ThemeRow(t, selected = theme == t.id, brand = brand) {
                theme = t.id; Brain.settings.edit().putString("theme", t.id).apply()
            }
        }
        section(footer = "Tapping space may fix a mistyped word. Tap backspace straight away, or the word in quotes above the keys, to undo it. Undo it and the word is added to your dictionary, so it's left alone from then on.") {
            SwitchRow("Autocorrect", autocorrect, brand) { autocorrect = it; Brain.settings.edit().putBoolean("autocorrect", it).apply() }
            SwitchRow("Vibrate on each key", haptics, brand) { haptics = it; Brain.settings.edit().putBoolean("haptics", it).apply() }
        }
        section(footer = "Starts learning your taps from scratch. Your settings and added words stay.") {
            OutlinedButton({ confirmReset = true }, colors = ButtonDefaults.outlinedButtonColors(contentColor = Color(0xFFFF3B30))) {
                Text("Forget what it has learned")
            }
        }
        section("Privacy") {
            Text("Thumbprint has no internet access at all. Everything it learns stays on this phone.")
            Secondary("Version ${ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName}")
        }
        Spacer(Modifier.height(16.dp))
    }
    if (confirmReset) AlertDialog(
        onDismissRequest = { confirmReset = false },
        title = { Text("Forget everything Thumbprint has learned about your taps?") },
        confirmButton = { TextButton({ Brain.resetLearning(); confirmReset = false; changed() }) { Text("Forget it", color = Color(0xFFFF3B30)) } },
        dismissButton = { TextButton({ confirmReset = false }) { Text("Cancel") } },
    )
}

@Composable
private fun SwitchRow(label: String, on: Boolean, brand: Color, set: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth().clickable { set(!on) }, verticalAlignment = Alignment.CenterVertically) {
        Text(label, Modifier.weight(1f))
        Switch(on, set, colors = SwitchDefaults.colors(checkedTrackColor = brand))
    }
}

/** One theme in the picker: a small sample of the keyboard in its light and dark colours. */
@Composable
private fun ThemeRow(t: Theme, selected: Boolean, brand: Color, pick: () -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick = pick).padding(vertical = 2.dp), verticalAlignment = Alignment.CenterVertically) {
        ThemeSample(t.light); Spacer(Modifier.width(8.dp)); ThemeSample(t.dark); Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(t.name, fontWeight = FontWeight.SemiBold)
            Secondary(t.blurb)
        }
        if (selected) Icon(Icons.Filled.CheckCircle, "Selected", tint = brand, modifier = Modifier.size(26.dp))
    }
}

private fun col(v: Long) = Color(rgba(v))

@Composable
private fun ThemeSample(p: Palette) {
    val bg = if (p.bg.size >= 2) Brush.linearGradient(p.bg.map(::col)) else Brush.linearGradient(listOf(col(p.bg[0]), col(p.bg[0])))
    Column(Modifier.background(bg, RoundedCornerShape(6.dp)).padding(5.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) { repeat(4) { Box(Modifier.size(8.dp, 10.dp).background(col(p.key), RoundedCornerShape(2.dp))) } }
        Row(horizontalArrangement = Arrangement.spacedBy(3.dp)) {
            Box(Modifier.size(8.dp, 10.dp).background(col(p.fn), RoundedCornerShape(2.dp)))
            Box(Modifier.size(13.dp, 10.dp).background(col(p.key), RoundedCornerShape(2.dp)))
            Box(Modifier.size(13.dp, 10.dp).background(col(p.ret), RoundedCornerShape(2.dp)))
        }
    }
}
