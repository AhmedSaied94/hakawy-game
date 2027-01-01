class_name Bookings
extends RefCounted
## People who want the whole café for themselves one evening: who comes to ask, what they pay,
## and what was agreed on.

## The player's answers, in the order they are offered.
enum Answer { YES, MORE, NO }

## Evenings between two parties. Otherwise it would be nothing special.
const REST := 4
const PARTY := "party"
## How much more the player asks for when they try, and how likely it works: the better known
## the café is, the more people will pay for it.
const HAGGLED := 1.3
const CHANCE := 40.0
const CHANCE_FOR_FAME := 0.25
const BEST_CHANCE := 90.0
## Fame that a party brings, for none to three stars.
const FAME: Array[int] = [-3, 4, 7, 12]

## Party id to how often it was held.
var held: Dictionary[String, int] = {}
## The evening on which somebody asked for the last time.
var last := -REST
## What was agreed on, or null.
var plan: PartyPlan


## Somebody who wants to book, or null.
func next_card(content: PackContent, nights_won: int, evenings: int, fame: int) -> EveningCard:
	last = mini(last, evenings)
	if plan or evenings - last < REST:
		return null
	var id := _next(content, nights_won)
	if id.is_empty():
		return null
	var party := content.parties[id]
	var offer := PartyPlan.new()
	offer.price = Street.price_of(party, nights_won)
	var higher := PartyPlan.rounded(offer.price * HAGGLED)
	var chance := roundi(minf(BEST_CHANCE, CHANCE + fame * CHANCE_FOR_FAME))
	var is_lucky := _dice(id, evenings) < chance
	var card := EveningCard.new()
	card.key = Street.BETWEEN.join([PARTY, id])
	card.title = party.title
	card.talk = party.talk
	card.question = party.question
	card.choices = [
		{"text": "اتفقنا على %d ج" % offer.price, "note": "العربون %d ج دلوقتي" % offer.deposit(), "reply": party.yes, "price": offer.price},
		{"text": "نطلب %d ج" % higher, "note": "ممكن يوافقوا: %d%%" % chance, "reply": party.more if is_lucky else party.less,
			"price": higher if is_lucky else 0},
		{"text": "مش هينفع الليلة", "note": "من غير زعل", "reply": party.no, "price": 0},
	]
	return card


## The player answered. From now on [member plan] is what was agreed on, if anything was.
func close_card(card: EveningCard, choice: int, evenings: int) -> void:
	last = evenings
	var price: int = card.choices[choice].price
	if price == 0:
		return
	plan = PartyPlan.new()
	plan.id = card.key.get_slice(Street.BETWEEN, 1)
	plan.price = price


## A newer pack may have other acts, or ask more for them. A party whose pack is gone cannot be
## held.
func check(content: PackContent) -> void:
	if plan == null:
		return
	if not content.parties.has(plan.id):
		plan = null
		return
	var offered: Array = content.parties[plan.id].picks
	plan.picks.assign(plan.picks.filter(func(pick: String) -> bool: return offered.has(pick) and content.acts.has(pick)))
	# What was paid for already stays.
	while not plan.is_ready and plan.left(content.acts) < 0:
		plan.picks.pop_back()


## The party is over. Returns what the host pays, as [what, how much].
func finish(stars: int, evenings: int) -> Array:
	var rest := plan.rest(stars)
	if stars > 0:
		held[plan.id] = held.get(plan.id, 0) + 1
	last = evenings
	plan = null
	return ["باقي حساب الليلة" if rest > 0 else "رجّعنا من العربون", rest]


func to_json() -> Dictionary:
	return {"held": held, "last": last, "plan": plan.to_json() if plan else null}


static func from_json(data: Variant) -> Bookings:
	var bookings := Bookings.new()
	if data is not Dictionary:
		return bookings
	if data.get("last") is float:
		bookings.last = int(data.last)
	var counts: Variant = data.get("held")
	for id: String in (counts if counts is Dictionary else {}):
		if counts[id] is float:
			bookings.held[id] = maxi(0, int(counts[id]))
	bookings.plan = PartyPlan.from_json(data.get("plan"))
	return bookings


## The party that was held the fewest times, and of those the one that comes first.
func _next(content: PackContent, nights_won: int) -> String:
	var ids := content.parties.keys().filter(func(id: String) -> bool: return int(content.parties[id].after) <= nights_won)
	if ids.is_empty():
		return ""
	return ids.reduce(func(best: String, id: String) -> String: return id if _rank(id, content) < _rank(best, content) else best)


func _rank(id: String, content: PackContent) -> int:
	return held.get(id, 0) * 10000 + int(content.parties[id].after)


## The same number however often the game is started again. Otherwise everybody would try until
## it works.
func _dice(id: String, evenings: int) -> int:
	var random := RandomNumberGenerator.new()
	random.seed = hash("%s %d" % [id, evenings])
	return random.randi_range(0, 99)
