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

    /// Days, months, holidays, languages, countries, abbreviations and brands: always capitalised. "March" and "May" are also everyday words, so they're under
    /// `contextual` instead and only capitalised after words like "in" or "next".
    static let capitalized: [String: String] = [
        "monday": "Monday", "tuesday": "Tuesday", "wednesday": "Wednesday", "thursday": "Thursday", "friday": "Friday", "saturday": "Saturday", "sunday": "Sunday", "january": "January", "february": "February", "april": "April", "june": "June", "july": "July", "august": "August", "september": "September", "october": "October", "november": "November", "december": "December", "christmas": "Christmas", "easter": "Easter", "halloween": "Halloween", "thanksgiving": "Thanksgiving", "hanukkah": "Hanukkah",
        "english": "English", "spanish": "Spanish", "french": "French", "german": "German", "italian": "Italian",
        "portuguese": "Portuguese", "chinese": "Chinese", "japanese": "Japanese", "korean": "Korean",
        "american": "American", "british": "British", "canadian": "Canadian", "mexican": "Mexican",
        "european": "European", "african": "African", "asian": "Asian", "australian": "Australian", "irish": "Irish",
        "scottish": "Scottish", "indian": "Indian", "russian": "Russian", "brazilian": "Brazilian",
        "america": "America", "europe": "Europe", "africa": "Africa", "asia": "Asia", "australia": "Australia",
        "canada": "Canada", "mexico": "Mexico", "england": "England", "ireland": "Ireland", "scotland": "Scotland",
        "wales": "Wales", "france": "France", "germany": "Germany", "italy": "Italy", "spain": "Spain",
        "portugal": "Portugal", "japan": "Japan", "brazil": "Brazil", "russia": "Russia", "london": "London",
        "tottenham": "Tottenham", "tv": "TV", "usa": "USA", "uk": "UK", "nfl": "NFL", "nba": "NBA", "mlb": "MLB",
        "nhl": "NHL", "fbi": "FBI", "ceo": "CEO", "dvd": "DVD", "atm": "ATM",
        "netflix": "Netflix", "google": "Google", "amazon": "Amazon", "spotify": "Spotify", "youtube": "YouTube",
        "facebook": "Facebook", "instagram": "Instagram", "disney": "Disney", "starbucks": "Starbucks",
        "costco": "Costco", "walmart": "Walmart", "uber": "Uber", "venmo": "Venmo", "paypal": "PayPal",
        "hulu": "Hulu", "tiktok": "TikTok", "iphone": "iPhone", "ipad": "iPad", "airpods": "AirPods", "xbox": "Xbox",
        "playstation": "PlayStation", "nintendo": "Nintendo", "chipotle": "Chipotle", "lyft": "Lyft",
        "doordash": "DoorDash", "etsy": "Etsy", "ebay": "eBay", "whatsapp": "WhatsApp", "linkedin": "LinkedIn",
        "pixar": "Pixar", "wegmans": "Wegmans", "zillow": "Zillow",
    ]

    /// Names made of two words, each capitalised only as part of the name: "Apple Health", but "an apple" and "my health".
    static let phrases: [String: Set<String>] = [
        "apple": ["health", "music", "pay", "watch", "store", "maps", "card", "pencil", "news", "books", "fitness", "arcade", "intelligence"],
        "google": ["sheets", "docs", "drive", "maps", "photos", "calendar", "meet", "home", "pay", "chat", "slides", "forms", "classroom", "assistant"],
        "amazon": ["prime", "fresh", "music", "alexa"],
        "spotify": ["premium", "wrapped"],
        "disney": ["plus"],
        "premier": ["league"],
        "champions": ["league"],
        "super": ["bowl"],
        "world": ["cup", "series"],
    ]

    /// Common pairs ("new year", "good morning"): a fix that makes one with the word before gets a small push, so
    /// "new tear" becomes "new year" when the tap was near the y. See Autocorrect.pairBonus. Same list on Android.
    static let pairs: [String: Set<String>] = [
        "new": ["year", "years", "york", "job", "house", "car", "phone"],
        "happy": ["birthday", "holidays", "anniversary", "new", "hour"],
        "merry": ["christmas"],
        "next": ["year", "week", "month", "time", "weekend"],
        "last": ["year", "week", "month", "time", "night", "weekend"],
        "this": ["year", "week", "month", "weekend", "morning", "afternoon", "evening"],
        "good": ["morning", "night", "luck", "job", "idea", "time"],
        "thank": ["you", "god"],
        "thanks": ["for"],
        "see": ["you"],
        "love": ["you"],
        "miss": ["you"],
        "let": ["me", "us"],
        "on": ["the", "my", "way"],
        "in": ["the", "a", "my"],
        "of": ["the", "course"],
        "at": ["the", "home", "work"],
        "a": ["lot", "few", "little"],
        "pick": ["up"],
    ]

    /// Real words that are usually a contraction at the start of a sentence or after these words.
    static let contextual: [String: (form: String, after: Set<String>)] = [
        "its": ("it's", ["and", "but", "so", "think", "know", "because", "cause", "cuz", "guess", "hope", "sure", "maybe",
                         "if", "when", "now", "yes", "yeah", "oh", "ok", "okay", "said", "thought", "since", "hey", "lol", "k"]),
        "lets": ("let's", ["so", "ok", "okay", "k", "then", "now", "and", "but", "yes", "yeah", "oh", "come", "well"]),
        "march": ("March", ["in", "since", "until", "till", "by", "early", "late", "mid", "next", "last", "of", "from", "through", "before", "after"]),
        "may": ("May", ["in", "since", "until", "till", "by", "early", "late", "mid", "next", "last", "of", "from", "through", "before", "after"]),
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
        if let s = always[w] ?? capitalized[w] { return s }
        if let p = prev, phrases[p]?.contains(w) == true { return Names.capitalised(w) }
        if let c = contextual[w], prev == nil || c.after.contains(prev!) { return c.form }
        if let c = mostly[w] { return prev.map { c.notAfter.contains($0) } == true ? w : c.form }
        if Names.common.contains(w) { return Names.capitalised(w) }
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
