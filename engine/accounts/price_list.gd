class_name PriceList
extends RefCounted
## What the player asks for each kind of drink, compared with what it costs everywhere else.
##
## A beautiful café that many know can ask for more. Beyond that fewer guests come, and they are
## less patient and give smaller tips.

const LEVELS: Array[float] = [0.85, 1.0, 1.12, 1.25]
const NAMES: PackedStringArray = ["رخيص", "السوق", "أعلى", "غالي"]
const MARKET := 1
## What everybody puts up with, and what more they do for the most beautiful and most famous café.
const BEARABLE := 1.02
const FOR_BEAUTY := 0.16
const MOST_STAGES := 6.0
const FOR_FAME := 0.1
const MUCH_FAME := 2500.0
## What each part above that does to a night.
const FEWER_GUESTS := 2.4
const SMALLER_TIPS := 1.6
const LESS_PATIENT := 0.5
const WORST := {"tips": 0.4, "patience": 0.8}
## Cheap drinks bring a few more guests.
const MORE_GUESTS := 0.35
const MOST_GUESTS := 0.92

## A kind of drink to its place in [constant LEVELS].
var levels: Dictionary[String, int] = {}


## The kind of a drink shows in the cup it comes in. [param kinds] is what the packs say about them.
static func kind_of(drink: Dictionary, kinds: Dictionary) -> String:
	for id: String in kinds:
		if drink.get("cup", "") in kinds[id].cups:
			return id
	return ""


func level_of(kind: String) -> int:
	return levels.get(kind, MARKET)


func times(kind: String) -> float:
	return LEVELS[level_of(kind)]


func price_of(drink: Dictionary, kinds: Dictionary) -> int:
	return maxi(1, roundi(float(drink.price) * times(kind_of(drink, kinds))))


## What this menu costs here, compared with the market: 1.1 is a tenth more.
func average(menu: Array, drinks: Dictionary, kinds: Dictionary) -> float:
	var here := 0.0
	var market := 0.0
	for id: String in menu:
		if drinks.has(id):
			here += price_of(drinks[id], kinds)
			market += float(drinks[id].price)
	return here / market if market else 1.0


## How much dearer than the market nobody minds.
static func bearable(stage: int, fame: int) -> float:
	return BEARABLE + FOR_BEAUTY * minf(1.0, stage / MOST_STAGES) + FOR_FAME * minf(1.0, fame / MUCH_FAME)


## What these prices do to a night, as one effect of [ShiftSetup]. [param over] is how much more is
## asked than the guests put up with: less than nothing is fine.
static func effect(over: float) -> Dictionary:
	if over <= 0.0:
		return {"gap": maxf(MOST_GUESTS, 1.0 + over * MORE_GUESTS)}
	return {"gap": 1.0 + over * FEWER_GUESTS, "tips": maxf(WORST.tips, 1.0 - over * SMALLER_TIPS),
		"patience": maxf(WORST.patience, 1.0 - over * LESS_PATIENT)}


func to_json() -> Dictionary:
	return {"levels": levels}


func read(data: Dictionary) -> void:
	SavedNumbers.take(data.get("levels"), levels, 0, LEVELS.size() - 1)
