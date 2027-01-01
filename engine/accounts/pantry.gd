class_name Pantry
extends RefCounted
## What the drinks of one night are made of. The night works with a copy: whoever leaves in the
## middle has used nothing up.

signal ran_out(good: String)
## There is less of something, or more, or somebody went to get it.
signal changed
signal arrived

## Goods that are brought in the middle of a night cost more, and so do the neighbour's.
const IN_A_HURRY := 1.35
const FROM_NEIGHBOUR := 1.5
## Somebody runs to the merchant and back.
const WAY_TIME := 14.0
## How many drinks can still be made when it is time to send somebody.
const FEW := 4
## And for how many more he brings something.
const ENOUGH := 16

## Goods to what is left of them.
var left: Dictionary[String, int] = {}
## What must be paid when the night is over.
var owed := 0
## How often a guest had to take something else.
var swaps := 0
## Seconds until the boy is back, or less than nothing if nobody is on the way.
var way_left := -1.0

var _goods: Dictionary
var _room := 0
var _brings: Dictionary[String, int] = {}
var _gone: Dictionary[String, bool] = {}


## [param goods] is what the packs say about them, [param room] how much there is space for.
func _init(goods: Dictionary, stock: Dictionary[String, int], room: int) -> void:
	_goods = goods
	left = stock.duplicate()
	_room = room


## What one drink is made of: [param drink] is what the packs say about it.
static func needs_of(drink: Dictionary) -> Dictionary:
	return drink.get("goods", {})


func can_make(drink: Dictionary) -> bool:
	var needs := needs_of(drink)
	return needs.keys().all(func(good: String) -> bool: return left.get(good, 0) >= needs[good])


## Uses up what a drink is made of. What is missing comes from the neighbour.
func take(drink: Dictionary) -> void:
	var needs := needs_of(drink)
	for good: String in needs:
		var missing := maxi(0, int(needs[good]) - left.get(good, 0))
		left[good] = maxi(0, left.get(good, 0) - int(needs[good]))
		owed += ceili(missing * _price(good) * FROM_NEIGHBOUR)
		if left[good] == 0 and not _gone.has(good):
			_gone[good] = true
			ran_out.emit(good)
	changed.emit()


## Goods of which only a few drinks can be made, out of [param drinks].
func nearly_out(drinks: Array) -> PackedStringArray:
	var most := _most_needed(drinks)
	return PackedStringArray(most.keys().filter(func(good: String) -> bool: return left.get(good, 0) < most[good] * FEW))


## What it costs to send somebody now for what is nearly gone.
func price_of_hurry(drinks: Array) -> int:
	var sum := 0.0
	var brings := _shopping_list(drinks)
	for good in brings:
		sum += brings[good] * _price(good) * IN_A_HURRY
	return ceili(sum)


func send(drinks: Array) -> void:
	if way_left >= 0.0:
		return
	_brings = _shopping_list(drinks)
	owed += price_of_hurry(drinks)
	way_left = WAY_TIME
	changed.emit()


func step(delta: float) -> void:
	if way_left < 0.0:
		return
	way_left -= delta
	if way_left >= 0.0:
		return
	for good in _brings:
		left[good] = mini(_room, left.get(good, 0) + _brings[good])
		_gone.erase(good)
	arrived.emit()
	changed.emit()


func _shopping_list(drinks: Array) -> Dictionary[String, int]:
	var most := _most_needed(drinks)
	var brings: Dictionary[String, int] = {}
	for good in nearly_out(drinks):
		brings[good] = clampi(most[good] * ENOUGH, 0, _room - left.get(good, 0))
	return brings


## The most that any of these drinks needs of each good.
func _most_needed(drinks: Array) -> Dictionary[String, int]:
	var most: Dictionary[String, int] = {}
	for drink: Dictionary in drinks:
		var needs := needs_of(drink)
		for good: String in needs:
			most[good] = maxi(most.get(good, 0), int(needs[good]))
	return most


func _price(good: String) -> float:
	return _goods.get(good, {}).get("price", 0.0)
