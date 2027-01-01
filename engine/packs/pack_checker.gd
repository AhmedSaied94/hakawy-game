class_name PackChecker
extends RefCounted
## Reads through a pack before it is used and lists everything that is wrong with it.
##
## It also finds the lowest engine level the pack needs, from what the pack uses. The
## pack builder writes that number down, so nobody has to remember it.

## Lowest and highest allowed value of every number.
const NIGHT_NUMBERS := {"reward": [0, 100000]}
const SHIFT_NUMBERS := {
	"seconds": [20, 600], "tables": [2, 8], "gap": [0.5, 60], "patience": [0.1, 10], "groups": [0, 1],
	"stoves": [1, 8], "perfect": [0, 1], "combo": [1, 99], "happy": [0, 100],
}
const EFFECT_NUMBERS := {
	"patience": [0.1, 10], "gap": [0.1, 10], "tips": [0, 10], "young_tips": [0, 10], "speed": [-0.9, 5],
	"seconds": [-60, 300], "cost": [0, 10000], "bonus": [0, 10000], "fame": [-100, 100], "stoves": [0, 5],
	"tables": [-3, 3], "torch": [0, 1], "goal": [0.1, 5], "tray": [0, 3], "brewing": [0.2, 3], "rounds": [0, 1],
	"helper": [0, 1], "cashier": [0, 1],
}
## What the shop may sell, for each level. Nothing here can hurt, because it cannot be sold back.
## Money, time and goals belong to one night, so they are not for sale.
const UPGRADE_NUMBERS := {
	"patience": [1, 1.5], "gap": [0.8, 1], "tips": [1, 2], "young_tips": [1, 2], "speed": [0, 0.5], "stoves": [0, 3],
	"tables": [0, 3], "torch": [0, 1], "tray": [0, 3], "brewing": [0.7, 1], "rounds": [0, 0.5],
	"helper": [0, 1], "cashier": [0, 1],
}
const UPGRADE_KEYS: PackedStringArray = ["name", "note", "prices", "nights", "effect", "look", "shelf", "adds", "needs", "thing"]
const MOST_LEVELS := 8
## Lowest and highest count that a good player can reach, for each kind of goal.
const GOAL_COUNTS := {
	"serve": [1, 300], "money": [1, 100000], "tips": [1, 50000], "sell": [1, 150], "run": [1, 99], "perfect": [1, 30],
	"drum": [1, 60], "joy": [1, 95], "vip": [6, 300], "lost": [0, 100],
}
const STAGE_KEYS: PackedStringArray = ["id", "name", "note", "floor", "wall", "dado", "backs", "chair", "table", "light", "counter"]
## The things of a stage, and about how many triangles each may have. A phone draws up to 32
## chairs, 8 tables and 8 lights.
const FURNITURE := {"chair": 4500, "table": 9000, "light": 20000, "counter": 9000}
const THING_KEYS: PackedStringArray = ["at", "turn", "by_counter", "parts", "moving"]
const MOVING_KEYS: PackedStringArray = ["motion", "size", "seconds", "at", "parts"]
## The same for one piece of decoration, with everything that moves on it.
const MOST_IN_THING := 16000
const MOST_MOVING := 8
## Every picture on a wall is in memory as long as it hangs there.
const MOST_THINGS := 24
const MOST_HUNG := 12
## How far from the middle of the room it can stand.
const ROOM_SIZE := 12.0
const BOX_TRIANGLES := 12
const BALL_TRIANGLES := 168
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
const STREET_KEYS: PackedStringArray = ["who", "name", "after", "lost", "won", "ours", "his", "guests", "tricks", "beaten"]
## About how many triangles the front of a café may have.
const MOST_IN_FRONT := 20000
## How many people sit at the tables of both cafés.
const STREET_GUESTS := 6
const TRICK_KEYS: PackedStringArray = ["name", "note", "price", "each_night", "pull", "reply"]
const MOST_TRICKS := 3
const BEATEN_KEYS: PackedStringArray = ["title", "talk", "price", "each_night", "fame"]
const MOVE_KEYS: PackedStringArray = ["title", "after", "talk", "question", "choices"]
const ANSWER_KEYS: PackedStringArray = ["text", "note", "reply", "money", "fame", "street", "later"]
const LATER_KEYS: PackedStringArray = ["nights", "talk", "money", "fame", "street"]
## What an answer may bring, at once or later.
const GAIN_NUMBERS := {"money": [-10000, 10000], "fame": [-30, 30], "street": [-40, 40]}
const LATER_NIGHTS := [1, 30]
const MOST_MOVES := 60
const NIGHT_KEYS: PackedStringArray = ["id", "place", "title", "time", "mood", "talk", "question", "choices", "shop",
	"reward", "goal", "shift"]
const SHIFT_KEYS: PackedStringArray = ["seconds", "tables", "gap", "patience", "groups", "rush", "stoves", "perfect",
	"combo", "happy", "menu", "people", "events", "vip"]

## A table has four chairs.
const MOST_FRIENDS := 4
## All icons of drinks are in memory at the same time.
const MOST_DRINKS := 60
const ICON_PIXELS := 512
const PORTRAIT_PIXELS := 1024

var problems: PackedStringArray = []
## The lowest engine level that knows everything the pack uses.
var level := 1

## Names the pack may use: its own and those of the packs before it.
var _drinks: Dictionary = {}
var _people: Dictionary = {}
var _places: Dictionary = {}
var _upgrades: Dictionary = {}
var _things: Dictionary = {}
## How many stages the café has with this pack.
var _stages := 0
var _knows_names := false
## Pictures that are part of the decoration.
var _hung: Dictionary[String, bool] = {}
## Decoration that something in a shop puts up already.
var _sold: Array = []


## Checks a whole pack. [param content] holds what the packs before it bring; leave it out to
## check the pack alone, without looking up names that may live in another pack.
static func check(files: PackFiles, content: PackContent = null) -> PackChecker:
	var checker := PackChecker.new()
	var own := PackContent.new()
	checker.problems.append_array(own.add(files))
	if checker.problems.is_empty():
		checker._read(files, own, content)
	return checker


func _read(files: PackFiles, own: PackContent, before: PackContent) -> void:
	_knows_names = before != null
	if before:
		_drinks = own.drinks.merged(before.drinks)
		_people = own.people.merged(before.people)
		_places = own.places.merged(before.places)
		_upgrades = own.upgrades.merged(before.upgrades)
		_things = own.things.merged(before.things)
		_sold = before.upgrades.values().map(func(upgrade: Dictionary) -> Variant: return upgrade.get("thing"))
	_stages = own.stages.size() + (before.stages.size() if before else 0)
	for part: String in PackContent.PARTS:
		if own.get(part):
			_uses("part." + part, part)
	if own.drinks.size() > MOST_DRINKS:
		_problem("drinks", "at most %d in one pack" % MOST_DRINKS)
	for key in own.drinks:
		_check_drink(own.drinks[key], "drink " + key)
	for key in own.people:
		_check_person(own.people[key], "person " + key)
	for group: Variant in own.groups:
		_names(group, _people, "groups")
		if group is Array and group.size() > MOST_FRIENDS:
			_problem("groups", "at most %d can sit at a table" % MOST_FRIENDS)
	for key in own.places:
		_text(own.places[key], "name", "place " + key)
		_text(own.places[key], "area", "place " + key)
		_number(own.places[key], "order", "place " + key, 1, 1000)
	for key in own.nights:
		_check_night(own.nights[key], key)
	for key in own.upgrades:
		_check_upgrade(own.upgrades[key], "upgrade " + key)
		if _needs_itself(key):
			_problem("upgrade " + key, "it waits for itself")
	for stage: Variant in own.stages:
		_check_stage(stage)
	for key in own.things:
		_check_thing(own.things[key], "thing " + key)
	if own.street:
		_check_street(own.street)
	for key in own.moves:
		_check_move(own.moves[key], key)
	if own.moves.size() > MOST_MOVES:
		_problem("moves", "at most %d in one pack" % MOST_MOVES)
	if own.things.size() > MOST_THINGS or _hung.size() > MOST_HUNG:
		_problem("things", "at most %d, with %d pictures, in one pack" % [MOST_THINGS, MOST_HUNG])
	_check_pictures(files, own)


## Everything new must come with its picture, and people with their body too.
func _check_pictures(files: PackFiles, own: PackContent) -> void:
	var wanted: PackedStringArray = []
	for key in own.drinks:
		if not CafeArt.DRINKS.has(key):
			wanted.append("art/drinks/" + key)
	for key in own.people:
		wanted.append("art/people/" + key)
	for key in own.upgrades:
		# Something to eat or drink has a picture already.
		if not own.upgrades[key].has("adds"):
			wanted.append("art/upgrades/" + key)
	for stage: Variant in own.stages:
		for cover: String in ["floor", "wall"]:
			if stage is Dictionary and stage.get(cover) is Dictionary:
				wanted.append("art/stages/" + str(stage[cover].get("picture")))
	for name in _hung:
		wanted.append("art/things/" + name)
	for key in own.places:
		wanted.append_array(["art/places/%s_day" % key, "art/places/%s_night" % key])
	for key in own.people:
		if not files.has("art/people/%s.person" % key):
			_problem("person " + key, "the body is missing: art/people/%s.person" % key)
	for name in wanted:
		if not files.has_picture(name):
			_problem(name, "the picture is missing")
			continue
		var most := PORTRAIT_PIXELS if name.begins_with("art/people/") else ICON_PIXELS
		if name.begins_with("art/places/"):
			most = PackFiles.MOST_PIXELS
		var pixels := files.picture_size(name)
		if pixels.x < 1 or pixels.y < 1 or maxi(pixels.x, pixels.y) > most:
			_problem(name, "the picture must be a webp or png of at most %d pixels" % most)


func _check_drink(drink: Dictionary, where: String) -> void:
	_text(drink, "name", where)
	_number(drink, "price", where, 1, 10000)
	_number(drink, "time", where, 0.1, 60)
	if drink.has("cup"):
		_uses("cup." + str(drink.cup), where)
	if drink.has("color") and (drink.color is not String or not Color.html_is_valid(drink.color)):
		_problem(where, "color must be written like a8380e")


func _check_person(person: Dictionary, where: String) -> void:
	_text(person, "name", where)
	for key in ["patience", "tips"]:
		if person.has(key):
			_number(person, key, where, 0.1, 10)


func _check_night(night: Dictionary, where: String) -> void:
	_known_keys(night, NIGHT_KEYS, "night", where)
	for key in ["place", "title", "question", "shop"]:
		_text(night, key, where)
	_known(night.get("place"), _places, where)
	_numbers(night, NIGHT_NUMBERS, where)
	if night.get("time") not in ["day", "night"]:
		_problem(where, "time must be day or night")
	if night.has("mood"):
		_uses("mood." + str(night.mood), where)
	_check_talk(night.get("talk"), where)
	_check_choices(night.get("choices"), where)
	_check_goal(night.get("goal"), where)
	_check_shift(night.get("shift"), where)
	if problems.is_empty():
		_check_can_be_won(night, where)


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


func _check_choices(choices: Variant, where: String) -> void:
	if choices is not Array or choices.size() < 2 or choices.size() > 3:
		_problem(where, "there must be two or three choices")
		return
	for choice: Variant in choices:
		if choice is not Dictionary or choice.get("effect") is not Dictionary:
			_problem(where, "a choice needs text, note, reply and effect")
			continue
		_text(choice, "text", where)
		_text(choice, "note", where)
		_check_line(choice.get("reply"), where)
		_check_effect(choice.effect, where)
		if choice.has("later"):
			_check_later(choice.later, where)


## The café across the street. See [Street].
func _check_street(street: Dictionary) -> void:
	var where := "street"
	_known_keys(street, STREET_KEYS, "street", where)
	for key in ["who", "name", "lost", "won"]:
		_text(street, key, where)
	_known(street.get("who"), _people, where)
	_number(street, "after", where, 1, 10000)
	_names(street.get("guests"), _people, where)
	if street.get("guests") is Array and street.guests.size() != STREET_GUESTS:
		_problem(where, "there must be %d guests" % STREET_GUESTS)
	for front in ["ours", "his"]:
		if _check_pieces(street.get(front), "street, " + front) > MOST_IN_FRONT:
			_problem("street, " + front, "too much for a phone: more than %d triangles" % MOST_IN_FRONT)
	if street.get("tricks") is not Array or street.tricks.is_empty() or street.tricks.size() > MOST_TRICKS:
		_problem(where, "there must be 1 to %d tricks" % MOST_TRICKS)
		return
	for trick: Variant in street.tricks:
		if trick is not Dictionary:
			_problem(where, "a trick must be a group of fields")
			continue
		_known_keys(trick, TRICK_KEYS, "trick", where)
		_text(trick, "name", where)
		_text(trick, "note", where)
		_number(trick, "pull", where, 1, 100)
		_check_price(trick, where)
		_check_line(trick.get("reply"), where)
	if street.get("beaten") is not Dictionary:
		_problem(where, "what happens when he is beaten is missing")
		return
	_known_keys(street.beaten, BEATEN_KEYS, "beaten", where)
	_text(street.beaten, "title", where)
	_check_talk(street.beaten.get("talk"), where)
	_check_price(street.beaten, where)
	_number(street.beaten, "fame", where, 0, 100)


## Money that grows with the nights.
func _check_price(data: Dictionary, where: String) -> void:
	_number(data, "price", where, 1, 10000)
	_number(data, "each_night", where, 0, 100)


## Something the rival does. At least one answer must cost nothing, or a poor player is stuck.
func _check_move(move: Dictionary, id: String) -> void:
	var where := "move " + id
	if not id.is_valid_filename():
		_problem(where, "the id is unusable")
	_known_keys(move, MOVE_KEYS, "move", where)
	_text(move, "title", where)
	_text(move, "question", where)
	_number(move, "after", where, 1, 10000)
	_check_talk(move.get("talk"), where)
	var choices: Variant = move.get("choices")
	if choices is not Array or choices.size() < 2 or choices.size() > 3:
		_problem(where, "there must be two or three choices")
		return
	var is_free := false
	for choice: Variant in choices:
		if choice is not Dictionary:
			_problem(where, "a choice must be a group of fields")
			continue
		_known_keys(choice, ANSWER_KEYS, "answer", where)
		_text(choice, "text", where)
		_text(choice, "note", where)
		_check_line(choice.get("reply"), where)
		_check_gain(choice, where)
		if choice.has("later"):
			_check_later(choice.later, where)
		is_free = is_free or (choice.get("money", 0.0) is float and choice.get("money", 0.0) >= 0)
	if not is_free:
		_problem(where, "one answer must cost nothing")


## What comes of an answer some evenings later.
func _check_later(later: Variant, where: String) -> void:
	_uses("choice.later", where)
	if later is not Dictionary:
		_problem(where, "later must be a group of fields")
		return
	_known_keys(later, LATER_KEYS, "later", where)
	_number(later, "nights", where, LATER_NIGHTS[0], LATER_NIGHTS[1])
	_check_talk(later.get("talk"), where)
	_check_gain(later, where)


func _check_gain(gain: Dictionary, where: String) -> void:
	for key: String in GAIN_NUMBERS:
		if gain.has(key):
			_number(gain, key, where, GAIN_NUMBERS[key][0], GAIN_NUMBERS[key][1])


## Other things that must be bought first: their id to their level.
func _check_needs(needs: Variant, where: String) -> void:
	if needs is not Dictionary:
		_problem(where, "needs must be a group of levels")
		return
	for id: Variant in needs:
		_known(id, _upgrades, where)
		var prices: Variant = _upgrades[id].get("prices") if _upgrades.get(id) is Dictionary else null
		_number(needs, id, where, 1, prices.size() if prices is Array and prices else MOST_LEVELS)


## Two things that wait for each other could never be bought.
func _needs_itself(id: String) -> bool:
	var found: Array = []
	var next: Array = [id]
	while next:
		var upgrade: Variant = _upgrades.get(next.pop_back())
		var needs: Variant = upgrade.get("needs") if upgrade is Dictionary else null
		for other: Variant in (needs if needs is Dictionary else {}):
			if other is String and other == id:
				return true
			if other not in found:
				found.append(other)
				next.append(other)
	return false


func _check_effect(effect: Dictionary, where: String) -> void:
	for key: Variant in effect:
		_uses("effect." + str(key), where)
		if EFFECT_NUMBERS.has(key):
			_number(effect, key, where, EFFECT_NUMBERS[key][0], EFFECT_NUMBERS[key][1])


## Something the shop sells. Its effect counts once for every level.
func _check_upgrade(upgrade: Dictionary, where: String) -> void:
	_known_keys(upgrade, UPGRADE_KEYS, "upgrade", where)
	_text(upgrade, "name", where)
	_text(upgrade, "note", where)
	var prices: Variant = upgrade.get("prices")
	if prices is not Array or prices.is_empty() or prices.size() > MOST_LEVELS:
		_problem(where, "there must be a price for each of 1 to %d levels" % MOST_LEVELS)
		return
	var nights: Variant = upgrade.get("nights", prices.map(func(_price: Variant) -> int: return 0))
	if nights is not Array or nights.size() != prices.size():
		_problem(where, "nights must have a number for each level")
		return
	var is_cafe := str(upgrade.get("look")) == "stage"
	if is_cafe != (str(upgrade.get("shelf")) == "cafe"):
		_problem(where, "the stages of the café, and nothing else, are on the shelf cafe")
	if is_cafe and prices.size() != _stages - 1:
		_problem(where, "there must be a price for each stage after the first")
	for i in prices.size():
		_number({"price": prices[i]}, "price", where, 1, 1000000)
		_number({"nights": nights[i]}, "nights", where, 0, 10000)
	for key in ["look", "shelf"]:
		if upgrade.has(key):
			_uses("%s.%s" % [key, upgrade[key]], where)
	if upgrade.has("thing"):
		_uses("upgrade.thing", where)
		_known(upgrade.thing, _things, where)
		if upgrade.thing in _sold:
			_problem(where, "something else brings %s already" % upgrade.thing)
		_sold.append(upgrade.thing)
	if upgrade.has("adds"):
		_known(upgrade.adds, _drinks, where)
	_check_needs(upgrade.get("needs", {}), where)
	if upgrade.get("effect") is not Dictionary or upgrade.effect.is_empty():
		_problem(where, "effect is missing")
		return
	for key: Variant in upgrade.effect:
		_uses("effect." + str(key), where)
		if UPGRADE_NUMBERS.has(key):
			_number(upgrade.effect, key, where, UPGRADE_NUMBERS[key][0], UPGRADE_NUMBERS[key][1])
		else:
			_problem(where, "the shop cannot sell " + str(key))


## One look of the whole café. See [Recipe] for its furniture.
func _check_stage(stage: Variant) -> void:
	if stage is not Dictionary:
		_problem("stages", "a stage must be a group of fields")
		return
	var where := "stage " + str(stage.get("id"))
	_known_keys(stage, STAGE_KEYS, "stage", where)
	for key in ["id", "name", "note"]:
		_text(stage, key, where)
	for cover in ["floor", "wall"]:
		if stage.has(cover):
			_text(stage[cover], "picture", where)
			_number(stage[cover], "size", where, 0.1, 10)
	if stage.has("dado") and (stage.dado is not String or not Color.html_is_valid(stage.dado)):
		_problem(where, "dado must be written like a8380e")
	if stage.has("backs") and stage.backs is not bool:
		_problem(where, "backs must be true or false")
	for thing: String in FURNITURE:
		var place := "%s, %s" % [where, thing]
		if _check_pieces(stage.get(thing), place) > FURNITURE[thing]:
			_problem(place, "too much for a phone: more than %d triangles" % FURNITURE[thing])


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
			return BALL_TRIANGLES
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
		_hung[str(part.get("picture"))] = true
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


func _check_goal(goal: Variant, where: String) -> void:
	if goal is not Dictionary:
		_problem(where, "goal is missing")
		return
	_uses("goal." + str(goal.get("kind")), where)
	var counts: Array = GOAL_COUNTS.get(goal.get("kind"), [1, 1])
	_number(goal, "count", where, counts[0], counts[1])
	_text(goal, "text", where)
	if goal.get("kind") == "sell" or goal.has("drink"):
		_known(goal.get("drink"), _drinks, where)
	if goal.has("lost_max"):
		_number(goal, "lost_max", where, 0, 100)


func _check_shift(shift: Variant, where: String) -> void:
	if shift is not Dictionary:
		_problem(where, "shift is missing")
		return
	_known_keys(shift, SHIFT_KEYS, "shift", where)
	_numbers(shift, SHIFT_NUMBERS, where)
	if shift.get("rush") is not bool:
		_problem(where, "rush must be true or false")
	_names(shift.get("menu"), _drinks, where)
	_names(shift.get("people"), _people, where)
	if shift.get("events") is not Array:
		_problem(where, "events must be a list")
		return
	for event: Variant in shift.events:
		if event is not Dictionary:
			_problem(where, "an event needs kind and at")
			continue
		_uses("event." + str(event.get("kind")), where)
		_number(event, "at", where, 0, 600)
	if shift.has("vip"):
		_check_vip(shift.vip, where)


## A night nobody can win would close every night after it.
func _check_can_be_won(night: Dictionary, where: String) -> void:
	var goal: Dictionary = night.goal
	var shift: Dictionary = night.shift
	var vip: Dictionary = shift.get("vip", {})
	# An answer of the player can make the night shorter.
	var shortest: float = shift.seconds + night.choices.map(func(choice: Dictionary) -> float: return choice.effect.get("seconds", 0.0)).min()
	match goal.kind:
		"vip" when vip.is_empty():
			_problem(where, "a vip goal needs a vip")
		"drum" when not shift.events.any(func(event: Dictionary) -> bool: return event.kind == "drum"):
			_problem(where, "a drum goal needs a drum event")
		"sell" when goal.get("drink") not in shift.menu:
			_problem(where, "what is to be sold must be on the menu")
		"perfect" when shift.perfect <= 0 and not vip.get("perfect", false):
			_problem(where, "a perfect goal needs orders to pour")
	for event: Dictionary in shift.events:
		if event.at >= shortest:
			_problem(where, "an event comes after the end")
	if vip and vip.after * shift.gap > shortest / 2.0:
		_problem(where, "the vip comes too late to be served")


func _check_vip(vip: Variant, where: String) -> void:
	if vip is not Dictionary:
		_problem(where, "vip must be a group of fields")
		return
	_text(vip, "who", where)
	_known(vip.get("who"), _people, where)
	_number(vip, "after", where, 0, 100)
	if vip.has("drink"):
		_known(vip.drink, _drinks, where)
	for key in ["perfect", "double"]:
		if vip.get(key, false) is not bool:
			_problem(where, "vip.%s must be true or false" % key)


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
