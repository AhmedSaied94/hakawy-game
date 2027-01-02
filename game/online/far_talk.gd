class_name FarTalk
## What can be said at a table far away. There is no writing, only these lines. The words are those of
## the recordings, letter for letter: see [method Content.line].

## The same number for everybody, so that a letter only needs to tell which one it is. The first one is
## for sitting down. Never change the order: older games have the same list.
const LINES: Dictionary[String, Array] = {
	"miser": ["اقعد اقعد، وحضّر المحفظة.", "يلا يا ابني، الشاي برد وإنت بتفكّر!", "حظ! ده حظ بس!", "شفت دي؟ دي لوحدها بكوباية شاي!",
		"أنا مابخسرش لما يبقى فيها فلوس."],
	"regular": ["تعالى يا حبيبي، هغلبك بحنّية.", "الحاج الله يرحمه كان أسرع منك.", "برافو! بس ماتتعوّدش.", "خد دي، من إيد حنينة.",
		"إيه ده؟ إنت بتغش ولا أنا كبرت؟"],
	"waiter": ["أنا مابخسرش في الدومينو.. غالبًا يعني.", "واحد ينسون يهدّي الأعصاب!", "الفصال عندنا مش عيب، ده رياضة.",
		"أنا الليلة مش بمشي، أنا بطير!", "الوش ده عليّا أنا. هشيلها وأنا مش بتنفس."],
	"boss": ["نوّرت القهوة! الناس سألت عليك امبارح.", "اتأخرت ليه؟ الشاي برد وأنا مستنياك.", "الله ينوّر! الشغل النضيف بيبان.",
		"سعر واحد، وكلمة واحدة.", "اللي عايز يتخانق، الشارع واسع!"],
	"sultan": ["طيب، الليلة نشوف مين فينا قهوته هتتملي.", "زبونك المفضّل قاعد عندي دلوقتي. وبيسلّم عليك.",
		"تعبتني يا ابني. تعالى نتصالح، والشارع يكفّي قهوتين.", "إشاعات؟ أنا؟ ده أنا بحبك والله!", "مين اللي قال للحي على كراسيّا؟!"],
	"n6": ["يا كبير، طلبي بسرعة قبل الماتش!", "خدهم بسرعة قبل ما أصرفهم!", "طب قولها تاني كده!", "عالمي!", "أنا رايح قهوة الميدان."],
}
## When they have won the match, and when they have lost it.
const WON: Dictionary[String, String] = {"miser": "هات المعلوم! والمشاريب عليك.", "regular": "المشاريب على حسابك يا حبيبي.",
	"waiter": "جوووون! الشاي على حساب اللي خسر!", "boss": "ألف مبروك! الشربات علينا، والحساب عليكم.",
	"sultan": "إنت بتسمّي دي قهوة؟ دي ترابيزتين وبراد!", "n6": "عالمي!"}
const LOST: Dictionary[String, String] = {"miser": "إعادة! الدومينو دي متعلّمة!", "regular": "طيب! الدور الجاي بنضّارتي التانية.",
	"waiter": "ماشي يا ريس.. أستنى يوم القبض.", "boss": "معلش، بكرة أحسن من النهارده.",
	"sultan": "كسبت المرة دي. بس لسه الحكاية ماخلصتش.", "n6": "أنا رايح قهوة الميدان."}


## One of their lines by its number, whatever that is.
static func line(who: String, number: int) -> String:
	var lines: Array = LINES[who]
	return lines[clampi(number, 0, lines.size() - 1)]
