import UIKit

/// The keyboard. Each tap is read using the key zones it has learned from you. Tapping space (or punctuation)
/// finishes a word, and autocorrect may swap it for the dictionary word your taps fit best. Backspace straight after
/// a correction undoes it. Once you've moved on from a word, its taps are lined up with the word you kept and the
/// keyboard learns from them. A word where you undid the correction teaches nothing. Same behaviour as Android.
/// A tap you backspaced over: the letter it was read as, and the letter you typed in its place.
struct Fix { let tap: Tap; let was: Character; let meant: Character }

final class KeyboardViewController: UIInputViewController, KeyboardHost {
    /// A finished word, kept until the next one so it can still be undone.
    private final class Word {
        let taps: [Tap], typed: String, shown: String, sep: String, corrected: Bool
        /// What backspace puts back: what you typed, with its apostrophe if it needs one ("im" → "I'm").
        let revertTo: String
        /// Taps you backspaced over and retyped as another letter.
        let fixes: [Fix]
        /// The word before it (nil at the start of a sentence), and its change-log entry if it has one.
        let prev: String?, changeId: Int?
        var canRevert: Bool, reverted = false, settled = false
        init(taps: [Tap], typed: String, shown: String, sep: String, corrected: Bool, revertTo: String, fixes: [Fix],
             prev: String?, changeId: Int?) {
            self.taps = taps; self.typed = typed; self.shown = shown; self.sep = sep; self.corrected = corrected
            self.revertTo = revertTo; self.fixes = fixes; self.prev = prev; self.changeId = changeId; canRevert = corrected
        }
    }

    private let brain = Brain.shared
    private let kv = KeyboardView()
    private var cur = ""                 // the word being typed, as shown (with capitals)
    private var curTaps: [Tap] = []
    private var undone: [Int: (Tap, Character)] = [:]   // taps you backspaced over in this word, by position
    private var curFixes: [Fix] = []                    // ...and the letter you retyped in their place
    private var resumed: Word?                          // the finished word you backspaced into, now being fixed
    private var glued = false            // the word started right after a letter or number, so it's only part of a word
    private var recent: [Word] = []
    private var justSpaced = false
    private var lastSpace = Date.distantPast
    private var lastShiftTap = Date.distantPast
    private let plainModel = TapModel()
    private var plainCache: [Double: Params] = [:]

    private(set) var layer: Layer = .letters
    private(set) var shift = 0           // 0 off, 1 next letter only, 2 caps lock
    private var userShift = false        // shift is on because you pressed it (not because a sentence starts)
    private var capByHand = false        // the word being typed started with a capital you pressed shift for
    private(set) var strip: [StripItem] = []
    var globe: Bool { needsInputModeSwitchKey }
    var dot: Bool { literalField }
    private(set) var emojiTab = 0
    private var shownRecent: [String] = []   // "recently used" as it was when the tab opened (so it doesn't shuffle under your finger)

    func geometry(_ w: Double) -> Geometry {
        layer == .emoji ? Geometry.emoji(w, emojiTab == 0 ? shownRecent : Emoji.tabs[emojiTab - 1].list)
            : Geometry.of(w, layer, globe: globe, dot: dot)
    }

    /// Emoji you've picked, most recent first, topped up with the usual favourites to fill the tab.
    private var recentEmoji: [String] {
        let saved = UserDefaults.standard.stringArray(forKey: "recentEmoji") ?? []
        return Array((saved + Emoji.starter.filter { !saved.contains($0) }).prefix(Emoji.perPage))
    }

    private func noteEmoji(_ e: String) {
        let saved = (UserDefaults.standard.stringArray(forKey: "recentEmoji") ?? []).filter { $0 != e }
        UserDefaults.standard.set(Array(([e] + saved).prefix(Emoji.perPage)), forKey: "recentEmoji")
    }

    func onEmoji() {
        if layer == .emoji { layer = .letters; autoCaps() }
        else { layer = .emoji; emojiTab = 0; shownRecent = recentEmoji }
        refresh()
    }
    private(set) var theme = Theme.named(nil)
    var dark: Bool { textDocumentProxy.keyboardAppearance == .dark || traitCollection.userInterfaceStyle == .dark }

    /// Off in password, email and web-address fields, and wherever the app turns autocorrection off.
    /// A field for addresses, passwords or numbers rather than words: it gets a full-stop key, since double-space
    /// doesn't type one there. Fields that only turn autocorrect off (lots of chat and search boxes) aren't one of
    /// these, so the everyday keyboard keeps its plain bottom row.
    private var literalField: Bool {
        let p = textDocumentProxy
        if p.isSecureTextEntry == true { return true }
        switch p.keyboardType ?? .default {
        case .emailAddress, .URL, .webSearch, .numberPad, .phonePad, .decimalPad, .asciiCapableNumberPad: return true
        default: return false
        }
    }

    /// A username, email or one-time-code box, where a password manager could fill it in. iOS only lets its own
    /// keyboard show AutoFill (with 1Password and saved passwords), so the bar offers a button that switches to it.
    private var loginField: Bool {
        let p = textDocumentProxy
        if p.keyboardType == .emailAddress { return true }
        let t: UITextContentType? = p.textContentType ?? nil
        guard let type = t else { return false }
        return [.username, .password, .newPassword, .oneTimeCode, .emailAddress].contains(type)
    }
    /// The bar is showing the passwords button.
    private var showingPasswords = false

    private var wordFeatures: Bool {
        let p = textDocumentProxy
        if p.isSecureTextEntry == true || p.autocorrectionType == .no { return false }
        switch p.keyboardType ?? .default {
        case .emailAddress, .URL, .webSearch, .numberPad, .phonePad, .decimalPad, .asciiCapableNumberPad, .twitter: return false
        default: return true
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        kv.host = self
        kv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(kv)
        NSLayoutConstraint.activate([
            kv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            kv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            kv.topAnchor.constraint(equalTo: view.topAnchor),
            kv.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        let h = view.heightAnchor.constraint(equalToConstant: KeyboardView.stripH + Geometry.of(375).height)
        h.priority = UILayoutPriority(999)
        h.isActive = true
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Names in your contacts and your text shortcuts count as known words.
        requestSupplementaryLexicon { [weak self] lex in
            let words = lex.entries.flatMap { $0.documentText.lowercased().split { !$0.isLetter }.map(String.init) }
            // Contacts' entries are the name itself; text shortcuts' aren't ("omw" → "On my way!").
            let names = lex.entries.filter { $0.userInput == $0.documentText }
                .flatMap { $0.documentText.split { !$0.isLetter }.map(String.init) }
            DispatchQueue.main.async { self?.brain.addLexicon(words, names: names) }
        }
        dictation.onChange = { [weak self] in self?.kv.setNeedsDisplay() }
        dictation.onDone = { [weak self] in self?.typeVoice($0) }
        dictation.onFail = { [weak self] in self?.showHint($0) }
        brain.checkReset()
        theme = Theme.named(Store.shared?.string(forKey: "theme"))
        startField()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // iOS delays touches near the screen edges while it checks for system gestures; keys need them at once.
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false }
        if mic && hasFullAccess && Dictation.allowed { dictation.prepare(in: view) }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        dictation.close()
        settle(keep: 0)
        brain.save()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        // The cursor moved away from the word being typed (you tapped elsewhere in the text): let it go as typed.
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let tail = String(before.reversed().prefix { $0.isLetter || $0 == "'" || $0 == "’" }.reversed())
        let lagging = !tail.isEmpty && cur.hasPrefix(tail)   // some apps report the text a beat late
        if !cur.isEmpty && !before.hasSuffix(cur) && !lagging {
            cur = ""; curTaps = []; undone = [:]; curFixes = []; resumed = nil
            recent.forEach { $0.canRevert = false }
        }
        if cur.isEmpty { autoCaps() }
        refresh()
    }

    /// Fields that only ever take numbers, whatever keyboard they ask for: a code texted to you, a card number,
    /// its expiry and security code, a birthday. They get the number pad.
    private var numbersOnly: Bool {
        guard let t: UITextContentType = textDocumentProxy.textContentType ?? nil else { return false }
        var types: [UITextContentType] = [.oneTimeCode, .creditCardNumber]
        if #available(iOSApplicationExtension 17.0, *) {
            types += [.creditCardSecurityCode, .creditCardExpiration, .creditCardExpirationMonth, .creditCardExpirationYear,
                      .birthdate, .birthdateDay, .birthdateMonth, .birthdateYear]
        }
        return types.contains(t)
    }

    private func startField() {
        cur = ""; curTaps = []; undone = [:]; curFixes = []; resumed = nil; justSpaced = false
        recent.forEach { $0.canRevert = false }
        switch textDocumentProxy.keyboardType ?? .default {
        case .numberPad, .phonePad, .decimalPad, .asciiCapableNumberPad: layer = .numpad
        case .numbersAndPunctuation: layer = .sym1
        default: layer = numbersOnly ? .numpad : .letters
        }
        shift = 0
        autoCaps()
        refresh()
    }

    // MARK: taps

    func onTap(_ x: Double, _ y: Double, _ w: Double) -> Key? {
        let g = geometry(w)
        let std = g.standardHit(x, y)
        var key = std
        if layer == .letters && std.kind != .fn {
            let prev = cur.last.map { Character($0.lowercased()) } ?? " "
            let k = TapModel.decode(g, brain.model.params(Geometry.of(w)), x, y, prev: prev)
            if k.kind != .fn { key = k }
        }
        handle(key, Tap(x: x, y: y, w: w))
        return key
    }

    private func handle(_ k: Key, _ tap: Tap) {
        let proxy = textDocumentProxy
        switch k.kind {
        case .letter:
            var s = String(k.ch!)
            if cur.isEmpty { capByHand = shift > 0 && userShift }
            if shift > 0 { s = s.uppercased() }
            if shift == 1 { shift = 0 }
            justSpaced = false
            recent.forEach { $0.canRevert = false }
            if cur.isEmpty { glued = Autocorrect.continuesWord(proxy.documentContextBeforeInput ?? "") }
            proxy.insertText(s)
            // Retyping a letter you just backspaced over: the old tap was meant for this letter.
            if let u = undone.removeValue(forKey: cur.count), let now = k.ch, now != u.1 { curFixes.append(Fix(tap: u.0, was: u.1, meant: now)) }
            cur += s; curTaps.append(tap)
        case .space:
            if layer == .sym1 || layer == .sym2 { layer = .letters }   // space ends a run of symbols, like Apple's keyboard
            // Two quick taps of space after a word: "word " becomes "word. ", like Apple's keyboard.
            let now = Date()
            let before = proxy.documentContextBeforeInput ?? ""
            if cur.isEmpty && justSpaced && !literalField && now.timeIntervalSince(lastSpace) < 0.45 && before.hasSuffix(" "),
               let c = before.dropLast().last, c.isLetter || c.isNumber || c == "'" || c == "\"" || c == ")" {
                proxy.deleteBackward(); proxy.insertText(". ")
                recent.last?.canRevert = false
                justSpaced = false; lastSpace = .distantPast
                autoCaps()
                break
            }
            lastSpace = now
            if !cur.isEmpty { finishWord(sep: " ", correct: true) } else { proxy.insertText(" "); justSpaced = false }
            autoCaps()
        case .sym:
            let s = k.out!
            let endsSentence = [".", ",", "?", "!", ":", ";"].contains(s)
            let prevChar = proxy.documentContextBeforeInput?.last
            if !cur.isEmpty && endsSentence { finishWord(sep: s, correct: true) }
            else if !cur.isEmpty { finishWord(sep: s, correct: false) }      // apostrophe, hyphen and the like: keep the word as typed
            else if justSpaced && endsSentence {                               // "word ." becomes "word. "
                proxy.deleteBackward(); proxy.insertText(s + " ")
                recent.last?.canRevert = false
            } else { proxy.insertText(s) }
            justSpaced = false
            // Back to letters straight after an apostrophe or a punctuation mark, except inside a number
            // ("3.5", "1,000", "10:30") where more digits follow.
            if (layer == .sym1 || layer == .sym2) && (s == "'" || (endsSentence && !(prevChar?.isNumber ?? false))) { layer = .letters }
            if layer == .emoji { noteEmoji(s) }
            autoCaps()
        case .fn:
            switch k.id {
            case "shift":
                // one tap: next letter only; two quick taps: caps lock; tap again to turn off
                let now = Date()
                shift = now.timeIntervalSince(lastShiftTap) < 0.35 ? 2 : (shift == 0 ? 1 : 0)
                userShift = shift > 0
                lastShiftTap = now
            case "del": delete()
            case "123", "sym1": layer = .sym1
            case "sym2": layer = .sym2
            case "abc": layer = .letters; autoCaps()
            case "globe": advanceToNextInputMode()
            case "ret":
                if !cur.isEmpty { finishWord(sep: "", correct: true) }
                proxy.insertText("\n"); justSpaced = false
                autoCaps()
            default:
                if k.id.hasPrefix("tab") {   // a tab of the emoji panel
                    emojiTab = Int(k.id.dropFirst(3)) ?? 0
                    if emojiTab == 0 { shownRecent = recentEmoji }
                }
            }
        }
        refresh()
    }

    func onDeleteRepeat() { delete(); refresh() }

    /// Open the Thumbprint app on its Settings tab. Keyboards have no official way to open an app, so try, in order:
    /// 1. the window scene the keyboard is shown in (what still works on iOS 18 and 26, with Full Access on);
    /// 2. the extension context's open (works for some extension types);
    /// 3. the app object at the end of the responder chain (worked before iOS 18).
    /// If none works, say how to get there instead.
    func onLogo() {
        guard let url = URL(string: "thumbprint://settings") else { return }
        typealias Done = @convention(block) (Bool) -> Void
        let sel = NSSelectorFromString("openURL:options:completionHandler:")

        func viaResponders() -> Bool {
            var r: UIResponder? = self
            while let cur = r {
                if cur is UIApplication || String(describing: type(of: cur)).contains("Application"),
                   cur.responds(to: sel), let m = class_getInstanceMethod(type(of: cur), sel) {
                    typealias Open = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, Done?) -> Void
                    unsafeBitCast(method_getImplementation(m), to: Open.self)(cur, sel, url as NSURL, NSDictionary(), nil)
                    return true
                }
                r = cur.next
            }
            return false
        }
        func fallback() {
            extensionContext?.open(url) { [weak self] ok in
                DispatchQueue.main.async {
                    guard let self, !ok else { return }
                    if !viaResponders() { self.showHint() }
                }
            }
        }
        // UIScene.open is marked unavailable to extensions at compile time, so call it through its selector.
        if let scene = view.window?.windowScene, scene.responds(to: sel), let m = class_getInstanceMethod(type(of: scene), sel) {
            typealias Open = @convention(c) (AnyObject, Selector, NSURL, AnyObject?, Done?) -> Void
            let done: Done = { ok in if !ok { DispatchQueue.main.async { fallback() } } }
            unsafeBitCast(method_getImplementation(m), to: Open.self)(scene, sel, url as NSURL, nil, done)
        } else {
            fallback()
        }
    }

    /// Shown in the suggestion bar for a few seconds when the app couldn't be opened.
    private var hint: String?
    private func showHint(_ text: String? = nil) {
        let h = text ?? (hasFullAccess ? "Open the Thumbprint app for settings" : "Turn on Full Access to open settings")
        hint = h
        refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            if self?.hint == h { self?.hint = nil; self?.refresh() }
        }
    }

    // MARK: voice typing

    private let dictation = Dictation()
    var mic: Bool { textDocumentProxy.isSecureTextEntry != true }

    var voice: VoicePanel? {
        let status: String
        switch dictation.state {
        case .idle: return nil
        case .starting: status = "Starting…"
        case .listening: status = "Listening"
        case .finishing: status = "Finishing…"
        }
        return VoicePanel(status: status, text: dictation.text, level: Double(dictation.level))
    }

    func onMic() {
        guard hasFullAccess else { showHint("Turn on Full Access to use voice"); return }
        guard Dictation.allowed else { showHint("Turn on voice typing in the app"); return }
        if !cur.isEmpty { finishWord(sep: " ", correct: true) }
        hint = nil
        if layer != .letters { layer = .letters }
        // Names and words of yours to listen for. Apple asks for at most 100.
        let names = brain.contactNames.values.sorted(), mine = brain.personal.filter { brain.dict?.looksLikeSlip($0) != true }
        dictation.start(in: view, vocabulary: Array((mine.suffix(50) + names).prefix(100)))
        refresh()
    }

    func onVoiceTap(cancel: Bool) {
        if cancel { dictation.cancel() } else { dictation.finish() }
        refresh()
    }

    /// Put what you said at the cursor.
    private func typeVoice(_ heard: String) {
        guard !heard.isEmpty else { showHint("Didn't hear anything"); return }
        settle(keep: 0)
        recent.forEach { $0.canRevert = false }
        let proxy = textDocumentProxy
        let text = DictationText.typed(heard, before: proxy.documentContextBeforeInput ?? "", after: proxy.documentContextAfterInput ?? "") { word in
            let w = word.lowercased()
            return Contractions.spell(w, prev: "") != w || brain.contactNames[w] != nil || brain.dict?.has(w) == false
        }
        proxy.insertText(text)
        justSpaced = text.hasSuffix(" "); lastSpace = .distantPast
        autoCaps()
        refresh()
    }

    private func delete() {
        let proxy = textDocumentProxy
        justSpaced = false
        if !cur.isEmpty {
            let i = cur.count - 1
            if let c = cur.last?.lowercased().first { undone[i] = (curTaps[i], c) }
            cur.removeLast(); curTaps.removeLast()
            proxy.deleteBackward()
            return
        }
        // Deleting past the start of the word: what comes next is a new word, not a retyped letter.
        undone = [:]; curFixes = []; resumed = nil
        if let w = recent.last, w.canRevert {
            let inserted = w.shown + w.sep
            if (proxy.documentContextBeforeInput ?? "").hasSuffix(inserted) {
                // Undo the correction: put back what you typed.
                for _ in 0..<inserted.count { proxy.deleteBackward() }
                proxy.insertText(w.revertTo + w.sep)
                w.reverted = true; w.canRevert = false
                brain.count("undos")
                let fix = letters(w.shown)
                if fix != w.typed.lowercased() {
                    brain.habits.undone(prev: w.prev, typed: w.typed.lowercased(), fix: fix)
                    let note = "Undone, so it's now slower to make this change" + (w.prev.map { " after “\($0)”" } ?? "")
                    brain.updateChange(w.changeId) { c in c.undone = true; c.note = note }
                    brain.changed()
                }
                if w.revertTo == w.typed { brain.keptWord(w.typed.lowercased()) }
                return
            }
        }
        recent.last?.canRevert = false
        // Backspacing over the space or punctuation after the word you just typed picks that word up again, so the
        // fix you make next ("thing," → "things") is learned like one made while typing it.
        // That includes a word whose correction you just undid ("fo" → "of", undo, then fix it to "for").
        if let w = recent.last, !w.settled, !w.reverted || w.revertTo == w.typed, !w.sep.isEmpty {
            let text = w.reverted ? w.revertTo : w.shown
            if text.count == w.taps.count, text.allSatisfy({ $0.isLetter }), (proxy.documentContextBeforeInput ?? "").hasSuffix(text + w.sep) {
                for _ in 0..<w.sep.count { proxy.deleteBackward() }
                recent.removeLast()
                cur = text; curTaps = w.taps; curFixes = w.fixes; undone = [:]; glued = false
                resumed = w
                brain.count("words", by: -1)
                if w.corrected && !w.reverted { brain.count("corrections", by: -1) }
                return
            }
        }
        proxy.deleteBackward()
        autoCaps()
    }

    // MARK: words

    private func plain(_ w: Double) -> Params {
        let key = w.rounded()
        if let p = plainCache[key] { return p }
        let p = plainModel.params(Geometry.of(w)); plainCache[key] = p; return p
    }

    private func suggestions(_ k: Int) -> [String] {
        guard let d = brain.dict, wordFeatures else { return [] }
        let lower = cur.lowercased()
        guard curTaps.count == lower.count, lower.allSatisfy({ $0 >= "a" && $0 <= "z" }), let w = curTaps.first?.w else { return [] }
        return Autocorrect.suggest(d, curTaps, params(w), k: k)
    }

    private func params(_ w: Double) -> Params { brain.model.params(Geometry.of(w)).forgiving(plain(w)) }

    /// Autocorrect applies to the word being typed (it's on, this field allows it, and it isn't glued to "1" or "@").
    private var fixing: Bool { brain.autocorrect && wordFeatures && !glued }

    /// What the word being typed becomes when finished: autocorrect's fix, or the word as typed with any apostrophe
    /// it needs ("im" → "I'm", "i" → "I"). Autocorrect.correction decides; the suggestion bar shows the same.
    private func autoFixed(_ typed: String, _ prev: String?) -> String {
        let w = typed.lowercased()
        var fix: String?
        if let d = brain.dict, let first = curTaps.first, curTaps.count == w.count {
            let habits = brain.habits
            fix = Autocorrect.correction(d, curTaps, params(first.w), typed: typed, byHand: capByHand,
                                         bonus: Autocorrect.pairBonus(prev: prev)) {
                habits.penalty(prev: prev, typed: w, fix: $0)
            }
        }
        if let f = fix, let gap = f.firstIndex(of: " ") {   // a missed space: "inthe" → "in the", each word shaped on its own
            let a = String(f[..<gap]), b = String(f[f.index(after: gap)...])
            let caps = typed.count > 1 && typed.allSatisfy({ $0.isUppercase })
            return shape(a, typed, prev) + " " + shape(b, caps ? b.uppercased() : b, a)
        }
        if let f = fix { return shape(f, typed, prev) }
        if Contractions.spell(w, prev: prev) != w || brain.contactNames[w] != nil { return shape(w, typed, prev) }
        return typed
    }

    /// The word before the one being typed, lowercased; nil at the start of a sentence.
    private func previousWord() -> String? {
        var before = textDocumentProxy.documentContextBeforeInput ?? ""
        if !cur.isEmpty && before.hasSuffix(cur) { before.removeLast(cur.count) }
        return Contractions.previousWord(before)
    }

    /// A word's letters only, lowercased ("I'll" → "ill"), as autocorrect knows it.
    private func letters(_ s: String) -> String { String(s.lowercased().filter { $0 >= "a" && $0 <= "z" }) }

    /// How a dictionary word should appear, given how you typed it (capitals) and the word before it (apostrophes).
    private func shape(_ word: String, _ typed: String, _ prev: String?) -> String {
        var s = Contractions.spell(word, prev: prev)
        if s == word, let n = brain.contactNames[word] { s = n }
        if typed.count > 1 && typed.allSatisfy({ $0.isUppercase }) { s = s.uppercased() }
        else if let f = typed.first, f.isUppercase, s.dropFirst().lowercased() == String(s.dropFirst()) {   // not "iPhone"
            s = s.prefix(1).uppercased() + s.dropFirst()
        }
        return s
    }

    private func finishWord(sep: String, correct: Bool, chosen: String? = nil) {
        let proxy = textDocumentProxy
        let typed = cur
        if correct && chosen == nil && fixing && joinWords(sep: sep) { return }
        let prev = previousWord()
        let shown = chosen ?? (correct && fixing ? autoFixed(typed, prev) : typed)
        let corrected = shown != typed && chosen == nil
        let asTyped = shape(typed.lowercased(), typed, prev)
        let revertTo = asTyped.lowercased() != shown.lowercased() && asTyped.lowercased() != typed.lowercased() ? asTyped : typed
        if corrected { brain.count("corrections"); brain.noteMistyped(typed: typed, meant: shown) }
        brain.count("words")
        if shown != typed {
            for _ in 0..<typed.count { proxy.deleteBackward() }
            proxy.insertText(shown + sep)
        } else {
            proxy.insertText(sep)
        }
        if let p = prev, Contractions.phrases[p]?.contains(letters(shown)) == true {
            let lead = p + " ", before = (proxy.documentContextBeforeInput ?? "").dropLast(shown.count + sep.count)
            if before.hasSuffix(lead) {
                for _ in 0..<(lead.count + shown.count + sep.count) { proxy.deleteBackward() }
                proxy.insertText(Names.capitalised(p) + " " + shown + sep)
            }
        }
        // The change log: words autocorrect changed, you picked from the bar, or you fixed yourself.
        let was = resumed
        var how: String?
        if let c = chosen, c.lowercased() != typed.lowercased() { how = "suggestion" }
        else if corrected { how = "autocorrect" }
        else if !curFixes.isEmpty || (was.map { letters(shown) != letters($0.shown) } ?? false) { how = "you" }
        // A word from your dictionary that you've now fixed by hand or swapped from the bar: it was a kept slip.
        let orig = (was.map { $0.reverted ? $0.revertTo : $0.shown } ?? typed).lowercased()
        if (how == "suggestion" || how == "you") && orig != shown.lowercased() && brain.personal.contains(orig) { brain.forgetWord(orig) }
        let changeId = how.flatMap { h in
            wordFeatures ? brain.logChange(prev: prev, typed: was?.typed ?? typed, shown: shown, how: h,
                                           fixes: curFixes.map { "\($0.was)→\($0.meant)" }.joined(separator: ", ")) : nil
        }
        recent.append(Word(taps: curTaps, typed: typed, shown: shown, sep: sep, corrected: corrected, revertTo: revertTo,
                           fixes: curFixes, prev: prev, changeId: changeId))
        cur = ""; curTaps = []; undone = [:]; curFixes = []; resumed = nil
        justSpaced = sep == " "
        settle(keep: 1)
    }

    /// Space tapped instead of the letter above it ("a d" → "and"): joins the word being finished onto the one before
    /// it when, with c, v, b, n or m between them, they make a common word (see Autocorrect.join). Backspace undoes
    /// it like any correction. True if it joined them.
    private func joinWords(sep: String) -> Bool {
        let proxy = textDocumentProxy
        guard let d = brain.dict, let last = recent.last, !last.reverted, last.sep == " ", !last.taps.isEmpty else { return false }
        let typed = cur
        let a = last.typed.lowercased(), b = typed.lowercased()
        guard a.allSatisfy({ $0 >= "a" && $0 <= "z" }), b.allSatisfy({ $0 >= "a" && $0 <= "z" }),
              let joined = Autocorrect.join(d, a, b) else { return false }
        let lead = last.shown + " "
        guard (proxy.documentContextBeforeInput ?? "").hasSuffix(lead + typed) else { return false }
        let shown = shape(joined, last.typed, last.prev)
        for _ in 0..<(lead.count + typed.count) { proxy.deleteBackward() }
        proxy.insertText(shown + sep)
        recent.removeLast()
        brain.count("corrections")
        let both = last.typed + " " + typed
        let changeId = wordFeatures ? brain.logChange(prev: last.prev, typed: both, shown: shown, how: "autocorrect", fixes: "") : nil
        // No taps: the space tap can't be lined up with a letter, so the joined word teaches nothing.
        recent.append(Word(taps: [], typed: both, shown: shown, sep: sep, corrected: true, revertTo: last.shown + " " + typed,
                           fixes: [], prev: last.prev, changeId: changeId))
        cur = ""; curTaps = []; undone = [:]; curFixes = []; resumed = nil
        justSpaced = sep == " "
        settle(keep: 1)
        return true
    }

    /// Learn from finished words, all but the newest `keep` (which you might still undo).
    private func settle(keep: Int) {
        let model = brain.model
        var n = 0
        for w in recent.dropLast(keep) where !w.settled {
            w.settled = true
            if w.reverted || w.taps.isEmpty { continue }
            let fix = letters(w.shown)
            if w.corrected && fix != w.typed.lowercased() { brain.habits.kept(prev: w.prev, typed: w.typed.lowercased(), fix: fix) }
            let before = n
            let target = String(w.shown.lowercased().filter { $0 >= "a" && $0 <= "z" })
            if target.isEmpty { continue }
            // Only learn from real words: a typo left as typed (autocorrect off, or no fix found) would teach the wrong keys.
            if let d = brain.dict, !d.has(target) { continue }
            let chars = Array(target)
            let pos = Autocorrect.align(target, w.taps)
            for (j, t) in w.taps.enumerated() {
                let q = pos[j]
                if q < 0 { continue }
                let ch = chars[q]
                if Autocorrect.far(t, ch) { continue }
                let g = Geometry.of(t.w), o = Geometry.offset(g.byCh[ch]!, t.x, t.y)
                model.learn(LetterPairs.index[ch]!, o.dx, o.dy, model.params(g))
                brain.noteTap(ch, o.dx / g.px, o.dy / g.py)
                brain.width = t.w
                n += 1
            }
            // Your own fixes: each tap you backspaced over teaches the key you meant. These are the taps a plain
            // keyboard gets wrong, so they're the most useful ones to learn from.
            for f in w.fixes where chars.contains(f.meant) && !Autocorrect.far(f.tap, f.meant) {
                let t = f.tap, ch = f.meant
                let g = Geometry.of(t.w), o = Geometry.offset(g.byCh[ch]!, t.x, t.y)
                model.learn(LetterPairs.index[ch]!, o.dx, o.dy, model.params(g))
                brain.noteTap(ch, o.dx / g.px, o.dy / g.py)
                brain.noteMissed(ch)
                n += 1
            }
            brain.updateChange(w.changeId) { $0.learned = n - before }
        }
        while recent.count > 3 { recent.removeFirst() }
        brain.learned(n)
    }

    func onStrip(_ i: Int) {
        guard i < strip.count else { return }
        if cur.isEmpty {
            // Login box: hand over to Apple's keyboard, whose AutoFill bar offers 1Password and saved passwords.
            if showingPasswords { advanceToNextInputMode(); return }
            // Otherwise the only thing shown with no word in progress is the undo for the last correction.
            if recent.last?.canRevert == true { delete() }
            refresh(); return
        }
        let typed = cur
        if strip[i].emoji {   // the word as space would leave it, then the emoji
            let e = strip[i].text
            finishWord(sep: " ", correct: true)
            textDocumentProxy.insertText(e + " ")
            noteEmoji(e)
            recent.last?.canRevert = false; justSpaced = false
        }
        else if i == 0 { finishWord(sep: " ", correct: false, chosen: typed); brain.keptWord(typed.lowercased()) }
        else { finishWord(sep: " ", correct: false, chosen: strip[i].text) }
        autoCaps()
        refresh()
    }

    // MARK: display

    private func autoCaps() {
        guard layer == .letters, shift != 2, cur.isEmpty else { return }
        userShift = false
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        switch textDocumentProxy.autocapitalizationType ?? .sentences {
        case .none: shift = 0
        case .allCharacters: shift = 1
        case .words: shift = (before.isEmpty || before.last == " " || before.last == "\n") ? 1 : 0
        default:
            let t = before.trimmingCharacters(in: .whitespaces)
            let atStart = t.isEmpty || t.hasSuffix("\n") || ((t.hasSuffix(".") || t.hasSuffix("!") || t.hasSuffix("?")) && before.last == " ")
            shift = atStart ? 1 : 0
        }
    }

    private func refresh() {
        showingPasswords = false
        if let h = hint, cur.isEmpty {
            strip = [StripItem(text: h, main: true, wide: true)]
        } else if !cur.isEmpty {
            let typed = cur, prev = previousWord()
            let raw = suggestions(3)
            var all = raw.map { shape($0, typed, prev) }
            // A word that can go either way ("its" / "it's"): offer the other spelling too. ("" as the previous word
            // means "mid-sentence, no hint", so the alternative is spelled exactly as given.)
            if let top = raw.first, let alt = Contractions.alternative(top, prev: prev) {
                let a = shape(alt, typed, ""); if !all.contains(a) { all.insert(a, at: min(1, all.count)) }
            }
            // What space will turn it into (highlighted), so the bar never promises something else.
            let fixed = fixing ? autoFixed(typed, prev) : typed
            let fix: String? = fixed == typed ? nil : fixed
            var list = Array(all.filter { $0 != typed }.prefix(2))
            if let f = fix, !list.contains(f) { list = [f] + list.prefix(1) }
            var items = list.map { StripItem(text: $0, main: $0 == fix) }
            // An emoji for the word ("pizza" → 🍕) takes the last slot; tapping it adds it after the word.
            if wordFeatures, let e = Emoji.words[fixed.lowercased()] ?? Emoji.words[typed.lowercased()] {
                let keep = items.first { $0.main } ?? items.first
                items = (keep.map { [$0] } ?? []) + [StripItem(text: e, emoji: true)]
            }
            strip = [StripItem(text: "“\(typed)”")] + items
        } else if let w = recent.last, w.canRevert {
            strip = [StripItem(text: "“\(w.typed)”")]
        } else if loginField && textDocumentProxy.documentContextBeforeInput?.isEmpty != false {
            strip = [StripItem(text: "🔑  Passwords (1Password)", main: true, wide: true)]
            showingPasswords = true
        } else {
            strip = []
        }
        kv.setNeedsDisplay()
    }
}
