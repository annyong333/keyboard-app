import Foundation

/// Words with apostrophes. The dictionary stores them without (you type "im", not "i'm"), and its counts for them are
/// far too low because apostrophe words were split up when it was built. So: give them realistic counts, always add
/// the apostrophe where the plain spelling isn't a real word, and decide by the word before it where it is ("its",
/// "lets", "ill", "id"). Kept identical to the Android copy in Contractions.kt.
enum Contractions {
    /// Always spelled with an apostrophe.
    static let always: [String: String] = [
        "i": "I", "im": "I'm", "ive": "I've", "dont": "don't", "cant": "can't", "wont": "won't", "didnt": "didn't",
        "doesnt": "doesn't", "isnt": "isn't", "wasnt": "wasn't", "arent": "aren't", "werent": "weren't",
        "couldnt": "couldn't", "wouldnt": "wouldn't", "shouldnt": "shouldn't", "havent": "haven't", "hasnt": "hasn't",
        "hadnt": "hadn't", "aint": "ain't", "youre": "you're", "theyre": "they're", "youll": "you'll",
        "theyll": "they'll", "itll": "it'll", "thatll": "that'll", "youve": "you've", "weve": "we've",
        "theyve": "they've", "youd": "you'd", "hes": "he's", "shes": "she's", "thats": "that's", "whats": "what's",
        "theres": "there's", "heres": "here's", "wheres": "where's", "whos": "who's", "wouldve": "would've",
        "couldve": "could've", "shouldve": "should've",
    ]

    /// Real words that are usually a contraction at the start of a sentence or after these words.
    static let contextual: [String: (form: String, after: Set<String>)] = [
        "its": ("it's", ["and", "but", "so", "think", "know", "because", "cause", "cuz", "guess", "hope", "sure", "maybe",
                         "if", "when", "now", "yes", "yeah", "oh", "ok", "okay", "said", "thought", "since", "hey", "lol", "k"]),
        "lets": ("let's", ["so", "ok", "okay", "k", "then", "now", "and", "but", "yes", "yeah", "oh", "come", "well"]),
    ]

    /// Real words that are rare in messages, so they're the contraction unless the word before says otherwise
    /// ("K ill be there" is "I'll", "feeling ill" isn't; "I'd", but "your id").
    static let mostly: [String: (form: String, notAfter: Set<String>)] = [
        "ill": ("I'll", ["feel", "feels", "feeling", "felt", "fell", "fall", "falls", "is", "was", "be", "been", "being", "am",
                         "are", "were", "very", "really", "quite", "too", "get", "gets", "got", "getting", "look", "looks",
                         "looked", "seem", "seems", "seemed", "sound", "sounds", "an", "mentally", "terminally", "critically",
                         "seriously", "gravely", "chronically", "become", "became", "of", "speak", "spoke"]),
        "id": ("I'd", ["your", "my", "his", "her", "their", "our", "the", "an", "a", "photo", "user", "student", "apple",
                       "caller", "valid", "new", "with", "no", "show", "check", "need", "lost", "same", "and", "or"]),
    ]

    /// How common each is (same scale as the dictionary: a log share of all words). Used when higher than the dictionary's.
    static let frequency: [String: Double] = [
        "im": -5.0, "its": -5.5, "dont": -5.5, "thats": -5.5, "ive": -6.0, "cant": -6.0, "whats": -6.0, "youre": -6.0,
        "didnt": -6.0, "wont": -6.5, "doesnt": -6.5, "isnt": -6.5, "wasnt": -6.5, "theyre": -6.5, "theres": -6.5,
        "lets": -6.5, "ill": -6.5, "id": -6.5, "hes": -7.0, "shes": -7.0, "heres": -7.0, "youll": -7.0, "arent": -7.0,
        "couldnt": -7.0, "wouldnt": -7.0, "havent": -7.0, "youve": -7.5, "weve": -7.5, "wheres": -7.5, "whos": -7.5,
        "shouldnt": -7.5, "hasnt": -7.5, "theyll": -8.0, "theyve": -8.0, "youd": -8.0, "aint": -8.0, "werent": -8.0,
        "hadnt": -8.5, "itll": -8.5, "thatll": -9.0, "wouldve": -9.0, "couldve": -9.0, "shouldve": -9.0,
    ]

    /// The spelling of a dictionary word, given the word before it (nil at the start of a sentence).
    /// Ends of contractions and of numbers ("I'll", "3rd"): pieces the keyboard once mistook for whole words.
    /// They never join your dictionary, since "th" there would stop "th" being fixed to "the".
    static let fragments: Set<String> = ["ll", "ve", "re", "nt", "st", "nd", "rd", "th", "s", "t", "d", "m"]

    static func spell(_ w: String, prev: String?) -> String {
        if let s = always[w] { return s }
        if let c = contextual[w], prev == nil || c.after.contains(prev!) { return c.form }
        if let c = mostly[w] { return prev.map { c.notAfter.contains($0) } == true ? w : c.form }
        return w
    }

    /// The other spelling of a word that can go either way ("its" ↔ "it's"), to offer in the suggestion bar.
    static func alternative(_ w: String, prev: String?) -> String? {
        guard let form = contextual[w]?.form ?? mostly[w]?.form else { return nil }
        return spell(w, prev: prev) == w ? form : w
    }

    /// The word before the cursor, lowercased, or nil at the start of a sentence. `before` is the text before the word.
    static func previousWord(_ before: String) -> String? {
        let t = before.trimmingCharacters(in: .whitespaces)
        if t.isEmpty || t.hasSuffix("\n") || t.hasSuffix(".") || t.hasSuffix("!") || t.hasSuffix("?") { return nil }
        let word = t.reversed().prefix { $0.isLetter || $0 == "'" }
        return word.isEmpty ? "" : String(word.reversed()).lowercased()
    }
}
