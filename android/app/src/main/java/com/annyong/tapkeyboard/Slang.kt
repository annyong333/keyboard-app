package com.annyong.tapkeyboard

/**
 * Texting words and newer everyday words the dictionary lacks or rates far too rare, so autocorrect stops "fixing"
 * them ("lol" → "lola", "idk" → "id", "venmo" → "venom"). Same scale as the dictionary (a log share of all words);
 * used when higher than the dictionary's own count. Kept identical to the iPhone copy in Slang.swift.
 */
object Slang {
    val FREQUENCY = mapOf(
        // texting
        "lol" to -7.5, "omg" to -8.5, "idk" to -8.5, "lmk" to -9.0, "btw" to -9.0, "lmao" to -9.0, "pls" to -9.0, "haha" to -8.5,
        "hahaha" to -9.5, "tbh" to -9.5, "thx" to -9.5, "bc" to -9.5, "rn" to -9.5, "ur" to -9.5, "hmm" to -9.5, "tho" to -9.5,
        "kinda" to -9.5, "plz" to -10.0, "jk" to -10.0, "np" to -10.0, "ty" to -10.0, "wtf" to -10.0, "sup" to -10.0, "omw" to -10.0,
        "cuz" to -10.0, "yay" to -10.0, "dunno" to -10.0, "yea" to -10.0, "bday" to -10.5, "smh" to -10.5, "imo" to -10.5,
        "fyi" to -10.5, "gf" to -10.5, "bf" to -10.5, "nvm" to -10.5, "wyd" to -10.5, "bruh" to -10.5, "aww" to -10.5, "ew" to -10.5,
        "lemme" to -10.5, "gimme" to -10.5, "sorta" to -10.5, "gotcha" to -10.5, "pic" to -10.0, "pics" to -10.5, "fav" to -10.5,
        "hmmm" to -11.0, "brb" to -11.0, "ttyl" to -11.0, "ily" to -11.0, "yw" to -11.0, "hbu" to -11.0, "irl" to -11.0, "ikr" to -11.0,
        "ngl" to -11.0, "lmfao" to -11.0, "yikes" to -11.0, "awww" to -11.0, "vid" to -11.0, "convo" to -11.0, "fave" to -11.0,
        "tmrw" to -11.0, "dm" to -11.0, "dms" to -11.0, "omfg" to -11.5, "lolol" to -11.5, "hehe" to -11.0, "ok" to -7.0, "okay" to -6.0,
        // newer everyday words, apps and places
        "iphone" to -10.5, "ipad" to -11.0, "airpods" to -11.5, "facetime" to -11.0, "venmo" to -11.0, "spotify" to -11.0,
        "netflix" to -10.5, "uber" to -10.5, "lyft" to -11.5, "doordash" to -11.5, "instagram" to -10.5, "insta" to -11.0,
        "tiktok" to -11.0, "youtube" to -10.5, "google" to -10.0, "covid" to -10.5, "emoji" to -11.0, "emojis" to -11.5,
        "selfie" to -11.0, "wifi" to -10.5, "app" to -10.0, "apps" to -10.5, "email" to -9.5, "emails" to -10.5, "online" to -9.5,
        "podcast" to -11.0, "hashtag" to -11.5, "costco" to -11.5, "chipotle" to -12.0, "starbucks" to -11.5, "walmart" to -11.5,
        "amazon" to -11.0, "tesla" to -12.0, "unfriend" to -12.5, "retweet" to -12.0, "tweet" to -11.5, "texted" to -10.5,
        "texting" to -10.5, "autocorrect" to -12.0, "zoom" to -10.5, "gonna" to -6.5, "wanna" to -8.0, "gotta" to -8.0,
    )
}
