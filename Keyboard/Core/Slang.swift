import Foundation

/// Texting words and newer everyday words the dictionary lacks or rates far too rare, so autocorrect stops "fixing"
/// them ("lol" → "lola", "idk" → "id", "venmo" → "venom"). Same scale as the dictionary (a log share of all words);
/// used when higher than the dictionary's own count. Kept identical to the Android copy in Slang.kt.
enum Slang {
    static let frequency: [String: Double] = [
        // texting
        "lol": -7.5, "omg": -8.5, "idk": -8.5, "lmk": -9.0, "btw": -9.0, "lmao": -9.0, "pls": -9.0, "haha": -8.5,
        "hahaha": -9.5, "tbh": -9.5, "thx": -9.5, "bc": -9.5, "rn": -9.5, "ur": -9.5, "hmm": -9.5, "tho": -9.5,
        "kinda": -9.5, "plz": -10.0, "jk": -10.0, "np": -10.0, "ty": -10.0, "wtf": -10.0, "sup": -10.0, "omw": -10.0,
        "cuz": -10.0, "yay": -10.0, "dunno": -10.0, "yea": -10.0, "bday": -10.5, "smh": -10.5, "imo": -10.5,
        "fyi": -10.5, "gf": -10.5, "bf": -10.5, "nvm": -10.5, "wyd": -10.5, "bruh": -10.5, "aww": -10.5, "ew": -10.5,
        "lemme": -10.5, "gimme": -10.5, "sorta": -10.5, "gotcha": -10.5, "pic": -10.0, "pics": -10.5, "fav": -10.5,
        "hmmm": -11.0, "brb": -11.0, "ttyl": -11.0, "ily": -11.0, "yw": -11.0, "hbu": -11.0, "irl": -11.0, "ikr": -11.0,
        "ngl": -11.0, "lmfao": -11.0, "yikes": -11.0, "awww": -11.0, "vid": -11.0, "convo": -11.0, "fave": -11.0,
        "tmrw": -11.0, "dm": -11.0, "dms": -11.0, "omfg": -11.5, "lolol": -11.5, "hehe": -11.0, "ok": -7.0, "okay": -6.0,
        // newer everyday words, apps and places
        "iphone": -10.5, "ipad": -11.0, "airpods": -11.5, "facetime": -11.0, "venmo": -11.0, "spotify": -11.0,
        "netflix": -10.5, "uber": -10.5, "lyft": -11.5, "doordash": -11.5, "instagram": -10.5, "insta": -11.0,
        "tiktok": -11.0, "youtube": -10.5, "google": -10.0, "covid": -10.5, "emoji": -11.0, "emojis": -11.5,
        "selfie": -11.0, "wifi": -10.5, "app": -10.0, "apps": -10.5, "email": -9.5, "emails": -10.5, "online": -9.5,
        "podcast": -11.0, "hashtag": -11.5, "costco": -11.5, "chipotle": -12.0, "starbucks": -11.5, "walmart": -11.5,
        "amazon": -11.0, "tesla": -12.0, "unfriend": -12.5, "retweet": -12.0, "tweet": -11.5, "texted": -10.5,
        "texting": -10.5, "autocorrect": -12.0, "zoom": -10.5, "gonna": -6.5, "wanna": -8.0, "gotta": -8.0
    ]
}
