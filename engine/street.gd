class_name Street
extends RefCounted
## The fight with the café across the street for its guests, and the answers of the player whose
## result only shows some evenings later.
##
## Who the rival is and what he does comes from the packs: "street" and "moves" in [PackContent].
## Whether a night is won never depends on him. He only takes a part of its money, or leaves some.

## What part of the guests he has when he comes, in percent.
const START := 45
## And when he comes back after he gave up.
const COMEBACK := 40
## Where his part is drawn to by an evening with no, one, two or three stars.
const DRAWN_TO: Array[int] = [75, 60, 43, 26]
## How much of the way it goes in one evening.
const PULL := 0.12
## With this part neither takes anything from the other. From here, 4 more are 1% of the money.
const FAIR := 32
const POINTS_FOR_PERCENT := 4.0
const MOST_LOST := -15
## He waits this many evenings between two moves.
const REST := 3
const BEATEN := "beaten"
const NIGHT := "night"
const MOVE := "move"
## Ids can be file names, so there is none of these in them.
const BETWEEN := "/"
const PRICE_STEP := 5.0

## What part of the guests the rival has, from 0 to 100.
var share := START
## Evenings that were played, won or not.
var evenings := 0
## The evening of the last card, of his last move, and of the last thing the player did to him.
var last_card := -1
var last_move := -REST
var last_trick := -1
## His moves that are over, each with the number of the answer, counted from 1.
var answers: Dictionary[String, int] = {}
## What is still to come, like "night/cairo-01/0" for the first answer of that night, and the
## evening on which it comes.
var due: Dictionary[String, int] = {}


## Is he here yet?
func is_open(content: PackContent, nights_won: int) -> bool:
	return not content.street.is_empty() and nights_won >= int(content.street.after)


## What he changes about the money of an evening: -15 is 15% less.
func percent() -> int:
	return maxi(MOST_LOST, roundi((FAIR - share) / POINTS_FOR_PERCENT))


## An evening is over. [param is_here] tells whether the rival had his café open.
func end_evening(stars: int, is_here: bool) -> void:
	evenings += 1
	if is_here and share > 0:
		var way := (DRAWN_TO[clampi(stars, 0, 3)] - share) * PULL
		_change(roundi(way))


## Keeps an answer in mind until its result comes. [param choice] is what the packs say about it.
func remember(kind: String, id: String, number: int, choice: Dictionary) -> void:
	if choice.has("later"):
		due[BETWEEN.join([kind, id, str(number)])] = evenings + int(choice.later.nights)


## What the player should hear about now, or null. One card an evening is enough, but a victory
## does not wait.
func next_card(content: PackContent, nights_won: int) -> EveningCard:
	if share == 0 and is_open(content, nights_won):
		return _beaten_card(content.street, nights_won)
	if last_card >= evenings:
		return null
	for key: String in _due_now():
		var card := _later_card(key, content)
		if card:
			return card
		# The pack that asked is gone, or asks something else now.
		due.erase(key)
	return _move_card(content, nights_won)


## The player has read a card, and gave answer number [param choice] to a move. Returns what it
## brings at once: money and fame. Nothing, if it was closed before. Before the rival is here
## nobody fights for guests.
func close_card(card: EveningCard, choice := 0, is_here := true) -> Dictionary:
	var gain := card.gain
	var id := card.key.get_slice(BETWEEN, 1)
	var is_waiting := share == 0 if card.key == BEATEN else due.has(card.key)
	if answers.has(id) if card.is_move() else not is_waiting:
		return {}
	last_card = evenings
	due.erase(card.key)
	if card.is_move():
		gain = card.choices[choice]
		answers[id] = choice + 1
		last_move = evenings
		remember(MOVE, id, choice, gain)
	if card.key == BEATEN:
		share = COMEBACK
	if is_here:
		_change(int(gain.get("street", 0)))
	return gain


## Something the player can pay for to win guests back, once an evening.
func can_play_trick() -> bool:
	return last_trick < evenings and share > 0


func play_trick(trick: Dictionary) -> void:
	last_trick = evenings
	_change(-int(trick.pull))


## Everything gets dearer with the years.
static func price_of(trick: Dictionary, nights_won: int) -> int:
	return int(maxf(PRICE_STEP, snappedf(trick.price + trick.each_night * nights_won, PRICE_STEP)))


func to_json() -> Dictionary:
	return {"share": share, "evenings": evenings, "last_card": last_card, "last_move": last_move, "last_trick": last_trick,
		"answers": answers, "due": due}


## Takes what was saved, and the beginning for everything that is missing or makes no sense.
static func from_json(data: Variant) -> Street:
	var street := Street.new()
	if data is not Dictionary:
		return street
	for key in ["share", "evenings", "last_card", "last_move", "last_trick"]:
		if data.get(key) is float or data.get(key) is int:
			street.set(key, int(data[key]))
	street.share = clampi(street.share, 0, 100)
	street.evenings = maxi(0, street.evenings)
	for key: String in ["last_card", "last_move", "last_trick"]:
		street.set(key, mini(street.get(key), street.evenings))
	for key: String in ["answers", "due"]:
		var numbers: Variant = data.get(key)
		for id: String in (numbers if numbers is Dictionary else {}):
			if numbers[id] is float or numbers[id] is int:
				street.get(key)[id] = maxi(0, int(numbers[id]))
	return street


func _change(by: int) -> void:
	share = clampi(share + by, 0, 100)


func _due_now() -> Array:
	var keys := due.keys().filter(func(key: String) -> bool: return due[key] <= evenings)
	keys.sort_custom(func(a: String, b: String) -> bool: return due[a] < due[b])
	return keys


func _later_card(key: String, content: PackContent) -> EveningCard:
	var parts := key.split(BETWEEN)
	if parts.size() != 3:
		return null
	var asked: Dictionary = (content.nights if parts[0] == NIGHT else content.moves).get(parts[1], {})
	var choices: Array = asked.get("choices", [])
	var number := int(parts[2])
	if number < 0 or number >= choices.size() or not choices[number].has("later"):
		return null
	var later: Dictionary = choices[number].later
	var card := EveningCard.new()
	card.key = key
	card.title = "بعد %s" % ArabicCount.of(int(later.nights), "ليلة", "ليلتين", "ليالي")
	card.talk = later.talk
	card.about = choices[number].text
	card.gain = later
	return card


func _move_card(content: PackContent, nights_won: int) -> EveningCard:
	if not is_open(content, nights_won) or evenings - last_move < REST:
		return null
	var next := ""
	for id in content.moves:
		var after := int(content.moves[id].after)
		if after <= nights_won and not answers.has(id) and (next.is_empty() or after < int(content.moves[next].after)):
			next = id
	if next.is_empty():
		return null
	var move := content.moves[next]
	var card := EveningCard.new()
	card.key = BETWEEN.join([MOVE, next])
	card.title = move.title
	card.talk = move.talk
	card.question = move.question
	card.choices = move.choices
	return card


func _beaten_card(street: Dictionary, nights_won: int) -> EveningCard:
	var card := EveningCard.new()
	card.key = BEATEN
	card.title = street.beaten.title
	card.talk = street.beaten.talk
	card.gain = {"money": price_of(street.beaten, nights_won), "fame": street.beaten.fame}
	return card
