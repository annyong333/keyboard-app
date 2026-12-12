import Foundation

/// The emoji panel's tabs (after "recently used"), 32 each: 4 rows of 8. Kept identical to the Android copy in Emoji.kt.
enum Emoji {
    static let recentIcon = "🕘"
    /// Shown under "recently used" until you've picked some yourself.
    static let starter = ["😂", "❤️", "👍", "🙏", "😭", "😊", "🥰", "😍", "🔥", "✨", "🎉", "😅", "🤣", "😘", "💯", "👀", "🙌", "😎", "😁", "🤔", "🥲", "🙄", "😢", "💪", "👏", "😉", "🤗", "😴", "😬", "🤷", "🤦", "👋"]
    static let perPage = 32
    static let tabs: [(icon: String, name: String, list: [String])] = [
        ("😀", "Happy", ["😀", "😃", "😄", "😁", "😆", "😅", "🤣", "😂", "🙂", "🙃", "😉", "😊", "😇", "🥰", "😍", "🤩", "😘", "😗", "☺️", "😚", "😙", "🥲", "😋", "😛", "😜", "🤪", "😝", "🤑", "🤗", "🤭", "😌", "😎"]),
        ("🤔", "More faces", ["🤔", "🫡", "🤫", "🤐", "🤨", "😐", "😑", "😶", "🫥", "😏", "😒", "🙄", "😬", "😮‍💨", "🤥", "😪", "🤤", "😴", "😷", "🤒", "🤕", "🤢", "🤮", "🥵", "🥶", "🥴", "😵‍💫", "🤯", "🤠", "🥳", "🤓", "🧐"]),
        ("😢", "Sad and angry", ["😕", "😟", "🙁", "☹️", "😮", "😯", "😲", "😳", "🥺", "🥹", "😦", "😧", "😨", "😰", "😥", "😢", "😭", "😱", "😖", "😣", "😞", "😓", "😩", "😫", "🥱", "😤", "😡", "😠", "🤬", "😈", "💀", "💩"]),
        ("👍", "Hands and people", ["👍", "👎", "👌", "🤌", "✌️", "🤞", "🤟", "🤘", "🤙", "👈", "👉", "👆", "👇", "☝️", "✋", "🖐️", "👋", "🤚", "👏", "🙌", "👐", "🤲", "🙏", "🤝", "💪", "✍️", "🫶", "👀", "🧠", "🤷", "🤦", "🙋"]),
        ("❤️", "Hearts and symbols", ["❤️", "🧡", "💛", "💚", "💙", "💜", "🖤", "🤍", "🤎", "💔", "❣️", "💕", "💞", "💓", "💗", "💖", "💘", "💝", "💯", "✨", "⭐", "🌟", "💫", "🔥", "💥", "✅", "❌", "❗", "❓", "‼️", "💤", "💬"]),
        ("🐶", "Animals and nature", ["🐶", "🐱", "🐭", "🐹", "🐰", "🦊", "🐻", "🐼", "🐨", "🐯", "🦁", "🐮", "🐷", "🐸", "🐵", "🐔", "🐧", "🐦", "🦄", "🐝", "🦋", "🐢", "🐍", "🐙", "🐬", "🐳", "🌸", "🌹", "🌻", "🌲", "🌈", "☀️"]),
        ("🍕", "Food and drink", ["🍕", "🍔", "🍟", "🌭", "🌮", "🌯", "🥗", "🍝", "🍜", "🍣", "🍱", "🥪", "🥓", "🍳", "🥞", "🧇", "🍩", "🍪", "🎂", "🍰", "🧁", "🍫", "🍿", "🍎", "🍓", "🍉", "🍌", "🥑", "☕", "🍺", "🍷", "🍹"]),
        ("⚽", "Activities, travel and things", ["⚽", "🏀", "🏈", "⚾", "🎾", "🏐", "⛳", "🏆", "🎉", "🎊", "🎈", "🎁", "🎄", "🎃", "🎮", "🎵", "🎶", "🎬", "📸", "🚗", "✈️", "🏖️", "🏠", "💻", "📱", "💡", "💰", "📅", "⏰", "🛒", "💊", "🎯"]),
    ]

    /// Emoji offered in the suggestion bar when you type these words ("pizza" → 🍕). Same list as Emoji.kt.
    static let words: [String: String] = [
        "love": "❤️", "heart": "❤️", "loves": "❤️", "lol": "😂", "haha": "😂", "hahaha": "😂", "lmao": "🤣", "funny": "😂",
        "laugh": "😂", "laughing": "😂", "hilarious": "🤣", "happy": "😊", "smile": "😊", "glad": "😊", "yay": "🥳",
        "sad": "😢", "cry": "😭", "crying": "😭", "tears": "😭", "upset": "😞", "angry": "😠", "mad": "😡", "annoyed": "😒",
        "ugh": "😩", "kiss": "😘", "kisses": "😘", "cute": "🥰", "adorable": "🥰", "cool": "😎", "think": "🤔",
        "thinking": "🤔", "hmm": "🤔", "wondering": "🤔", "sleep": "😴", "sleepy": "😴", "tired": "😴", "bed": "😴",
        "sick": "🤒", "ill": "🤒", "wow": "😮", "omg": "😱", "scared": "😱", "shocked": "😱", "nervous": "😬", "awkward": "😬",
        "oops": "😅", "sorry": "😔", "please": "🙏", "thanks": "🙏", "thank": "🙏", "thx": "🙏", "pray": "🙏", "praying": "🙏",
        "blessed": "🙏", "yes": "👍", "ok": "👍", "okay": "👍", "good": "👍", "great": "👍", "nice": "👍", "sure": "👍",
        "deal": "🤝", "bad": "👎", "clap": "👏", "congrats": "🎉", "congratulations": "🎉", "party": "🎉", "celebrate": "🎉",
        "birthday": "🎂", "bday": "🎂", "cake": "🎂", "strong": "💪", "gym": "💪", "workout": "💪", "fire": "🔥", "hot": "🔥",
        "lit": "🔥", "eyes": "👀", "look": "👀", "watching": "👀", "hi": "👋", "hello": "👋", "hey": "👋", "bye": "👋",
        "wave": "👋", "crazy": "🤪", "silly": "🤪", "nerd": "🤓", "cowboy": "🤠", "ghost": "👻", "devil": "😈", "skull": "💀",
        "dead": "💀", "poop": "💩", "shrug": "🤷", "idk": "🤷", "facepalm": "🤦", "perfect": "💯", "hundred": "💯",
        "sparkle": "✨", "magic": "✨", "star": "⭐", "stars": "🌟", "broken": "💔", "heartbroken": "💔", "peace": "✌️",
        "fingers": "🤞", "luck": "🤞", "hope": "🤞", "rock": "🤘", "brain": "🧠", "smart": "🧠", "zzz": "💤", "pizza": "🍕",
        "burger": "🍔", "hamburger": "🍔", "fries": "🍟", "hotdog": "🌭", "taco": "🌮", "tacos": "🌮", "burrito": "🌯",
        "salad": "🥗", "pasta": "🍝", "spaghetti": "🍝", "ramen": "🍜", "noodles": "🍜", "sushi": "🍣", "sandwich": "🥪",
        "bacon": "🥓", "eggs": "🍳", "breakfast": "🍳", "pancakes": "🥞", "waffles": "🧇", "donut": "🍩", "donuts": "🍩",
        "cookie": "🍪", "cookies": "🍪", "cupcake": "🧁", "chocolate": "🍫", "popcorn": "🍿", "apple": "🍎",
        "strawberry": "🍓", "watermelon": "🍉", "banana": "🍌", "avocado": "🥑", "coffee": "☕", "tea": "☕", "beer": "🍺",
        "beers": "🍺", "wine": "🍷", "drinks": "🍹", "drink": "🍹", "cocktail": "🍹", "dog": "🐶", "dogs": "🐶", "puppy": "🐶",
        "cat": "🐱", "cats": "🐱", "kitty": "🐱", "mouse": "🐭", "bunny": "🐰", "rabbit": "🐰", "fox": "🦊", "bear": "🐻",
        "panda": "🐼", "tiger": "🐯", "lion": "🦁", "cow": "🐮", "pig": "🐷", "frog": "🐸", "monkey": "🐵", "chicken": "🐔",
        "penguin": "🐧", "bird": "🐦", "unicorn": "🦄", "bee": "🐝", "butterfly": "🦋", "turtle": "🐢", "snake": "🐍",
        "octopus": "🐙", "dolphin": "🐬", "whale": "🐳", "flower": "🌸", "flowers": "🌸", "rose": "🌹", "roses": "🌹",
        "sunflower": "🌻", "tree": "🌲", "rainbow": "🌈", "sun": "☀️", "sunny": "☀️", "soccer": "⚽", "basketball": "🏀",
        "football": "🏈", "baseball": "⚾", "tennis": "🎾", "volleyball": "🏐", "golf": "⛳", "trophy": "🏆", "win": "🏆",
        "winner": "🏆", "champion": "🏆", "balloon": "🎈", "gift": "🎁", "present": "🎁", "christmas": "🎄",
        "halloween": "🎃", "game": "🎮", "games": "🎮", "gaming": "🎮", "music": "🎵", "song": "🎶", "songs": "🎶",
        "movie": "🎬", "movies": "🎬", "photo": "📸", "photos": "📸", "picture": "📸", "pic": "📸", "pics": "📸",
        "camera": "📸", "car": "🚗", "drive": "🚗", "driving": "🚗", "plane": "✈️", "flight": "✈️", "flying": "✈️",
        "travel": "✈️", "beach": "🏖️", "vacation": "🏖️", "home": "🏠", "house": "🏠", "computer": "💻", "laptop": "💻",
        "work": "💻", "phone": "📱", "text": "📱", "call": "📱", "idea": "💡", "money": "💰", "cash": "💰", "rich": "💰",
        "calendar": "📅", "date": "📅", "time": "⏰", "late": "⏰", "alarm": "⏰", "shopping": "🛒", "groceries": "🛒",
        "medicine": "💊", "pills": "💊", "goal": "🎯", "target": "🎯", "check": "✅", "done": "✅", "wrong": "❌",
        "chat": "💬", "message": "💬", "hug": "🤗", "hugs": "🤗", "secret": "🤫", "quiet": "🤫", "shh": "🤫", "mind": "🤯",
        "crown": "👑"
    ]
}
