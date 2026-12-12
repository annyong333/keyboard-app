package com.annyong.tapkeyboard

/** Practice scoring and phrases (a port of the iPhone app's PracticeView.swift; keep the two in step). */
object Practice {
    /** How a phrase was typed, letter by letter: lined up with the phrase allowing for wrong, missing and extra letters. */
    class Score(
        val total: Int,              // letters in the phrase
        val mistakes: Int,           // wrong + missing + extra letters
        val wrongTyped: Set<Int>,    // which of the typed letters were wrong or extra (counting letters only)
        val missed: List<Char>,      // the letters you meant but didn't get
    ) {
        val percent get() = if (total > 0) maxOf(0, total - mistakes) * 100 / total else 0
    }

    fun isLetter(c: Char) = c.isLetter() || c == '\'' || c == '’'

    private fun letters(s: String) = s.lowercase().replace('’', '\'').filter { it.isLetter() || it == '\'' }.toList()

    fun score(phrase: String, typed: String): Score {
        val a = letters(phrase); val b = letters(typed); val n = a.size; val m = b.size
        val d = Array(n + 1) { IntArray(m + 1) }
        for (i in 0..n) d[i][0] = i
        for (j in 0..m) d[0][j] = j
        for (i in 1..n) for (j in 1..m) {
            d[i][j] = minOf(d[i - 1][j - 1] + (if (a[i - 1] == b[j - 1]) 0 else 1), d[i - 1][j] + 1, d[i][j - 1] + 1)
        }
        var i = n; var j = m
        val wrong = HashSet<Int>(); val missed = ArrayList<Char>()
        while (i > 0 || j > 0) {
            if (i > 0 && j > 0 && d[i][j] == d[i - 1][j - 1] + (if (a[i - 1] == b[j - 1]) 0 else 1)) {
                if (a[i - 1] != b[j - 1]) { wrong.add(j - 1); missed.add(a[i - 1]) }
                i--; j--
            } else if (i > 0 && d[i][j] == d[i - 1][j] + 1) { missed.add(a[i - 1]); i-- }
            else { wrong.add(j - 1); j-- }
        }
        return Score(n, d[n][m], wrong, missed.reversed())
    }

    /** "e ×2, r" for a list of letters. */
    fun tally(cs: List<Char>): String =
        cs.filter { it != '\'' }.groupingBy { it }.eachCount().entries
            .sortedWith(compareByDescending<Map.Entry<Char, Int>> { it.value }.thenBy { it.key })
            .joinToString(", ") { if (it.value > 1) "${it.key} ×${it.value}" else "${it.key}" }

    /** Everyday messages: common words, every letter, a few apostrophes. */
    val phrases = listOf(
        "I'm running a little late but I'll be there soon",
        "Can you pick up some milk on the way home",
        "It's going to be cold this weekend so bring a jacket",
        "Let's grab dinner Friday if you're free",
        "I don't think that's going to work for me",
        "The quick brown fox jumps over the lazy dog",
        "What time does the game start tonight",
        "Thanks for the help yesterday it made a big difference",
        "Just checked and the package should arrive tomorrow",
        "Do you want to watch a movie later",
        "I can't find my keys have you seen them anywhere",
        "We should plan a trip somewhere warm this winter",
        "Happy birthday hope you have an amazing day",
        "Sounds good I'll call you when I get out of work",
        "Did you see the message from the school",
        "My phone is almost dead so text me instead",
        "That was the best pizza I've had in a long time",
        "Could you send me the address again please",
        "I'm not sure yet but I'll let you know by noon",
        "Traffic is terrible today so I'm taking the back roads",
        "Are we still meeting at the coffee shop",
        "Don't forget to bring the charger",
        "He said it's fine to bring a friend along",
        "Just landed and heading to the hotel now",
        "Please remember to lock the back door",
        "They're playing really well this season",
        "We need to buy groceries before the weekend",
        "I'll be working from home for the rest of the week",
        "Who's driving to the party on Saturday",
        "Zoe brought fresh juice and quick snacks for everyone",
        "You're right I should have asked first",
        "The meeting moved to three so we have extra time",
        "Can't wait to see you next month",
        "Let me know when you're on your way",
        "It's been a crazy week but things are calming down",
        "Jack quietly fixed the wobbly table by the window",
        "I just started reading a new book and it's great",
        "What do you want for dinner tonight",
        "We're almost there just a few more minutes",
        "Grab an extra box of pens from the supply room",
    )
}
