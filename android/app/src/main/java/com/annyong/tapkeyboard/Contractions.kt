package com.annyong.tapkeyboard

/**
 * Words with apostrophes. The dictionary stores them without (you type "im", not "i'm"), and its counts for them are
 * far too low because apostrophe words were split up when it was built. So: give them realistic counts, always add
 * the apostrophe where the plain spelling isn't a real word, and decide by the word before it where it is ("its",
 * "lets", "ill", "id"). Kept identical to the iPhone copy in Contractions.swift.
 */
object Contractions {
    /** Always spelled with an apostrophe. */
    val ALWAYS = mapOf(
        "i" to "I", "im" to "I'm", "ive" to "I've", "dont" to "don't", "cant" to "can't", "wont" to "won't", "didnt" to "didn't",
        "doesnt" to "doesn't", "isnt" to "isn't", "wasnt" to "wasn't", "arent" to "aren't", "werent" to "weren't",
        "couldnt" to "couldn't", "wouldnt" to "wouldn't", "shouldnt" to "shouldn't", "havent" to "haven't", "hasnt" to "hasn't",
        "hadnt" to "hadn't", "aint" to "ain't", "youre" to "you're", "theyre" to "they're", "youll" to "you'll",
        "theyll" to "they'll", "itll" to "it'll", "thatll" to "that'll", "youve" to "you've", "weve" to "we've",
        "theyve" to "they've", "youd" to "you'd", "hes" to "he's", "shes" to "she's", "thats" to "that's", "whats" to "what's",
        "theres" to "there's", "heres" to "here's", "wheres" to "where's", "whos" to "who's", "wouldve" to "would've",
        "couldve" to "could've", "shouldve" to "should've",
    )

    /** Days, months, holidays, languages, countries, abbreviations and brands: always capitalised. "March" and "May" are also everyday words, so they're under
     *  [CONTEXTUAL] instead and only capitalised after words like "in" or "next". */
    val CAPITALIZED = mapOf(
        "monday" to "Monday", "tuesday" to "Tuesday", "wednesday" to "Wednesday", "thursday" to "Thursday", "friday" to "Friday", "saturday" to "Saturday", "sunday" to "Sunday", "january" to "January", "february" to "February", "april" to "April", "june" to "June", "july" to "July", "august" to "August", "september" to "September", "october" to "October", "november" to "November", "december" to "December", "christmas" to "Christmas", "easter" to "Easter", "halloween" to "Halloween", "thanksgiving" to "Thanksgiving", "hanukkah" to "Hanukkah",
        "english" to "English", "spanish" to "Spanish", "french" to "French", "german" to "German",
        "italian" to "Italian", "portuguese" to "Portuguese", "chinese" to "Chinese", "japanese" to "Japanese",
        "korean" to "Korean", "american" to "American", "british" to "British", "canadian" to "Canadian",
        "mexican" to "Mexican", "european" to "European", "african" to "African", "asian" to "Asian",
        "australian" to "Australian", "irish" to "Irish", "scottish" to "Scottish", "indian" to "Indian",
        "russian" to "Russian", "brazilian" to "Brazilian", "america" to "America", "europe" to "Europe",
        "africa" to "Africa", "asia" to "Asia", "australia" to "Australia", "canada" to "Canada",
        "mexico" to "Mexico", "england" to "England", "ireland" to "Ireland", "scotland" to "Scotland",
        "wales" to "Wales", "france" to "France", "germany" to "Germany", "italy" to "Italy", "spain" to "Spain",
        "portugal" to "Portugal", "japan" to "Japan", "brazil" to "Brazil", "russia" to "Russia",
        "london" to "London", "tottenham" to "Tottenham", "tv" to "TV", "usa" to "USA", "uk" to "UK", "nfl" to "NFL",
        "nba" to "NBA", "mlb" to "MLB", "nhl" to "NHL", "fbi" to "FBI", "ceo" to "CEO", "dvd" to "DVD",
        "atm" to "ATM",
        "netflix" to "Netflix", "google" to "Google", "amazon" to "Amazon", "spotify" to "Spotify",
        "youtube" to "YouTube", "facebook" to "Facebook", "instagram" to "Instagram", "disney" to "Disney",
        "starbucks" to "Starbucks", "costco" to "Costco", "walmart" to "Walmart", "uber" to "Uber",
        "venmo" to "Venmo", "paypal" to "PayPal", "hulu" to "Hulu", "tiktok" to "TikTok", "iphone" to "iPhone",
        "ipad" to "iPad", "airpods" to "AirPods", "xbox" to "Xbox", "playstation" to "PlayStation",
        "nintendo" to "Nintendo", "chipotle" to "Chipotle", "lyft" to "Lyft", "doordash" to "DoorDash",
        "etsy" to "Etsy", "ebay" to "eBay", "whatsapp" to "WhatsApp", "linkedin" to "LinkedIn", "pixar" to "Pixar",
        "wegmans" to "Wegmans", "zillow" to "Zillow",
    )

    /** Names made of two words, each capitalised only as part of the name: "Apple Health", but "an apple" and "my health". */
    val PHRASES: Map<String, Set<String>> = mapOf(
        "apple" to setOf("health", "music", "pay", "watch", "store", "maps", "card", "pencil", "news", "books", "fitness", "arcade", "intelligence"),
        "google" to setOf("sheets", "docs", "drive", "maps", "photos", "calendar", "meet", "home", "pay", "chat", "slides", "forms", "classroom", "assistant"),
        "amazon" to setOf("prime", "fresh", "music", "alexa"),
        "spotify" to setOf("premium", "wrapped"),
        "disney" to setOf("plus"),
        "premier" to setOf("league"),
        "champions" to setOf("league"),
        "super" to setOf("bowl"),
        "world" to setOf("cup", "series"),
    )

    /** Common pairs ("new year", "good morning"): a fix that makes one with the word before gets a small push, so
     *  "new tear" becomes "new year" when the tap was near the y. See Autocorrect.pairBonus. Same list on iPhone. */
    val PAIRS: Map<String, Set<String>> = mapOf(
        "new" to setOf("year", "years", "york", "job", "house", "car", "phone"),
        "happy" to setOf("birthday", "holidays", "anniversary", "new", "hour"),
        "merry" to setOf("christmas"),
        "next" to setOf("year", "week", "month", "time", "weekend"),
        "last" to setOf("year", "week", "month", "time", "night", "weekend"),
        "this" to setOf("year", "week", "month", "weekend", "morning", "afternoon", "evening"),
        "good" to setOf("morning", "night", "luck", "job", "idea", "time"),
        "thank" to setOf("you", "god"),
        "thanks" to setOf("for"),
        "see" to setOf("you"),
        "love" to setOf("you"),
        "miss" to setOf("you"),
        "let" to setOf("me", "us"),
        "on" to setOf("the", "my", "way"),
        "in" to setOf("the", "a", "my"),
        "of" to setOf("the", "course"),
        "at" to setOf("the", "home", "work"),
        "a" to setOf("lot", "few", "little"),
        "pick" to setOf("up"),
    )

    /** Real words that are usually a contraction at the start of a sentence or after these words. */
    val CONTEXTUAL: Map<String, Pair<String, Set<String>>> = mapOf(
        "its" to ("it's" to setOf("and", "but", "so", "think", "know", "because", "cause", "cuz", "guess", "hope", "sure", "maybe",
            "if", "when", "now", "yes", "yeah", "oh", "ok", "okay", "said", "thought", "since", "hey", "lol", "k")),
        "lets" to ("let's" to setOf("so", "ok", "okay", "k", "then", "now", "and", "but", "yes", "yeah", "oh", "come", "well")),
        "march" to ("March" to setOf("in", "since", "until", "till", "by", "early", "late", "mid", "next", "last", "of", "from", "through", "before", "after")),
        "may" to ("May" to setOf("in", "since", "until", "till", "by", "early", "late", "mid", "next", "last", "of", "from", "through", "before", "after")),
    )

    /** Real words that are rare in messages, so they're the contraction unless the word before says otherwise
     *  ("K ill be there" is "I'll", "feeling ill" isn't; "I'd", but "your id"). */
    val MOSTLY: Map<String, Pair<String, Set<String>>> = mapOf(
        "ill" to ("I'll" to setOf("feel", "feels", "feeling", "felt", "fell", "fall", "falls", "is", "was", "be", "been", "being", "am",
            "are", "were", "very", "really", "quite", "too", "get", "gets", "got", "getting", "look", "looks",
            "looked", "seem", "seems", "seemed", "sound", "sounds", "an", "mentally", "terminally", "critically",
            "seriously", "gravely", "chronically", "become", "became", "of", "speak", "spoke")),
        "id" to ("I'd" to setOf("your", "my", "his", "her", "their", "our", "the", "an", "a", "photo", "user", "student", "apple",
            "caller", "valid", "new", "with", "no", "show", "check", "need", "lost", "same", "and", "or")),
    )

    /** How common each is (same scale as the dictionary: a log share of all words). Used when higher than the dictionary's. */
    val FREQUENCY = mapOf(
        "im" to -5.0, "its" to -5.5, "dont" to -5.5, "thats" to -5.5, "ive" to -6.0, "cant" to -6.0, "whats" to -6.0, "youre" to -6.0,
        "didnt" to -6.0, "wont" to -6.5, "doesnt" to -6.5, "isnt" to -6.5, "wasnt" to -6.5, "theyre" to -6.5, "theres" to -6.5,
        "lets" to -6.5, "ill" to -6.5, "id" to -6.5, "hes" to -7.0, "shes" to -7.0, "heres" to -7.0, "youll" to -7.0, "arent" to -7.0,
        "couldnt" to -7.0, "wouldnt" to -7.0, "havent" to -7.0, "youve" to -7.5, "weve" to -7.5, "wheres" to -7.5, "whos" to -7.5,
        "shouldnt" to -7.5, "hasnt" to -7.5, "theyll" to -8.0, "theyve" to -8.0, "youd" to -8.0, "aint" to -8.0, "werent" to -8.0,
        "hadnt" to -8.5, "itll" to -8.5, "thatll" to -9.0, "wouldve" to -9.0, "couldve" to -9.0, "shouldve" to -9.0,
    )

    /** The spelling of a dictionary word, given the word before it (null at the start of a sentence). */
    /** Ends of contractions and of numbers ("I'll", "3rd"): pieces the keyboard once mistook for whole words.
     *  They never join your dictionary, since "th" there would stop "th" being fixed to "the". */
    val FRAGMENTS = setOf("ll", "ve", "re", "nt", "st", "nd", "rd", "th", "s", "t", "d", "m")

    fun spell(w: String, prev: String?): String {
        (ALWAYS[w] ?: CAPITALIZED[w])?.let { return it }
        if (prev != null && PHRASES[prev]?.contains(w) == true) return w.replaceFirstChar { it.uppercaseChar() }
        val c = CONTEXTUAL[w]
        if (c != null && (prev == null || prev in c.second)) return c.first
        val m = MOSTLY[w]
        if (m != null) return if (prev != null && prev in m.second) w else m.first
        if (w in Names.COMMON) return w.replaceFirstChar { it.uppercaseChar() }
        return w
    }

    /** The other spelling of a word that can go either way ("its" ↔ "it's"), to offer in the suggestion bar. */
    fun alternative(w: String, prev: String?): String? {
        val form = (CONTEXTUAL[w] ?: MOSTLY[w])?.first ?: return null
        return if (spell(w, prev) == w) form else w
    }

    /** The word before the cursor, lowercased, or null at the start of a sentence. [before] is the text before the word. */
    fun previousWord(before: String): String? {
        val t = before.trimEnd(' ', '\t')
        if (t.isEmpty() || t.endsWith("\n") || t.endsWith(".") || t.endsWith("!") || t.endsWith("?")) return null
        return t.takeLastWhile { it.isLetter() || it == '\'' }.lowercase()
    }
}
