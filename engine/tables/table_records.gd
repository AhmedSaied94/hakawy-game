class_name TableRecords
extends RefCounted
## What came of the games in the café: who won how often, the matches that wait for the player, and the
## cups on the shelf.
##
## Playing costs nothing. The first win after an evening of work brings some money. Whoever beats all
## three gets the cup of a place, one place after the other.

const DOMINO := "domino"
const TAWLA := "tawla"
const CARDS := "cards"
## Every game, and how many nights must be won before somebody asks the player to play it.
const OPENS_AFTER: Dictionary[String, int] = {DOMINO: 3, TAWLA: 8, CARDS: 14}
const FIRST_WIN := 100
const MONEY_OF_CUP := 500
const FAME_OF_CUP := 10
## The others play as well as they can once this many nights were won.
const MASTERS_AFTER := 60.0
## No number in a saved game is larger than this.
const LARGEST := 1 << 20


## What a match that was won brought.
class Prize:
	var money := 0
	var fame := 0
	## The game got its stamp for the next cup.
	var is_stamped := false
	## The place whose cup this was, or nothing.
	var cup := ""


## Game to how many matches the player won, and how many they lost.
var won: Dictionary[String, int] = {}
var lost: Dictionary[String, int] = {}
## Games that were won since the last cup, each with a 1.
var stamps: Dictionary[String, int] = {}
## Places whose cup stands on the shelf, each with a 1.
var cups: Dictionary[String, int] = {}
## Games the player was told about, each with a 1.
var seen: Dictionary[String, int] = {}
## The evening after which a win was paid for last.
var paid := -1
## Matches that are not over yet: {"kind", "seats", "mine", "theirs", "starter", "carried"}. Every kind
## of a game has its own, see [method _key].
var waiting: Dictionary[String, Dictionary] = {}


static func is_open(game: String, nights_won: int) -> bool:
	return nights_won >= OPENS_AFTER[game]


static func open_games(nights_won: int) -> Array:
	return OPENS_AFTER.keys().filter(func(game: String) -> bool: return is_open(game, nights_won))


## How well the others play, from 0 to 1.
static func skill(nights_won: int) -> float:
	return clampf(nights_won / MASTERS_AFTER, 0.0, 1.0)


## Open games that the player was not told about.
func news(nights_won: int) -> Array:
	return open_games(nights_won).filter(func(game: String) -> bool: return not seen.has(game))


func see_all(nights_won: int) -> void:
	for game: String in open_games(nights_won):
		seen[game] = 1


## The place whose cup can be won now: the first of [param places] without one, or nothing.
func next_cup(places: Array) -> String:
	for place: String in places:
		if not cups.has(place):
			return place
	return ""


## Writes down a match. [param places] are those the player has reached, in order.
func finish(game: String, is_won: bool, evenings: int, places: Array) -> Prize:
	var prize := Prize.new()
	if not is_won:
		lost[game] = lost.get(game, 0) + 1
		return prize
	won[game] = won.get(game, 0) + 1
	if paid < evenings:
		paid = evenings
		prize.money = FIRST_WIN
	var place := next_cup(places)
	if place and not stamps.has(game):
		stamps[game] = 1
		prize.is_stamped = true
		if stamps.size() == OPENS_AFTER.size():
			stamps.clear()
			cups[place] = 1
			prize.cup = place
			prize.money += MONEY_OF_CUP
			prize.fame = FAME_OF_CUP
	return prize


## Writes down a game that is only played for fun.
func finish_for_fun(game: String, is_won: bool) -> void:
	var list := won if is_won else lost
	list[game] = list.get(game, 0) + 1


## Keeps the score, so that the match can go on another time.
func keep(game: String, state: Dictionary) -> void:
	waiting[_key(game, state.kind, state.seats)] = state


## Nobody goes on with this match anymore.
func let_go(game: String, kind: int, seats: int) -> void:
	waiting.erase(_key(game, kind, seats))


## The match of this kind that waits for the player, or an empty dictionary.
func match_of(game: String, kind: int, seats: int) -> Dictionary:
	return waiting.get(_key(game, kind, seats), {})


func to_json() -> Dictionary:
	return {"won": won, "lost": lost, "stamps": stamps, "cups": cups, "seen": seen, "paid": paid, "waiting": waiting}


static func from_json(data: Variant) -> TableRecords:
	var records := TableRecords.new()
	if data is not Dictionary:
		return records
	for list: String in ["won", "lost", "stamps", "cups", "seen"]:
		var numbers: Variant = data.get(list)
		if numbers is Dictionary:
			for key: String in numbers:
				if list == "cups" or OPENS_AFTER.has(key):
					records.get(list)[key] = _number(numbers[key])
	records.paid = _number(data.get("paid"), -1)
	var kept: Variant = data.get("waiting")
	if kept is Dictionary:
		for key: String in kept:
			var game := key.get_slice("/", 0)
			if OPENS_AFTER.has(game) and kept[key] is Dictionary:
				records.keep(game, _match(kept[key]))
	return records


static func _key(game: String, kind: int, seats: int) -> String:
	return "%s/%d/%d" % [game, kind, seats]


static func _match(data: Dictionary) -> Dictionary:
	var state := {}
	for key: String in ["kind", "seats", "mine", "theirs", "starter", "carried"]:
		# Nobody starts after a round that nobody won.
		state[key] = _number(data.get(key), -1 if key == "starter" else 0)
	return state


static func _number(value: Variant, lowest := 0) -> int:
	return int(clampf(value, lowest, LARGEST)) if value is float or value is int else lowest
