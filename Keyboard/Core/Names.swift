import Foundation

/// People's names: capitalised wherever they're typed, the way "i" becomes "I". Kept identical to the Android copy in Names.kt.
enum Names {
    /// Common first names that aren't also everyday words.
    static let common: Set<String> = [
        "aaron", "abby", "abigail", "adam", "addison", "adrian", "aiden", "alan", "albert", "alex", "alexa",
        "alexander", "alexandra", "alexis", "alice", "alicia", "alison", "allison", "alyssa", "amanda", "amelia",
        "amy", "andrea", "andrew", "angela", "angelina", "anna", "annabelle", "anne", "annie", "anthony", "antonio",
        "ariana", "ariel", "arthur", "ashley", "aubrey", "audrey", "austin", "ava", "avery", "barbara", "beatrice",
        "ben", "benjamin", "bethany", "betty", "beverly", "blake", "bradley", "brandon", "brenda", "brendan",
        "brian", "brianna", "brittany", "brooke", "bryan", "caitlin", "caleb", "cameron", "camila", "carl", "carla",
        "carlos", "carmen", "caroline", "carolyn", "cassandra", "catherine", "charles", "charlie", "charlotte",
        "chelsea", "cheryl", "chloe", "christian", "christina", "christine", "christopher", "cindy", "claire",
        "clara", "claudia", "colin", "connor", "craig", "cynthia", "daniel", "danielle", "david", "deborah", "debra",
        "denise", "dennis", "derek", "diana", "diane", "dominic", "donald", "donna", "dorothy", "dylan", "edward",
        "eleanor", "elena", "eli", "elijah", "elizabeth", "ella", "ellie", "emily", "emma", "eric", "erica", "erik",
        "erin", "ethan", "eva", "evan", "evelyn", "fiona", "francesca", "gabriel", "gabriella", "gabrielle", "gary",
        "george", "georgia", "gerald", "gloria", "gregory", "hailey", "hannah", "harold", "harper", "harrison",
        "harry", "hayden", "helen", "henry", "hillary", "ian", "isaac", "isabel", "isabella", "isabelle", "isaiah",
        "jacob", "jacqueline", "jake", "jamie", "janet", "janice", "jared", "jason", "jeffrey", "jennifer", "jenny",
        "jeremy", "jesse", "jessica", "joan", "joanna", "joe", "joel", "john", "jonathan", "jordan", "jose",
        "joseph", "joshua", "joyce", "juan", "julia", "julian", "julie", "justin", "karen", "katherine", "kathleen",
        "kathryn", "kathy", "katie", "kayla", "keith", "kelly", "kenneth", "kevin", "kimberly", "kristen", "kyle",
        "laura", "lauren", "leah", "leo", "leonard", "liam", "lillian", "linda", "lindsay", "lisa", "logan",
        "lorraine", "louis", "louise", "lucas", "lucy", "luis", "luke", "lydia", "madeline", "madison", "maggie",
        "mandy", "marcus", "margaret", "maria", "marie", "marilyn", "martha", "martin", "mary", "matthew", "megan",
        "melanie", "melissa", "mia", "michael", "michelle", "miguel", "mila", "molly", "monica", "nancy", "naomi",
        "natalie", "nathan", "nathaniel", "nicholas", "nicole", "noah", "nora", "olivia", "owen", "paige", "pamela",
        "patricia", "patrick", "paul", "paula", "penelope", "peter", "philip", "phillip", "rachel", "rebecca",
        "richard", "riley", "robert", "roger", "ronald", "russell", "ruth", "ryan", "samantha", "samuel", "sandra",
        "sara", "sarah", "scarlett", "scott", "sean", "sebastian", "sharon", "shirley", "sofia", "sophia", "sophie",
        "stephanie", "stephen", "steven", "susan", "tammy", "teresa", "theresa", "thomas", "timothy", "tyler",
        "valerie", "vanessa", "veronica", "victoria", "vincent", "virginia", "walter", "wendy", "william", "zachary",
        "zoe", "zoey",
    ]

    /// Names that are also everyday words ("Will", "Grace", "Mark"): never capitalised by themselves, even when
    /// someone in your contacts has one.
    static let alsoWords: Set<String> = [
        "ace", "al", "amber", "angel", "april", "art", "august", "autumn", "baker", "bill", "birdie", "bishop",
        "black", "bo", "bob", "brook", "brown", "buck", "bud", "buddy", "bunny", "candy", "carol", "carter", "cash",
        "chance", "chase", "chip", "chuck", "cliff", "cole", "colt", "cook", "crystal", "daisy", "dash", "dawn",
        "dean", "dee", "destiny", "di", "don", "drew", "duke", "dusty", "earl", "ed", "em", "faith", "flint", "flo",
        "ford", "forest", "frank", "gene", "ginger", "glen", "grace", "grant", "gray", "green", "grey", "guy",
        "harmony", "hart", "hazel", "heath", "heather", "heaven", "hill", "holly", "honey", "hope", "hunter", "iris",
        "ivy", "jack", "jade", "jasmine", "jay", "jean", "jet", "jewel", "jo", "joy", "june", "king", "kit", "lance",
        "lane", "laurel", "lee", "lily", "little", "long", "lu", "mark", "marsh", "mason", "max", "may", "melody",
        "mercy", "miles", "misty", "mo", "moss", "nick", "olive", "page", "pat", "patience", "pearl", "peg", "penny",
        "pierce", "pip", "porter", "price", "prince", "rain", "ray", "reed", "rich", "river", "rob", "robin",
        "rocky", "rod", "rose", "royal", "ruby", "rusty", "sage", "sandy", "scout", "short", "sky", "sonny", "star",
        "sterling", "stone", "storm", "sue", "sugar", "summer", "sunny", "tad", "tiny", "true", "ty", "violet",
        "viv", "wade", "ward", "white", "will", "win", "wren", "young",
    ]

    /// Whether a name from your contacts should be capitalised wherever it's typed. `commonness` is how common it is
    /// as a plain word in the dictionary (nil if it isn't one). Only names that aren't English words ("Mathys"):
    /// contacts include businesses, and "Smith Auto" or "City Health" mustn't capitalise "auto" and "health".
    /// Common first names that are in the dictionary are in `common` instead.
    static func fromContacts(_ w: String, commonness: Double?) -> Bool {
        !alsoWords.contains(w) && commonness == nil
    }

    static func capitalised(_ w: String) -> String { w.prefix(1).uppercased() + w.dropFirst() }
}
