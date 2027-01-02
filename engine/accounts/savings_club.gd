class_name SavingsClub
extends RefCounted
## El-gameya: every week everybody puts the same sum into the pot, and one of them takes all of it.
## What goes in is what comes out, but the player gets much money at once.

## The week in which the player takes the pot. Nobody gets it early before they were reliable once.
enum Turn { EARLY, MIDDLE, LAST }

const SIZE := 6
## The player among the members.
const ME := "me"
## The three sums to choose from, as parts of the smallest.
const PARTS: Array[float] = [1.0, 2.5, 5.0]
## How many get the pot before the player, for each [enum Turn].
const WEEKS: Array[int] = [1, 3, 5]
const FAME_FOR_MISSING := -6
const FAME_FOR_GOOD_END := 10
const ROUND := 10.0

## What everybody pays a week. Nothing is going on while this is 0.
var part := 0
## Who takes the pot, week after week.
var members: PackedStringArray = []
## How many weeks are over.
var week := 0
## Weeks the player did not pay for yet.
var debt := 0
var has_missed := false
## How many clubs the player went through without missing a week.
var finished := 0


## How a week ended.
class News:
	## Who took the pot, or nobody if everybody had it already.
	var who := ""
	## What the player gets.
	var money := 0
	var fame := 0
	var is_over := false


func is_running() -> bool:
	return part > 0


static func sums(smallest: int) -> Array[int]:
	var found: Array[int] = []
	for times in PARTS:
		found.append(roundi(smallest * times / ROUND) * int(ROUND))
	return found


func can_begin(turn: Turn) -> bool:
	return turn != Turn.EARLY or finished > 0


## [param others] are people who could join, more than are needed.
func begin(sum: int, turn: Turn, others: Array, luck: RandomNumberGenerator) -> void:
	var joining := others.duplicate()
	Luck.shuffle(joining, luck)
	members = PackedStringArray(joining.slice(0, SIZE - 1))
	members.insert(mini(WEEKS[turn], members.size()), ME)
	part = sum
	week = 0
	debt = 0
	has_missed = false


func pot() -> int:
	return part * members.size()


## What the player has to pay on the next payday.
func due() -> int:
	return debt + (part if week < members.size() else 0)


## Weeks until the player takes the pot: 0 is the next payday, and less than that is over.
func weeks_to_pot() -> int:
	return members.find(ME) - week


func close_week(is_paid: bool) -> News:
	var news := News.new()
	debt = 0 if is_paid else due()
	if not is_paid:
		has_missed = true
		news.fame = FAME_FOR_MISSING
	if week < members.size():
		news.who = members[week]
		if news.who == ME:
			# Whoever owes something gets that much less.
			news.money = pot() - debt
			debt = 0
	week += 1
	if week >= members.size() and debt == 0:
		news.is_over = true
		if not has_missed:
			news.fame += FAME_FOR_GOOD_END
			finished += 1
		part = 0
	return news


func to_json() -> Dictionary:
	return {"part": part, "members": members, "week": week, "debt": debt, "has_missed": has_missed, "finished": finished}


func read(data: Dictionary) -> void:
	finished = SavedNumbers.one(data, "finished")
	var names: Variant = data.get("members")
	if names is not Array or names.size() < 2 or names.size() > SIZE or ME not in names:
		return
	part = SavedNumbers.one(data, "part")
	members = PackedStringArray(names.map(func(name: Variant) -> String: return str(name)))
	week = SavedNumbers.one(data, "week", 0, 0, members.size())
	debt = SavedNumbers.one(data, "debt")
	has_missed = data.get("has_missed") is bool and data.has_missed
