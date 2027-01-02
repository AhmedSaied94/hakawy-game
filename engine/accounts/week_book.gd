class_name WeekBook
extends RefCounted
## What came in and what went out since the last payday, each kind of it in one line of the ledger.

const SALES := "sales"
const TIPS := "tips"
const REWARDS := "rewards"
const PARTIES := "parties"
const GAMES := "games"
const RIVAL := "rival"
const OTHER := "other"
const SHOP := "shop"
const STREET := "street"
const CHOICES := "choices"
const WAGES := "wages"
const RENT := "rent"
const BILLS := "bills"
const STOCK := "stock"
const BRANCHES := "branches"
const REPAIRS := "repairs"
const NEW_BRANCHES := "new_branches"
## Every line, in the order in which it is written down.
const NAMES: Dictionary[String, String] = {
	SALES: "مبيعات القهوة", TIPS: "بقشيش", REWARDS: "جوايز الليالي", PARTIES: "ليالي المناسبات", GAMES: "مكسب الألعاب",
	BRANCHES: "إيراد الفروع", RIVAL: "فرق زباين الشارع", OTHER: "حاجات تانية", WAGES: "قبض العمال", RENT: "الإيجار", BILLS: "الفواتير",
	STOCK: "الخامات", REPAIRS: "التصليحات", SHOP: "الدكان", NEW_BRANCHES: "فتح فروع", STREET: "حركات الشارع", CHOICES: "مصاريف قراراتك",
}
## Money that only changes hands, such as a loan, is no income and no expense. It has no line.
const NOWHERE := ""

## Kind to its sum: more than nothing came in, less went out.
var sums: Dictionary[String, int] = {}


func add(what: String, amount: int) -> void:
	if amount and NAMES.has(what):
		sums[what] = sums.get(what, 0) + amount


## [[name, how much], ...] of everything that came in.
func came_in() -> Array:
	return _lines(1)


## The same for what went out. The sums are written without a sign.
func went_out() -> Array:
	return _lines(-1)


static func total(lines: Array) -> int:
	return lines.reduce(func(sum: int, line: Array) -> int: return sum + line[1], 0)


func profit() -> int:
	return sums.values().reduce(func(sum: int, amount: int) -> int: return sum + amount, 0)


func _lines(sign_of_it: int) -> Array:
	var lines := []
	for what in NAMES:
		var amount: int = sums.get(what, 0) * sign_of_it
		if amount > 0:
			lines.append([NAMES[what], amount])
	return lines
