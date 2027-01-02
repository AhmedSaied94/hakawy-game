class_name ChainLayout
extends RefCounted
## Where the tiles of a domino game lie. The chain runs straight and turns before it leaves the table,
## and keeps away from itself. A tile that lies stays where it is. One is the width of a tile.

const End := Domino.End
## The part of the table that is free, from the middle of the first tile.
const FREE := Rect2(-7.7, -4.6, 15.4, 9.3)
## This many tiles must still fit behind a new one: here, and if the chain may go farther out. It
## must never be caught between its own tiles.
const AHEAD := 2
const FAR_AHEAD := 8
## Two ends closer than this may get into each other's way.
const NEAR := 7.0
const ANYWHERE := Rect2(-40, -40, 80, 80)
## When nothing fits, the chain may go this much farther out.
const MORE := 1.3
const TRIES := 6
## Turning is worse than going straight, and another tile close by is worse still.
const TURN := 1.0
const WRONG_TURN := 0.4
const CROWD := 2.5
const CLOSE := 0.8
const TOUCH := 0.05
## Where each arm would rather turn to.
const TURNS: Dictionary[End, Vector2] = {End.RIGHT: Vector2.UP, End.LEFT: Vector2.DOWN, End.UP: Vector2.LEFT, End.DOWN: Vector2.RIGHT}


## A place for one tile.
class Spot:
	var at := Vector2.ZERO
	## From the half that touches the chain to the other one.
	var way := Vector2.RIGHT
	var is_double := false
	## Where the chain goes on from here, and in which direction.
	var tip := Vector2.ZERO
	var heading := Vector2.RIGHT

	func rect() -> Rect2:
		var half := Vector2(0.5, 1.0) if way.x == 0.0 else Vector2(1.0, 0.5)
		return Rect2(at - half, half * 2.0)


var spots: Array[Spot] = []

## End to the last spot there.
var _tips: Dictionary[End, Spot] = {}


## Puts down the next tile. [param spot] comes from [method find].
func add(spot: Spot, end: End) -> void:
	spots.append(spot)
	if end == End.FIRST:
		_tips[End.RIGHT] = _tip(spot, Vector2.RIGHT)
		_tips[End.LEFT] = _tip(spot, Vector2.LEFT)
	else:
		_tips[end] = spot


## The double in the middle of an American game can be built on above and below too.
func open_sides(spinner: Spot) -> void:
	var along := Vector2.DOWN if spinner.way.x == 0.0 else Vector2.RIGHT
	_tips[End.DOWN] = _tip(spinner, along)
	_tips[End.UP] = _tip(spinner, -along)


## Where the next tile at this end goes. Nothing changes.
func find(is_double: bool, end: End) -> Spot:
	if end == End.FIRST:
		var spot := Spot.new()
		spot.way = Vector2.DOWN if is_double else Vector2.RIGHT
		spot.is_double = is_double
		return spot
	var taken: Array[Rect2] = []
	for spot in spots:
		taken.append(spot.rect())
	for far_ahead: int in [FAR_AHEAD, 1]:
		var free := FREE
		for attempt in TRIES:
			var spot := _best(_tips[end], is_double, end, taken, free, far_ahead)
			if spot:
				return spot
			free = Rect2(free.position * MORE, free.size * MORE)
	# The chain is caught. It may end here, and a double lies like any other tile if it must.
	for spot: Spot in _choices(_tips[end], is_double) + _choices(_tips[end], false):
		if _fits(spot, taken, ANYWHERE):
			return spot
	return _straight(_tips[end], is_double)


## Everything that lies there.
func area() -> Rect2:
	var all := Rect2()
	for spot in spots:
		all = all.merge(spot.rect())
	return all


## How much smaller everything must be drawn so that it stays on the table.
func zoom() -> float:
	var all := area()
	var part := 1.0
	for side in 2:
		part = minf(part, FREE.position[side] / minf(all.position[side], -1.0))
		part = minf(part, FREE.end[side] / maxf(all.end[side], 1.0))
	return part


func _best(tip: Spot, is_double: bool, end: End, taken: Array[Rect2], free: Rect2, far_ahead: int) -> Spot:
	var fitting := _choices(tip, is_double).filter(func(spot: Spot) -> bool: return _fits(spot, taken, free))
	fitting.sort_custom(func(a: Spot, b: Spot) -> bool: return _cost(a, tip, end, taken) < _cost(b, tip, end, taken))
	for spot: Spot in fitting:
		if _has_room(spot, taken, free, AHEAD) and _is_open(spot, taken, far_ahead) and _is_safe(spot, end, taken, far_ahead):
			return spot
	return null


static func _cost(spot: Spot, tip: Spot, end: End, taken: Array[Rect2]) -> float:
	var cost := 0.0
	if spot.heading != tip.heading:
		cost += TURN + (0.0 if spot.heading == TURNS[end] else WRONG_TURN)
	var around := spot.rect().grow(CLOSE)
	for other in taken:
		cost += CROWD if around.intersects(other) and not _touches(other, tip) else 0.0
	return cost


## Whatever comes next at any end that is near, all the others can still go on.
func _is_safe(spot: Spot, end: End, taken: Array[Rect2], far_ahead: int) -> bool:
	var tips := _tips.duplicate()
	tips[end] = spot
	for other: End in tips.keys():
		if other != end and tips[other].tip.distance_to(spot.tip) > NEAR:
			tips.erase(other)
	if tips.size() == 1:
		return true
	var now: Array[Rect2] = taken.duplicate()
	now.append(spot.rect())
	for next: End in tips:
		for is_double: bool in [false, true]:
			if not (is_double and tips[next].is_double) and not _can_follow(next, is_double, tips, now, far_ahead):
				return false
	return true


func _can_follow(next: End, is_double: bool, tips: Dictionary[End, Spot], taken: Array[Rect2], far_ahead: int) -> bool:
	for choice in _choices(tips[next], is_double):
		if not _fits(choice, taken, ANYWHERE) or not _is_open(choice, taken, far_ahead):
			continue
		var now: Array[Rect2] = taken.duplicate()
		now.append(choice.rect())
		if tips.keys().all(func(other: End) -> bool: return other == next or _is_open(tips[other], now, far_ahead)):
			return true
	return false


## The chain can go on from here for long, also if a double comes next, which never turns. After a
## double there cannot be another one.
func _is_open(tip: Spot, taken: Array[Rect2], far_ahead: int) -> bool:
	if not _has_room(tip, taken, ANYWHERE, far_ahead):
		return false
	if tip.is_double:
		return true
	var double := _straight(tip, true)
	var now: Array[Rect2] = taken.duplicate()
	now.append(tip.rect())
	return _fits(double, now, ANYWHERE) and _has_room(double, now, ANYWHERE, far_ahead)


## Could this many more tiles follow this one?
func _has_room(tip: Spot, taken: Array[Rect2], free: Rect2, wanted: int) -> bool:
	if wanted == 0:
		return true
	var now: Array[Rect2] = taken.duplicate()
	now.append(tip.rect())
	for spot in _choices(tip, false):
		if _fits(spot, now, free) and _has_room(spot, now, free, wanted - 1):
			return true
	return false


static func _choices(tip: Spot, is_double: bool) -> Array[Spot]:
	var found: Array[Spot] = [_straight(tip, is_double)]
	if not is_double:
		var aside := Vector2(-tip.heading.y, tip.heading.x)
		found.append(_turned(tip, aside))
		found.append(_turned(tip, -aside))
	return found


## Doubles lie across the chain.
static func _straight(tip: Spot, is_double: bool) -> Spot:
	var spot := Spot.new()
	var long := 1.0 if is_double else 2.0
	spot.is_double = is_double
	spot.at = tip.tip + tip.heading * long / 2.0
	spot.way = Vector2(-tip.heading.y, tip.heading.x) if is_double else tip.heading
	spot.tip = tip.tip + tip.heading * long
	spot.heading = tip.heading
	return spot


## Its first half still lies in line with the chain.
static func _turned(tip: Spot, to: Vector2) -> Spot:
	var spot := Spot.new()
	spot.at = tip.tip + (tip.heading + to) / 2.0
	spot.way = to
	spot.tip = tip.tip + tip.heading / 2.0 + to * 1.5
	spot.heading = to
	return spot


## The same tile, left on another side.
static func _tip(spot: Spot, heading: Vector2) -> Spot:
	var tip := Spot.new()
	tip.at = spot.at
	tip.way = spot.way
	tip.is_double = spot.is_double
	tip.heading = heading
	tip.tip = spot.at + heading * (1.0 if spot.way.x * heading.x + spot.way.y * heading.y else 0.5)
	return tip


static func _fits(spot: Spot, taken: Array[Rect2], free: Rect2) -> bool:
	var rect := spot.rect().grow(-TOUCH)
	if not free.encloses(rect):
		return false
	return not taken.any(func(other: Rect2) -> bool: return rect.intersects(other))


static func _touches(rect: Rect2, tip: Spot) -> bool:
	return rect.grow(TOUCH).has_point(tip.tip)
