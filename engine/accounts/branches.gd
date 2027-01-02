class_name Branches
extends RefCounted
## Cafés of the player in places they have been to. Each costs a lot, and brings something every evening.

const ROUND := 50.0

## Ids of the places, each with a 1.
var open: Dictionary[String, int] = {}


## Where a branch can be opened: places whose last night was won, in order.
static func possible(content: PackContent, stars: Dictionary) -> PackedStringArray:
	return PackedStringArray(Array(content.places_in_order()).filter(func(place: String) -> bool:
		var nights := content.nights_of(place)
		return not nights.is_empty() and stars.has(nights[-1])))


static func price(place: String, content: PackContent) -> int:
	return _sum(content.accounts.branches.price, place, content)


## What it brings on an evening.
static func income(place: String, content: PackContent) -> int:
	return roundi(price(place, content) / float(content.accounts.branches.nights))


func total(content: PackContent) -> int:
	var here := open.keys().filter(func(place: String) -> bool: return content.places.has(place))
	return here.reduce(func(sum: int, place: String) -> int: return sum + income(place, content), 0)


func to_json() -> Dictionary:
	return {"open": open}


func read(data: Dictionary) -> void:
	SavedNumbers.take(data.get("open"), open, 1, 1)


## A branch further down the way costs more: [the first, each one after it].
static func _sum(from: Array, place: String, content: PackContent) -> int:
	return roundi((float(from[0]) + float(from[1]) * (int(content.places[place].order) - 1)) / ROUND) * int(ROUND)
