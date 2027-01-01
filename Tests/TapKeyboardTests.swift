import XCTest

/// Same checks as the Android unit tests: the shared model and autocorrect behave identically on both phones.
final class TapKeyboardTests: XCTestCase {
    static let dict: WordList = {
        let url = Bundle(for: TapKeyboardTests.self).url(forResource: "dictionary", withExtension: "json")!
        return try! WordList(json: Data(contentsOf: url))
    }()
    let W = 390.0
    var g: Geometry { Geometry.of(W) }
    var p: Params { TapModel().params(g) }

    /// Taps landing on the centres of the keys for `s`.
    func taps(_ s: String) -> [Tap] { s.map { let k = g.byCh[$0]!; return Tap(x: k.cx, y: k.cy, w: W) } }
    func best(_ s: String) -> String? { Autocorrect.suggest(Self.dict, taps(s), p, k: 1).first }

    func testDictionaryLoads() { XCTAssertGreaterThan(Self.dict.freq.count, 30_000); XCTAssertTrue(Self.dict.has("the")) }
    func testFixesANeighbourKeySlip() { XCTAssertEqual(best("thw"), "the") }
    func testLeavesACorrectWordAlone() { for w in ["hello", "people", "because", "friend"] { XCTAssertEqual(best(w), w) } }
    func testFixesASkippedLetter() { XCTAssertEqual(best("becuse"), "because") }

    func testKeyCentresReadAsThatKey() {
        for k in g.keys { XCTAssertEqual(g.standardHit(k.cx, k.cy).id, k.id) }
        for c in "abcdefghijklmnopqrstuvwxyz" { let k = g.byCh[c]!; XCTAssertEqual(TapModel.decode(g, p, k.cx, k.cy, prev: " ").ch, c) }
        let gg = Geometry.of(W, .letters, globe: true)
        XCTAssertNotNil(gg.keys.first { $0.id == "globe" })
    }

    func testAlignHandlesAStrayTap() { XCTAssertEqual(Autocorrect.align("the", taps("thxe")), [0, 1, -1, 2]) }

    func testLearningShiftsTheZone() {
        let m = TapModel(), f = LetterPairs.index["f"]!, k = g.byCh["f"]!
        for _ in 0..<30 { m.learn(f, 0, 8, m.params(g)) }
        XCTAssertGreaterThan(m.params(g).z[f].my, 6)
        // a tap low on f, which a plain keyboard reads as the c below it, is now read as f
        XCTAssertEqual(TapModel.decode(g, p, k.cx, k.cy + 30, prev: " ").ch, "c")
        XCTAssertEqual(TapModel.decode(g, m.params(g), k.cx, k.cy + 30, prev: " ").ch, "f")
    }

    func testModelSurvivesSaving() throws {
        let m = TapModel(); m.learn(3, 1, 2, m.params(g))
        let data = try JSONEncoder().encode(m.state)
        let m2 = TapModel(); m2.state = try JSONDecoder().decode(ModelState.self, from: data)
        XCTAssertEqual(m.sx[3], m2.sx[3], accuracy: 1e-9); XCTAssertEqual(m.gw, m2.gw, accuracy: 1e-9)
    }

    // Apostrophe words (Bill's first real-phone test: "im" became "in", and "its" never became "it's").
    func testImIsNotReadAsIn() {
        var t = taps("im")
        let m = g.byCh["m"]!, n = g.byCh["n"]!
        t[1] = Tap(x: m.cx + 0.3 * (n.cx - m.cx), y: m.cy, w: W)      // the m tap leans toward n
        XCTAssertEqual(Autocorrect.suggest(Self.dict, t, p, k: 1).first, "im")
        XCTAssertEqual(Contractions.spell("im", prev: "so"), "I'm")
        XCTAssertEqual(best("in"), "in")
        for w in ["yes", "is", "it", "well", "were", "dont", "its"] { XCTAssertEqual(best(w), w) }
    }

    func testItsDependsOnTheWordBefore() {
        XCTAssertEqual(Contractions.spell("its", prev: nil), "it's")        // start of a sentence
        XCTAssertEqual(Contractions.spell("its", prev: "think"), "it's")
        XCTAssertEqual(Contractions.spell("its", prev: "on"), "its")        // "on its own"
        XCTAssertEqual(Contractions.alternative("its", prev: "on"), "it's")
        XCTAssertEqual(Contractions.previousWord("Hello. "), nil)
        XCTAssertEqual(Contractions.previousWord("I think "), "think")
        XCTAssertEqual(Contractions.previousWord("yes, "), "")
    }

    func testWordGluedToANumberIsLeftAlone() {
        XCTAssertTrue(Autocorrect.continuesWord("1"))           // "1st", "3rd"
        XCTAssertTrue(Autocorrect.continuesWord("autocorr"))    // the rest of a word the keyboard lost track of
        XCTAssertFalse(Autocorrect.continuesWord("I think "))
        XCTAssertFalse(Autocorrect.continuesWord("("))
        XCTAssertFalse(Autocorrect.continuesWord(""))
    }

    /// Suggestions run on every keystroke, so they must be quick (this test target is built optimised, like the app).
    // Bill: "K ill be in and out" stayed "ill"; typing "I'll" gave "I'all"; "autocorrected" became "autocorrect".
    func testIllAndIdAreUsuallyContractions() {
        XCTAssertEqual(Contractions.spell("ill", prev: "k"), "I'll")
        XCTAssertEqual(Contractions.spell("ill", prev: nil), "I'll")
        XCTAssertEqual(Contractions.spell("ill", prev: "feeling"), "ill")
        XCTAssertEqual(Contractions.alternative("ill", prev: "feeling"), "I'll")
        XCTAssertEqual(Contractions.spell("id", prev: "your"), "id")
        XCTAssertEqual(Contractions.spell("id", prev: "so"), "I'd")
    }
    // Bill: "february" and "tuesday" weren't capitalised.
    func testDaysAndMonthsAreCapitalised() {
        XCTAssertEqual(Contractions.spell("tuesday", prev: "on"), "Tuesday")
        XCTAssertEqual(Contractions.spell("february", prev: "in"), "February")
        XCTAssertEqual(Contractions.spell("tv", prev: "the"), "TV")
        XCTAssertEqual(Contractions.spell("may", prev: "it"), "may")          // "it may rain"
        XCTAssertEqual(Contractions.spell("may", prev: "in"), "May")
        XCTAssertEqual(Contractions.spell("march", prev: "we"), "march")
        XCTAssertEqual(Contractions.spell("march", prev: "next"), "March")
    }
    // Bill: "helen and russell ... netflix house with caroline and sophie" all stayed lowercase.
    func testNamesAndBrandsAreCapitalised() {
        for (w, s) in [("helen", "Helen"), ("russell", "Russell"), ("caroline", "Caroline"), ("sophie", "Sophie"),
                       ("netflix", "Netflix"), ("iphone", "iPhone")] { XCTAssertEqual(Contractions.spell(w, prev: "and"), s) }
        for w in ["will", "grace", "bill", "rose", "mark", "hope"] { XCTAssertEqual(Contractions.spell(w, prev: "and"), w) }
        XCTAssertTrue(Names.fromContacts("mathys", commonness: nil))
        XCTAssertFalse(Names.fromContacts("health", commonness: -10))  // "City Health" in contacts
        XCTAssertFalse(Names.fromContacts("auto", commonness: -11.5))
        XCTAssertEqual(Contractions.spell("health", prev: "apple"), "Health")
        XCTAssertEqual(Contractions.spell("health", prev: "my"), "health")
        XCTAssertEqual(Contractions.spell("apple", prev: "an"), "apple")
        XCTAssertFalse(Names.fromContacts("bill", commonness: -9))    // also a word
        XCTAssertFalse(Names.fromContacts("hope", commonness: -8))
        XCTAssertTrue(Names.alsoWords.isDisjoint(with: Names.common))
        let d = try! WordList(json: Data(#"{"-4.0":"the"}"#.utf8))
        d.addPersonal("mathys")
        XCTAssertNil(d.commonness("mathys"))                         // added by you, not a dictionary word
    }
    func testWordFragmentsNeverJoinTheDictionary() {
        for w in ["ll", "rd", "st", "th"] { XCTAssertTrue(Contractions.fragments.contains(w)) }
        XCTAssertFalse(Contractions.fragments.contains("lol"))
    }
    func testEndOfAContractionIsLeftAlone() {
        XCTAssertTrue(Autocorrect.continuesWord("I'"))
        XCTAssertTrue(Autocorrect.continuesWord("I’"))
        XCTAssertFalse(Autocorrect.continuesWord("'"))
        XCTAssertFalse(Autocorrect.continuesWord("she said '"))
    }
    func testWordWithACommonEndingIsKept() {
        XCTAssertTrue(Autocorrect.isInflected("zoomed", Self.dict))
        XCTAssertTrue(Autocorrect.isInflected("vibing", Self.dict))
        XCTAssertFalse(Autocorrect.isInflected("corrected", Self.dict))   // in the dictionary already
        XCTAssertFalse(Autocorrect.isInflected("becuse", Self.dict))
    }

    // The deep dive: one decision for "what does this word become" (measured by the Android Harness test).
    func testCorrectionKeepsWhatYouMeant() {
        func fix(_ s: String, byHand: Bool = false) -> String? {
            Autocorrect.correction(Self.dict, taps(s.lowercased()), p, typed: s, byHand: byHand)
        }
        XCTAssertEqual(fix("becuse"), "because")
        XCTAssertEqual(fix("thw"), "the")
        for w in ["lol", "idk", "tbh", "venmo", "sooo", "hahaha", "zoomed", "bold", "tool", "d"] { XCTAssertNil(fix(w), w) }
        XCTAssertNil(fix("Zoe", byHand: true))                  // a capital you pressed shift for: a name
        XCTAssertEqual(fix("Saturdat", byHand: true), "saturday")   // ...but not when the fix has a capital too
        XCTAssertTrue(Autocorrect.continuesWord("bill@gmail."))  // "com" in an address
        XCTAssertTrue(Autocorrect.continuesWord("#"))
        XCTAssertTrue(Autocorrect.isInflected("facetimed", Self.dict))
        XCTAssertTrue(Autocorrect.isInflected("tiktoks", Self.dict))
        XCTAssertFalse(Autocorrect.isInflected("pading", Self.dict))   // "padding" doubles the d, so this is a typo
        XCTAssertFalse(Autocorrect.isInflected("mathes", Self.dict))
    }

    // Bill: "Can it learn from the context instead of just saying after one time then never do it again?"
    // Bill: "Mathys" (Mathys Tel) kept becoming "maths". Kept once, it's left alone; fixed by hand, it's taken back out.
    func testKeptNameIsLeftAloneUntilTakenBack() throws {
        let url = try XCTUnwrap(Bundle(for: TapKeyboardTests.self).url(forResource: "dictionary", withExtension: "json"))
        let d = try WordList(json: Data(contentsOf: url))   // its own copy, so the shared one stays untouched
        func fix(_ w: String) -> String? { Autocorrect.correction(d, taps(w), p, typed: w, byHand: false) }
        XCTAssertEqual(fix("mathys"), "maths")
        d.addPersonal("mathys")
        XCTAssertNil(fix("mathys"))
        d.removePersonal("mathys")
        XCTAssertEqual(fix("mathys"), "maths")
        d.removePersonal("maths")   // a real dictionary word is never taken out
        XCTAssertTrue(d.has("maths"))
    }

    func testUndosWeighContext() {
        var h = Habits()
        func fix(_ s: String, _ prev: String?) -> String? {
            let hh = h
            return Autocorrect.correction(Self.dict, taps(s), p, typed: s, byHand: false) { hh.penalty(prev: prev, typed: s, fix: $0) }
        }
        XCTAssertEqual(fix("becuse", "so"), "because")
        h.undone(prev: "so", typed: "becuse", fix: "because")
        XCTAssertNil(fix("becuse", "so"))                    // undone after "so": not after "so" again
        XCTAssertEqual(fix("becuse", "and"), "because")      // one undo elsewhere doesn't stop it
        h.undone(prev: "well", typed: "becuse", fix: "because"); h.undone(prev: "but", typed: "becuse", fix: "because")
        XCTAssertNil(fix("becuse", "and"))                   // undone again and again: stops everywhere
        for _ in 0..<4 { h.kept(prev: "and", typed: "becuse", fix: "because") }
        XCTAssertEqual(fix("becuse", "and"), "because")      // ...until you keep it often enough
        var old = Habits(); old.undone(prev: "so", typed: "fo", fix: "of", today: Habits.today() - 120)
        XCTAssertEqual(old.evidence(prev: "so", typed: "fo", fix: "of"), 0.75, accuracy: 0.01)   // tallies fade
    }

    func testUnknownWordIsNotSwappedForAPoorFit() {
        for w in ["smashburger", "earshot"] {
            XCTAssertNil(Autocorrect.correction(Self.dict, taps(w), p, typed: w, byHand: false), w)
        }
        XCTAssertEqual(Autocorrect.correction(Self.dict, taps("frim"), p, typed: "frim", byHand: false), "from")
    }

    // Bill's screenshot: "Household just autocorrected to" Housbehold, a slip he'd once kept by mistake.
    func testAKeptSlipIsNeverUsedAsAFix() throws {
        let url = Bundle(for: TapKeyboardTests.self).url(forResource: "dictionary", withExtension: "json")!
        let d = try WordList(json: Data(contentsOf: url))
        func fix(_ w: String) -> String? { Autocorrect.correction(d, taps(w), p, typed: w, byHand: false) }
        d.addPersonal("housbehold"); d.addPersonal("mathys")
        for w in ["housbhold", "housebhold", "housrhold", "houshold"] {
            XCTAssertNotEqual(fix(w), "housbehold", w)
            XCTAssertFalse(Autocorrect.suggest(d, taps(w), p, k: 3).contains("housbehold"), w)
        }
        XCTAssertEqual(fix("housebhold"), "household")
        XCTAssertNil(fix("housbehold"))                    // typed exactly, it's still yours to keep
        XCTAssertEqual(fix("mathyd"), "mathys")            // a name you kept is still a fix
        d.removePersonal("housbehold")
        XCTAssertEqual(fix("housbehold"), "household")
        for w in ["smashburger", "facetimed", "mathys"] { XCTAssertFalse(d.looksLikeSlip(w), w) }
        d.addPersonal("housbehold", trusted: true)         // from your contacts: a real name, however it looks
        XCTAssertEqual(fix("housbhold"), "housbehold")
    }

    // Voice typing: after a pause Apple's recogniser can start over, and the words before the pause must survive.
    func testVoiceKeepsWordsFromBeforeAPause() {
        var t = DictationText()
        t.heard("Meet me"); t.heard("Meet me at the station", partFinished: true)
        t.heard("Then"); t.heard("Then we can eat")
        XCTAssertEqual(t.text, "Meet me at the station Then we can eat")

        t = DictationText()                                    // it kept going instead of starting over
        t.heard("Meet me at the station", partFinished: true); t.heard("Meet me at the station then we can eat")
        XCTAssertEqual(t.text, "Meet me at the station then we can eat")

        t = DictationText()                                    // started over without saying so
        t.heard("I will be there in ten"); t.heard("Bring")
        XCTAssertEqual(t.text, "I will be there in ten Bring")

        t = DictationText()                                    // it changed its mind about the first word
        t.heard("Eye"); t.heard("I think"); t.heard("I think so", partFinished: true); t.heard("")
        XCTAssertEqual(t.text, "I think so")
        t.commit(); t.heard("I do")
        XCTAssertEqual(t.text, "I think so I do")
    }

    func testVoiceTextFitsWhereTheCursorIs() {
        func typed(_ s: String, _ before: String, _ after: String = "") -> String {
            DictationText.typed(s, before: before, after: after) { ["Helen", "Tuesday"].contains($0) }
        }
        XCTAssertEqual(typed("See you soon.", ""), "See you soon. ")
        XCTAssertEqual(typed("See you soon.", "Ok. "), "See you soon. ")
        XCTAssertEqual(typed("See you soon.", "Ok."), " See you soon. ")
        XCTAssertEqual(typed("See you soon.", "I will "), "see you soon. ")
        XCTAssertEqual(typed("See you soon.", "I will"), " see you soon. ")
        XCTAssertEqual(typed("Helen called", "I think "), "Helen called ")
        XCTAssertEqual(typed("I'll go", "ok "), "I'll go ")
        XCTAssertEqual(typed("NFL game", "the "), "NFL game ")
        XCTAssertEqual(typed("Big", "a ", " dog"), "big")
        XCTAssertEqual(typed("  ", "a "), "")
    }

    // Bill's screenshot: "a d workouts inthe new tear" should read "and workouts in the new year".
    func testMissedSpaceIsSplit() {
        func fix(_ s: String, byHand: Bool = false) -> String? {
            Autocorrect.correction(Self.dict, taps(s.lowercased()), p, typed: s, byHand: byHand)
        }
        XCTAssertEqual(fix("inthe"), "in the")
        XCTAssertEqual(fix("ofthe"), "of the")
        XCTAssertEqual(fix("ithink"), "i think")
        XCTAssertEqual(fix("thankyou"), "thank you")
        for w in ["outlook", "today", "into", "smashburger", "earshot", "lol", "idk"] { XCTAssertNil(fix(w), w) }
        XCTAssertNil(fix("Inthe", byHand: true))   // a capital you pressed: a name
    }

    func testSpaceForALetterIsJoined() {
        XCTAssertEqual(Autocorrect.join(Self.dict, "a", "d"), "and")
        XCTAssertEqual(Autocorrect.join(Self.dict, "o", "ce"), "once")
        XCTAssertEqual(Autocorrect.join(Self.dict, "you", "g"), "young")
        for (a, b) in [("plan", "b"), ("vitamin", "d"), ("a", "lot"), ("i", "m"), ("in", "the")] {
            XCTAssertNil(Autocorrect.join(Self.dict, a, b), "\(a) \(b)")
        }
    }

    func testCommonPairTipsANearMiss() {
        let t = g.byCh["t"]!
        let nearY = [Tap(x: t.cx + 0.4 * g.px, y: t.cy, w: W)] + taps("ear")
        func fix(_ ts: [Tap], _ prev: String?) -> String? {
            Autocorrect.correction(Self.dict, ts, p, typed: "tear", byHand: false, bonus: Autocorrect.pairBonus(prev: prev))
        }
        XCTAssertEqual(fix(nearY, "new"), "year")
        XCTAssertNil(fix(nearY, "a"))              // no pair: a real word stays
        XCTAssertNil(fix(taps("tear"), "new"))     // right on the t: you meant it
    }

    // Bill: "i keep accidentally tapping the comma key ... i don't think i need it on the main keyboard".
    func testBottomRowHasNoCommaOrFullStop() {
        let row = Dictionary(uniqueKeysWithValues: g.keys.filter { $0.row == 3 }.map { ($0.id, $0) })
        XCTAssertNil(row["."]); XCTAssertNil(row[","])
        XCTAssertEqual(row[" "]!.x + row[" "]!.w + 6, row["ret"]!.x, accuracy: 0.01)   // space reaches return
        XCTAssertTrue(Geometry.of(W, dot: true).keys.contains { $0.id == "." })
        XCTAssertFalse(Geometry.of(W, globe: true).keys.contains { $0.id == "," })
        XCTAssertTrue(Geometry.of(W, .sym1).keys.contains { $0.out == "," })          // commas live on the 123 page
        let pad = Geometry.of(W, .numpad)
        XCTAssertEqual(Set(pad.keys.compactMap { $0.out }), Set("0123456789-/.".map(String.init)))
        XCTAssertEqual(pad.standardHit(pad.keys.first { $0.id == "8" }!.cx, pad.keys.first { $0.id == "0" }!.cy).id, "0")   // 0 under 8
        for id in ["del", "abc", "ret"] { XCTAssertTrue(pad.keys.contains { $0.id == id }) }
    }

    func testEmojiPanelLaysOutAndHits() {
        let e = Geometry.emoji(W, Emoji.tabs[0].list)
        XCTAssertEqual(e.keys.filter { $0.kind == .sym }.count, 32)
        XCTAssertEqual(e.keys.filter { $0.id.hasPrefix("tab") }.count, Emoji.tabs.count + 1)
        for k in e.keys { XCTAssertEqual(e.standardHit(k.cx, k.cy).id, k.id) }
        for tab in Emoji.tabs { XCTAssertEqual(Set(tab.list).count, 32, tab.name) }
    }

    func testSuggestIsFastEnough() {
        let pp = p, t = taps("keyboarf")
        _ = Autocorrect.suggest(Self.dict, t, pp, k: 3)
        let start = Date()
        for _ in 0..<10 { _ = Autocorrect.suggest(Self.dict, t, pp, k: 3) }
        let each = Date().timeIntervalSince(start) / 10
        print("suggest took \(Int(each * 1000)) ms")
        // 50 ms on an Apple-silicon Mac (a phone is faster still); GitHub's Intel Macs run the simulator a few times slower.
        #if arch(x86_64)
        XCTAssertLessThan(each, 0.25)
        #else
        XCTAssertLessThan(each, 0.05)
        #endif
    }
}
