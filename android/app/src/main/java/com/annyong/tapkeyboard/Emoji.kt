package com.annyong.tapkeyboard

/** The emoji panel's tabs (after "recently used"), 32 each: 4 rows of 8. Kept identical to the iPhone copy in Emoji.swift. */
object Emoji {
    const val RECENT_ICON = "🕘"
    /** Shown under "recently used" until you've picked some yourself. */
    val STARTER = listOf("😂", "❤️", "👍", "🙏", "😭", "😊", "🥰", "😍", "🔥", "✨", "🎉", "😅", "🤣", "😘", "💯", "👀", "🙌", "😎", "😁", "🤔", "🥲", "🙄", "😢", "💪", "👏", "😉", "🤗", "😴", "😬", "🤷", "🤦", "👋")
    const val PER_PAGE = 32
    class Tab(val icon: String, val name: String, val list: List<String>)
    val TABS = listOf(
        Tab("😀", "Happy", listOf("😀", "😃", "😄", "😁", "😆", "😅", "🤣", "😂", "🙂", "🙃", "😉", "😊", "😇", "🥰", "😍", "🤩", "😘", "😗", "☺️", "😚", "😙", "🥲", "😋", "😛", "😜", "🤪", "😝", "🤑", "🤗", "🤭", "😌", "😎")),
        Tab("🤔", "More faces", listOf("🤔", "🫡", "🤫", "🤐", "🤨", "😐", "😑", "😶", "🫥", "😏", "😒", "🙄", "😬", "😮‍💨", "🤥", "😪", "🤤", "😴", "😷", "🤒", "🤕", "🤢", "🤮", "🥵", "🥶", "🥴", "😵‍💫", "🤯", "🤠", "🥳", "🤓", "🧐")),
        Tab("😢", "Sad and angry", listOf("😕", "😟", "🙁", "☹️", "😮", "😯", "😲", "😳", "🥺", "🥹", "😦", "😧", "😨", "😰", "😥", "😢", "😭", "😱", "😖", "😣", "😞", "😓", "😩", "😫", "🥱", "😤", "😡", "😠", "🤬", "😈", "💀", "💩")),
        Tab("👍", "Hands and people", listOf("👍", "👎", "👌", "🤌", "✌️", "🤞", "🤟", "🤘", "🤙", "👈", "👉", "👆", "👇", "☝️", "✋", "🖐️", "👋", "🤚", "👏", "🙌", "👐", "🤲", "🙏", "🤝", "💪", "✍️", "🫶", "👀", "🧠", "🤷", "🤦", "🙋")),
        Tab("❤️", "Hearts and symbols", listOf("❤️", "🧡", "💛", "💚", "💙", "💜", "🖤", "🤍", "🤎", "💔", "❣️", "💕", "💞", "💓", "💗", "💖", "💘", "💝", "💯", "✨", "⭐", "🌟", "💫", "🔥", "💥", "✅", "❌", "❗", "❓", "‼️", "💤", "💬")),
        Tab("🐶", "Animals and nature", listOf("🐶", "🐱", "🐭", "🐹", "🐰", "🦊", "🐻", "🐼", "🐨", "🐯", "🦁", "🐮", "🐷", "🐸", "🐵", "🐔", "🐧", "🐦", "🦄", "🐝", "🦋", "🐢", "🐍", "🐙", "🐬", "🐳", "🌸", "🌹", "🌻", "🌲", "🌈", "☀️")),
        Tab("🍕", "Food and drink", listOf("🍕", "🍔", "🍟", "🌭", "🌮", "🌯", "🥗", "🍝", "🍜", "🍣", "🍱", "🥪", "🥓", "🍳", "🥞", "🧇", "🍩", "🍪", "🎂", "🍰", "🧁", "🍫", "🍿", "🍎", "🍓", "🍉", "🍌", "🥑", "☕", "🍺", "🍷", "🍹")),
        Tab("⚽", "Activities, travel and things", listOf("⚽", "🏀", "🏈", "⚾", "🎾", "🏐", "⛳", "🏆", "🎉", "🎊", "🎈", "🎁", "🎄", "🎃", "🎮", "🎵", "🎶", "🎬", "📸", "🚗", "✈️", "🏖️", "🏠", "💻", "📱", "💡", "💰", "📅", "⏰", "🛒", "💊", "🎯")),
    )

    /** Emoji offered in the suggestion bar when you type these words ("pizza" → 🍕). Same list as Emoji.swift. */
    val WORDS = mapOf(
        "love" to "❤️", "heart" to "❤️", "loves" to "❤️", "lol" to "😂", "haha" to "😂", "hahaha" to "😂", "lmao" to "🤣",
        "funny" to "😂", "laugh" to "😂", "laughing" to "😂", "hilarious" to "🤣", "happy" to "😊", "smile" to "😊",
        "glad" to "😊", "yay" to "🥳", "sad" to "😢", "cry" to "😭", "crying" to "😭", "tears" to "😭", "upset" to "😞",
        "angry" to "😠", "mad" to "😡", "annoyed" to "😒", "ugh" to "😩", "kiss" to "😘", "kisses" to "😘", "cute" to "🥰",
        "adorable" to "🥰", "cool" to "😎", "think" to "🤔", "thinking" to "🤔", "hmm" to "🤔", "wondering" to "🤔",
        "sleep" to "😴", "sleepy" to "😴", "tired" to "😴", "bed" to "😴", "sick" to "🤒", "ill" to "🤒", "wow" to "😮",
        "omg" to "😱", "scared" to "😱", "shocked" to "😱", "nervous" to "😬", "awkward" to "😬", "oops" to "😅",
        "sorry" to "😔", "please" to "🙏", "thanks" to "🙏", "thank" to "🙏", "thx" to "🙏", "pray" to "🙏",
        "praying" to "🙏", "blessed" to "🙏", "yes" to "👍", "ok" to "👍", "okay" to "👍", "good" to "👍", "great" to "👍",
        "nice" to "👍", "sure" to "👍", "deal" to "🤝", "bad" to "👎", "clap" to "👏", "congrats" to "🎉",
        "congratulations" to "🎉", "party" to "🎉", "celebrate" to "🎉", "birthday" to "🎂", "bday" to "🎂", "cake" to "🎂",
        "strong" to "💪", "gym" to "💪", "workout" to "💪", "fire" to "🔥", "hot" to "🔥", "lit" to "🔥", "eyes" to "👀",
        "look" to "👀", "watching" to "👀", "hi" to "👋", "hello" to "👋", "hey" to "👋", "bye" to "👋", "wave" to "👋",
        "crazy" to "🤪", "silly" to "🤪", "nerd" to "🤓", "cowboy" to "🤠", "ghost" to "👻", "devil" to "😈", "skull" to "💀",
        "dead" to "💀", "poop" to "💩", "shrug" to "🤷", "idk" to "🤷", "facepalm" to "🤦", "perfect" to "💯",
        "hundred" to "💯", "sparkle" to "✨", "magic" to "✨", "star" to "⭐", "stars" to "🌟", "broken" to "💔",
        "heartbroken" to "💔", "peace" to "✌️", "fingers" to "🤞", "luck" to "🤞", "hope" to "🤞", "rock" to "🤘",
        "brain" to "🧠", "smart" to "🧠", "zzz" to "💤", "pizza" to "🍕", "burger" to "🍔", "hamburger" to "🍔",
        "fries" to "🍟", "hotdog" to "🌭", "taco" to "🌮", "tacos" to "🌮", "burrito" to "🌯", "salad" to "🥗",
        "pasta" to "🍝", "spaghetti" to "🍝", "ramen" to "🍜", "noodles" to "🍜", "sushi" to "🍣", "sandwich" to "🥪",
        "bacon" to "🥓", "eggs" to "🍳", "breakfast" to "🍳", "pancakes" to "🥞", "waffles" to "🧇", "donut" to "🍩",
        "donuts" to "🍩", "cookie" to "🍪", "cookies" to "🍪", "cupcake" to "🧁", "chocolate" to "🍫", "popcorn" to "🍿",
        "apple" to "🍎", "strawberry" to "🍓", "watermelon" to "🍉", "banana" to "🍌", "avocado" to "🥑", "coffee" to "☕",
        "tea" to "☕", "beer" to "🍺", "beers" to "🍺", "wine" to "🍷", "drinks" to "🍹", "drink" to "🍹", "cocktail" to "🍹",
        "dog" to "🐶", "dogs" to "🐶", "puppy" to "🐶", "cat" to "🐱", "cats" to "🐱", "kitty" to "🐱", "mouse" to "🐭",
        "bunny" to "🐰", "rabbit" to "🐰", "fox" to "🦊", "bear" to "🐻", "panda" to "🐼", "tiger" to "🐯", "lion" to "🦁",
        "cow" to "🐮", "pig" to "🐷", "frog" to "🐸", "monkey" to "🐵", "chicken" to "🐔", "penguin" to "🐧", "bird" to "🐦",
        "unicorn" to "🦄", "bee" to "🐝", "butterfly" to "🦋", "turtle" to "🐢", "snake" to "🐍", "octopus" to "🐙",
        "dolphin" to "🐬", "whale" to "🐳", "flower" to "🌸", "flowers" to "🌸", "rose" to "🌹", "roses" to "🌹",
        "sunflower" to "🌻", "tree" to "🌲", "rainbow" to "🌈", "sun" to "☀️", "sunny" to "☀️", "soccer" to "⚽",
        "basketball" to "🏀", "football" to "🏈", "baseball" to "⚾", "tennis" to "🎾", "volleyball" to "🏐", "golf" to "⛳",
        "trophy" to "🏆", "win" to "🏆", "winner" to "🏆", "champion" to "🏆", "balloon" to "🎈", "gift" to "🎁",
        "present" to "🎁", "christmas" to "🎄", "halloween" to "🎃", "game" to "🎮", "games" to "🎮", "gaming" to "🎮",
        "music" to "🎵", "song" to "🎶", "songs" to "🎶", "movie" to "🎬", "movies" to "🎬", "photo" to "📸",
        "photos" to "📸", "picture" to "📸", "pic" to "📸", "pics" to "📸", "camera" to "📸", "car" to "🚗", "drive" to "🚗",
        "driving" to "🚗", "plane" to "✈️", "flight" to "✈️", "flying" to "✈️", "travel" to "✈️", "beach" to "🏖️",
        "vacation" to "🏖️", "home" to "🏠", "house" to "🏠", "computer" to "💻", "laptop" to "💻", "work" to "💻",
        "phone" to "📱", "text" to "📱", "call" to "📱", "idea" to "💡", "money" to "💰", "cash" to "💰", "rich" to "💰",
        "calendar" to "📅", "date" to "📅", "time" to "⏰", "late" to "⏰", "alarm" to "⏰", "shopping" to "🛒",
        "groceries" to "🛒", "medicine" to "💊", "pills" to "💊", "goal" to "🎯", "target" to "🎯", "check" to "✅",
        "done" to "✅", "wrong" to "❌", "chat" to "💬", "message" to "💬", "hug" to "🤗", "hugs" to "🤗", "secret" to "🤫",
        "quiet" to "🤫", "shh" to "🤫", "mind" to "🤯", "crown" to "👑"
    )
}
