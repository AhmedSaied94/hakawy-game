class_name TableTalk
## What somebody says while they play. The words are those of the recordings, letter for letter: see
## [method Content.line].

const ASK := "ask"
const START := "start"
## The player takes long.
const IDLE := "idle"
## The player, or the other one, has made a good move.
const MINE := "mine"
const HIS := "his"
## The other one has won or lost.
const WIN := "win"
const LOSE := "lose"

## Arabic speaks about them in another way.
const WOMEN: PackedStringArray = ["regular"]

const LINES: Dictionary[String, Dictionary] = {
	"miser": {
		ASK: ["تيجي دور دومينو على المشاريب؟"],
		START: ["اقعد اقعد، وحضّر المحفظة."],
		IDLE: ["يلا يا ابني، الشاي برد وإنت بتفكّر!", "بتعدّ الحتت ولا بتعدّ فلوسك؟", "خد راحتك.. أنا مش دافع تمن الوقت."],
		MINE: ["حظ! ده حظ بس!", "بتلعب حلو.. مين علّمك؟ أكيد مش زيكا."],
		HIS: ["شفت دي؟ دي لوحدها بكوباية شاي!", "أنا مابخسرش لما يبقى فيها فلوس."],
		WIN: ["هات المعلوم! والمشاريب عليك."],
		LOSE: ["إعادة! الدومينو دي متعلّمة!"],
	},
	"regular": {
		ASK: ["تلاعبني دور كوتشينة على الحساب؟"],
		START: ["تعالى يا حبيبي، هغلبك بحنّية."],
		IDLE: ["فكّر يا ضنايا، بس الورق مابيتفهمش من البصّ.", "أنا طبخت غدا كامل وإنت لسه بتختار!", "الحاج الله يرحمه كان أسرع منك."],
		MINE: ["برافو! بس ماتتعوّدش.", "إيه ده؟ إنت بتغش ولا أنا كبرت؟"],
		HIS: ["الورقة دي كنت مستنياها من الصبح.", "خد دي، من إيد حنينة."],
		WIN: ["المشاريب على حسابك يا حبيبي."],
		LOSE: ["طيب! الدور الجاي بنضّارتي التانية."],
	},
	"coal": {
		ASK: ["فاضي تلعب عشرة؟ بس من غير زعل."],
		IDLE: ["زمان القهوة دي كانت بتسهر للفجر."],
	},
	"waiter": {
		START: ["أنا مابخسرش في الدومينو.. غالبًا يعني."],
	},
}


static func is_woman(who: String) -> bool:
	return who in WOMEN


## One of their lines for this moment, or nothing.
static func line(who: String, moment: String) -> String:
	var lines: Array = LINES.get(who, {}).get(moment, [])
	return lines.pick_random() if lines else ""
