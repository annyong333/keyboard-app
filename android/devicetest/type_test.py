"""Types on the real keyboard inside an Android emulator and checks what lands in the text box.

Finds the keyboard on screen, works out where each key is from the same layout the app uses,
taps the keys with adb, then reads the text box back. Screenshots go to devicetest/out/.
"""
import os, re, subprocess, sys, time, xml.etree.ElementTree as ET

OUT = os.path.join(os.path.dirname(__file__), "out")
os.makedirs(OUT, exist_ok=True)
PKG = "com.annyong.tapkeyboard"

def adb(*a, check=True):
    r = subprocess.run(["adb", *a], capture_output=True, text=True)
    if check and r.returncode: print(r.stdout, r.stderr); raise SystemExit("adb failed: " + " ".join(a))
    return r.stdout

def shot(name):
    with open(os.path.join(OUT, name + ".png"), "wb") as f:
        f.write(subprocess.run(["adb", "exec-out", "screencap", "-p"], capture_output=True).stdout)

def dump():
    adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
    return ET.fromstring(adb("exec-out", "cat", "/sdcard/ui.xml"))

def bounds(n):
    a, b, c, d = map(int, re.findall(r"\d+", n.get("bounds"))); return a, b, c, d

density = int(re.findall(r"\d+", adb("shell", "wm", "density"))[-1]) / 160

# same layout as Geometry.kt
def layout(W):
    side, gap, keyH, rowGap, top = 3, 6, 42, 12, 8
    keyW = (W - 2*side - 9*gap) / 10; px, py = keyW + gap, keyH + rowGap
    keys = {}
    def add(c, x, r, w): keys[c] = (x + w/2, top + r*py + keyH/2)
    for i, c in enumerate("qwertyuiop"): add(c, side + i*px, 0, keyW)
    for i, c in enumerate("asdfghjkl"): add(c, side + px/2 + i*px, 1, keyW)
    for i, c in enumerate("zxcvbnm"): add(c, side + 1.5*px + i*px, 2, keyW)
    fnW = keyW*1.33; add("<", W - side - fnW, 2, fnW)
    f2, retW = keyW*1.3, keyW*1.9
    spX = side + f2 + gap; retX = W - side - retW
    add(" ", spX, 3, retX - gap - spX)
    return keys

failures = []
def check(name, got, want):
    ok = got == want
    print(("PASS " if ok else "FAIL ") + f"{name}: got {got!r}, want {want!r}")
    if not ok: failures.append(name)

# Android can take a few seconds to notice a newly installed keyboard.
IME = f"{PKG}/.TapKeyboardService"
for _ in range(30):
    if IME in adb("shell", "ime", "list", "-a", "-s"): break
    time.sleep(2)
print("keyboards installed:", adb("shell", "ime", "list", "-a", "-s").split())
adb("shell", "ime", "enable", IME)
adb("shell", "ime", "set", f"{PKG}/.TapKeyboardService")
adb("shell", "am", "start", "-W", "-n", f"{PKG}/.MainActivity", "--activity-single-top", "--ei", "tab", "2")   # Settings tab, with "Try it here"
time.sleep(3)
shot("1-setup-screen")
root = dump()
edit = next(n for n in root.iter("node") if n.get("class") == "android.widget.EditText")
x0, y0, x1, y1 = bounds(edit)
adb("shell", "input", "tap", str((x0 + x1)//2), str((y0 + y1)//2))
time.sleep(2)
# The keyboard's own window isn't in the accessibility dump, so take its frame from the window manager,
# falling back to "full width, sitting on the bottom of the screen".
sw, sh = map(int, re.findall(r"(\d+)x(\d+)", adb("shell", "wm", "size"))[-1])
kx0, ky0, kx1, ky1 = 0, sh - int(264 * density), sw, sh
win = adb("shell", "dumpsys", "window", "windows")
m = re.search(r"Window\{[^}]*InputMethod\}.*?mFrame=\[(\d+),(\d+)\]\[(\d+),(\d+)\]", win, re.S) or     re.search(r"Window\{[^}]*InputMethod\}.*?frame=\[(\d+),(\d+)\]\[(\d+),(\d+)\]", win, re.S)
if m:
    fx0, fy0, fx1, fy1 = map(int, m.groups())
    if fy1 - fy0 >= int(200 * density): kx0, kx1, ky1 = fx0, fx1, fy1; ky0 = fy1 - int(264 * density)
# Phones with gesture navigation show a bar under the keyboard (48 dp on a Pixel); pass KB_BOTTOM_INSET_DP=48 there.
inset = int(float(os.environ.get("KB_BOTTOM_INSET_DP", "0")) * density)
ky0 -= inset; ky1 -= inset
print("keyboard on screen at", kx0, ky0, kx1, ky1)
W = (kx1 - kx0) / density
keys = layout(W)
def tap(c):
    x, y = keys[c]
    adb("shell", "input", "tap", str(int(kx0 + x*density)), str(int(ky0 + (44 + y)*density)))
    time.sleep(0.35)
def text():
    r = dump(); e = next(n for n in r.iter("node") if n.get("class") == "android.widget.EditText")
    return e.get("text")
def clear():
    for _ in range(30): tap("<")

# 1. A mistyped word gets fixed when you tap space (a skipped letter); the sentence starts with a capital.
for c in "becuse ": tap(c)
shot("2-after-becuse")
check("autocorrect fixes becuse", text(), "Because ")
# 2. Backspace straight after a correction puts back what you typed.
tap("<")
check("backspace undoes the correction", text(), "Becuse ")
clear()
# 3. A slip next to the right key is read correctly as you type ("thw" taps read as "the").
for c in "thw ": tap(c)
check("neighbour-key slip", text(), "The ")
clear()
# 4. Correctly typed words are left alone.
for c in "hello friend ": tap(c)
check("correct words left alone", text(), "Hello friend ")
shot("3-hello-friend")
# 5. Contractions get their apostrophe.
clear()
for c in "dont ": tap(c)
check("contraction gets its apostrophe", text(), "Don't ")
shot("4-dont")
# 5b. Two-word names: "apple health" becomes "Apple Health", but "an apple" stays.
clear()
for c in "i use apple health ": tap(c)
check("two-word name capitalised together", text(), "I use Apple Health ")
clear()
for c in "an apple ": tap(c)
check("apple alone stays lowercase", text(), "An apple ")
# 5c. Space hit for "n" ("a d" -> "and"), a missed space ("inthe" -> "in the"), and backspace undoing the join.
clear()
for c in "i go a d run ": tap(c)
check("space for a letter is joined", text(), "I go and run ")
clear()
for c in "inthe end ": tap(c)
check("missed space is split", text(), "In the end ")
clear()
for c in "go a d <": tap(c)
check("backspace undoes the join", text(), "Go a d ")
# 6. Backspacing over the space after a word picks the word up again, so you can finish it ("thing" -> "things").
clear()
for c in "thing <s ": tap(c)
check("backspace into the last word to fix it", text(), "Things ")
# 7. A letter fixed with backspace while typing (the keyboard learns from this fix).
clear()
for c in "thinf<g ": tap(c)
check("letter fixed with backspace", text(), "Thing ")
# 8. Undo a correction, then fix the word yourself: "fo" -> "Of", undo, back into it, make it "for".
clear()
for c in "fo ": tap(c)
check("fo is corrected", text(), "Of ")
for c in "<<<or ": tap(c)
check("undo, then fix it yourself", text(), "For ")
# 9. Undoing a correction keeps your word from then on, everywhere (names like "Mathys"); fixing that word by hand
# later takes it back out, and the correction comes back.
clear()
for c in "so frim ": tap(c)
check("frim is corrected", text(), "So from ")
tap("<")
for c in "and frim ": tap(c)
check("an undone word is kept from then on", text(), "So frim and frim ")
for c in "<<<om frim ": tap(c)
check("fixing a kept word by hand takes it back out", text(), "So frim and from from ")
for c in "the ": tap(c)

# Learning: close the keyboard, open the app's Progress tab, and read its "taps learned" number.
adb("shell", "input", "keyevent", "KEYCODE_HOME"); time.sleep(2)
adb("shell", "am", "start", "-W", "-n", f"{PKG}/.MainActivity", "--activity-single-top", "--ei", "tab", "0"); time.sleep(3)
shot("5-progress")
texts = [n.get("text") or "" for n in dump().iter("node") if n.get("text")]
print("progress screen:", texts[:12])
learned = texts[texts.index("taps learned") - 1] if "taps learned" in texts else "0"
check("it learned from the words typed", int(learned.replace(",", "") or 0) > 0, True)
# The change log is hidden until you check it's you (the emulator has no screen lock, so one tap shows it).
# Scroll down to its button, tap it, then scroll until the log is on screen (screens differ in size).
found = shown = leaked = False
for _ in range(10):
    nodes = [n for n in dump().iter("node") if n.get("text")]
    texts = [n.get("text") for n in nodes]
    if not shown:
        if any(t.lower().startswith("frim → from") for t in texts): leaked = True
        b = next((n for n in nodes if n.get("text") == "Show what it learned"), None)
        if b is not None:
            x0, y0, x1, y1 = bounds(b); adb("shell", "input", "tap", str((x0 + x1)//2), str((y0 + y1)//2)); time.sleep(1.5)
            shown = True; continue
    if any(t.lower().startswith("frim → from") and "undone" in t for t in texts): found = True; break
    adb("shell", "input", "swipe", str(sw // 2), str(sh * 3 // 4), str(sw // 2), str(sh // 4), "300"); time.sleep(1)
shot("5b-progress-log")
check("change log hidden until you ask", leaked or not shown, False)
check("change log shows the undone correction", found, True)
# The other tabs open without crashing.
for name, tab in (("6-practice", "1"), ("7-settings", "2")):
    adb("shell", "am", "start", "-W", "-n", f"{PKG}/.MainActivity", "--activity-single-top", "--ei", "tab", tab); time.sleep(2); shot(name)

crash = adb("logcat", "-d", "-b", "crash", check=False)
check("no crashes", PKG in crash, False)
if PKG in crash: print(crash[-3000:])
sys.exit(1 if failures else 0)
