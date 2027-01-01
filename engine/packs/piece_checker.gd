class_name PieceChecker
extends RefCounted
## What every checker of a pack needs: numbers, texts, names, lines that are spoken, and things
## made of simple pieces. See [PackChecker], [PartyChecker] and [LandChecker].

const THING_KEYS: PackedStringArray = ["at", "turn", "by_counter", "parts", "moving"]
const MOVING_KEYS: PackedStringArray = ["motion", "size", "seconds", "at", "parts"]
## About how many triangles one piece of decoration may have, with everything that moves on it.
const MOST_IN_THING := 16000
const MOST_MOVING := 8
## How far from the middle of the room it can stand.
const ROOM_SIZE := 12.0
const BOX_TRIANGLES := 12
const SIDES := 18
const PIPE_SIDES := 6
const MOST_IN_RING := 24
## How far from its middle a piece may be, and how long it may be, in metres.
const FARTHEST := 5.0
## The sizes a shape must have: how many numbers, or how many in each point of a line.
const SHAPE_NUMBERS := {"box": {"size": 3}, "cylinder": {"radius": 2}, "ball": {}, "lathe": {}, "pipe": {}, "picture": {"size": 2}}
const PIECE_KEYS: PackedStringArray = ["shape", "paint", "size", "at", "turn", "radius", "height", "sides", "stretch", "line",
	"parts", "count", "from", "picture"]
const LINE_NUMBERS := {"lathe": 2, "pipe": 3}
const LINE_POINTS := [2, 24]

var problems: PackedStringArray = []
## The lowest engine level that knows everything the pack uses.
var level := 1
## Pictures that are part of the decoration.
var hung: Dictionary[String, bool] = {}

## Names the pack may use: its own and those of the packs before it.
var _people: Dictionary = {}
var _knows_names := false


## Checks what a pack brings. [param before] holds what the packs before it bring, or null.
func read(_own: PackContent, _before: PackContent) -> void:
	pass


func _check_talk(talk: Variant, where: String) -> void:
	if talk is not Array or talk.is_empty():
		_problem(where, "talk is empty")
		return
	for line: Variant in talk:
		_check_line(line, where)


## One spoken line: [who, words].
func _check_line(line: Variant, where: String) -> void:
	if line is not Array or line.size() != 2 or line[0] is not String or line[1] is not String or line[1].is_empty():
		_problem(where, "a line must be [who, words]")
		return
	_known(line[0], _people, where)


## Money that grows with the nights.
func _check_price(data: Dictionary, where: String) -> void:
	_number(data, "price", where, 1, 10000)
	_number(data, "each_night", where, 0, 100)


## Something to decorate the café with. See [CafeThing].
func _check_thing(thing: Dictionary, where: String) -> void:
	_known_keys(thing, THING_KEYS, "thing", where)
	_list_of_numbers(thing.get("at"), 3, "at", where, ROOM_SIZE)
	if thing.has("turn"):
		_list_of_numbers(thing.turn, 3, "turn", where)
	if thing.has("by_counter") and thing.by_counter is not bool:
		_problem(where, "by_counter must be true or false")
	var count := _check_pieces(thing.get("parts"), where)
	var moving: Variant = thing.get("moving", [])
	if moving is not Array or moving.size() > MOST_MOVING:
		_problem(where, "moving must be a list of at most %d" % MOST_MOVING)
		return
	for part: Variant in moving:
		if part is not Dictionary:
			_problem(where, "what moves must be a group of fields")
			continue
		_known_keys(part, MOVING_KEYS, "moving", where)
		_uses("motion." + str(part.get("motion")), where)
		_number(part, "size", where, 0, FARTHEST)
		_number(part, "seconds", where, 0.5, 600)
		_list_of_numbers(part.get("at"), 3, "at", where)
		count += _check_pieces(part.get("parts"), where)
	if count > MOST_IN_THING:
		_problem(where, "too much for a phone: more than %d triangles" % MOST_IN_THING)


## Returns about how many triangles there are in the end.
func _check_pieces(parts: Variant, where: String, is_inside := false) -> int:
	if parts is not Array or parts.is_empty():
		_problem(where, "it has no pieces")
		return 0
	var count := 0
	for part: Variant in parts:
		if part is not Dictionary:
			_problem(where, "a piece must be a group of fields")
			continue
		_known_keys(part, PIECE_KEYS, "piece", where)
		_uses("shape." + str(part.get("shape")), where)
		if part.get("shape") in ["both", "ring"]:
			if is_inside:
				_problem(where, "only simple pieces fit into another piece")
				continue
			var times := 2.0
			if part.shape == "ring":
				_number(part, "count", where, 1, MOST_IN_RING)
				if part.has("from"):
					_number(part, "from", where, -TAU, TAU)
				times = part.count if part.get("count") is float else 1.0
			count += int(times) * _check_pieces(part.get("parts"), where, true)
		else:
			var others := problems.size()
			_check_piece(part, where)
			count += _triangles(part) if problems.size() == others else 0
	return count


## Only for a piece without a mistake.
func _triangles(part: Dictionary) -> int:
	var sides := int(part.get("sides", SIDES))
	match part.shape:
		"box", "picture":
			return BOX_TRIANGLES
		"cylinder":
			return sides * 4
		"ball":
			var around := Shapes.sides_of_ball(part.radius)
			return around * (around + 2)
		"lathe":
			return Shapes.turned_line(PackedVector2Array(part.line.map(_point))).size() * sides * 2
		"pipe":
			return Shapes.bent_line(PackedVector3Array(part.line.map(_point))).size() * PIPE_SIDES * 2
	return 0


func _point(numbers: Array) -> Variant:
	return Vector2(numbers[0], numbers[1]) if numbers.size() == 2 else Vector3(numbers[0], numbers[1], numbers[2])


func _check_piece(part: Dictionary, where: String) -> void:
	var shape := str(part.get("shape"))
	if shape == "picture":
		_text(part, "picture", where)
		hung[str(part.get("picture"))] = true
	else:
		_uses("paint." + str(part.get("paint")), where)
	var wanted: Dictionary = SHAPE_NUMBERS.get(shape, {}).duplicate()
	for key in ["at", "turn", "stretch"]:
		if part.has(key):
			wanted[key] = 3
	for key: String in wanted:
		_list_of_numbers(part.get(key), wanted[key], key, where)
	if shape in ["ball", "pipe"]:
		_number(part, "radius", where, 0.001, FARTHEST)
	if shape == "cylinder":
		_number(part, "height", where, 0.001, FARTHEST)
	if part.has("sides"):
		_number(part, "sides", where, 3, 48)
	if not LINE_NUMBERS.has(shape):
		return
	var line: Variant = part.get("line")
	if line is not Array or line.size() < LINE_POINTS[0] or line.size() > LINE_POINTS[1]:
		_problem(where, "a line has %d to %d points" % LINE_POINTS)
		return
	for point: Variant in line:
		_list_of_numbers(point, LINE_NUMBERS[shape], "line", where)


func _list_of_numbers(list: Variant, count: int, what: String, where: String, most := FARTHEST) -> void:
	var is_right: bool = list is Array and list.size() == count
	if not is_right or not list.all(func(number: Variant) -> bool: return number is float and absf(number) <= most):
		_problem(where, "%s must be %d numbers up to %s" % [what, count, most])


## Remembers the engine level of a feature. A feature no engine knows is a mistake in the pack.
func _uses(feature: String, where: String) -> void:
	var needed := EngineInfo.level_of(feature)
	if needed == 0:
		_problem(where, "the engine does not know " + feature)
	level = maxi(level, needed)


## A field that is not in [param keys] came with a later engine, or is a typing mistake.
func _known_keys(data: Dictionary, keys: PackedStringArray, part: String, where: String) -> void:
	for key: Variant in data:
		if key not in keys:
			_uses("%s.%s" % [part, key], where)


func _numbers(data: Dictionary, ranges: Dictionary, where: String) -> void:
	for key: String in ranges:
		_number(data, key, where, ranges[key][0], ranges[key][1])


func _number(data: Variant, key: String, where: String, low: float, high: float) -> void:
	var value: Variant = data.get(key) if data is Dictionary else null
	if (value is not float and value is not int) or value < low or value > high:
		_problem(where, "%s must be a number from %s to %s" % [key, low, high])


func _text(data: Variant, key: String, where: String) -> void:
	var value: Variant = data.get(key) if data is Dictionary else null
	if value is not String or value.is_empty():
		_problem(where, key + " is missing")


func _names(list: Variant, pool: Dictionary, where: String) -> void:
	if list is not Array or list.is_empty():
		_problem(where, "a list of names is empty")
		return
	for name: Variant in list:
		_known(name, pool, where)


func _known(name: Variant, pool: Dictionary, where: String) -> void:
	if name is not String:
		_problem(where, "a name must be text")
	elif _knows_names and not pool.has(name):
		_problem(where, "nobody and nothing is called " + name)


func _problem(where: String, what: String) -> void:
	problems.append("%s: %s" % [where, what])
