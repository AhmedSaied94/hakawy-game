class_name PackChecker
extends PieceChecker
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
## Every picture on a wall is in memory as long as it hangs there.
const MOST_THINGS := 24
const MOST_HUNG := 12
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
	"combo", "happy", "menu", "people", "events", "vip", "shows", "chats"]
const SHOW_KEYS: PackedStringArray = ["act", "at"]
const MOST_SHOWS := 4
const CHAT_KEYS: PackedStringArray = ["at", "talk"]
const MOST_CHATS := 4
## One line is no talk, and more keep everybody else from being heard.
const LINES_IN_CHAT := [2, 4]

## A table has four chairs.
const MOST_FRIENDS := 4
## All icons of drinks are in memory at the same time.
const MOST_DRINKS := 60
## More than this of one of the goods would empty the shelf with a few orders.
const MOST_OF_ONE_GOOD := 12
const ICON_PIXELS := 512
const PORTRAIT_PIXELS := 1024

## Names the pack may use: its own and those of the packs before it.
var _drinks: Dictionary = {}
var _places: Dictionary = {}
var _upgrades: Dictionary = {}
var _things: Dictionary = {}
var _goods: Dictionary = {}
var _acts: Dictionary = {}
## How many stages the café has with this pack.
var _stages := 0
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
		_acts = own.acts.merged(before.acts)
		_sold = before.upgrades.values().map(func(upgrade: Dictionary) -> Variant: return upgrade.get("thing"))
	_goods = _goods_of(own).merged(_goods_of(before) if before else {})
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
	for checker: PieceChecker in [PartyChecker.new(), LandChecker.new(), AccountsChecker.new()]:
		checker.read(own, before)
		_take_over(checker)
	if own.things.size() > MOST_THINGS or hung.size() > MOST_HUNG:
		_problem("things", "at most %d, with %d pictures, in one pack" % [MOST_THINGS, MOST_HUNG])
	_check_pictures(files, own)


## What drinks can be made of. Whether it is written well is for [AccountsChecker] to say.
static func _goods_of(content: PackContent) -> Dictionary:
	var goods: Variant = content.accounts.get("goods")
	return goods if goods is Dictionary else {}


## What another checker found belongs to the whole pack.
func _take_over(checker: PieceChecker) -> void:
	problems.append_array(checker.problems)
	level = maxi(level, checker.level)
	hung.merge(checker.hung)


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
	for name in hung:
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
	if drink.has("goods"):
		_check_goods(drink.goods, where)
	if drink.has("color") and (drink.color is not String or not Color.html_is_valid(drink.color)):
		_problem(where, "color must be written like a8380e")


## What it is made of: goods to how much of them.
func _check_goods(needs: Variant, where: String) -> void:
	_uses("drink.goods", where)
	if needs is not Dictionary:
		_problem(where, "goods must be a group of numbers")
		return
	for good: Variant in needs:
		_known(good, _goods, where)
		_number(needs, good, where, 1, MOST_OF_ONE_GOOD)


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
	if shift.has("shows"):
		_check_shows(shift.shows, where)
		if shift.get("vip") is Dictionary and problems.is_empty():
			_check_vip_is_free(shift, where)
	if shift.has("chats"):
		_check_chats(shift.chats, where)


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


## Acts that perform on an ordinary night.
func _check_shows(shows: Variant, where: String) -> void:
	_uses("shift.shows", where)
	if shows is not Array or shows.size() > MOST_SHOWS:
		_problem(where, "shows must be a list of at most %d" % MOST_SHOWS)
		return
	for show: Variant in shows:
		if show is not Dictionary:
			_problem(where, "a show needs act and at")
			continue
		_known_keys(show, SHOW_KEYS, "show", where)
		_known(show.get("act"), _acts, where)
		if _acts.get(show.get("act"), {}).get("is_extra", false):
			_problem(where, "%s does not perform" % show.act)
		_number(show, "at", where, 0, 600)


## What guests say to each other while the café is open.
func _check_chats(chats: Variant, where: String) -> void:
	_uses("shift.chats", where)
	if chats is not Array or chats.size() > MOST_CHATS:
		_problem(where, "chats must be a list of at most %d" % MOST_CHATS)
		return
	for chat: Variant in chats:
		if chat is not Dictionary:
			_problem(where, "a chat needs at and talk")
			continue
		_known_keys(chat, CHAT_KEYS, "chat", where)
		_number(chat, "at", where, 0, 600)
		_check_talk(chat.get("talk"), where)
		if chat.get("talk") is Array and (chat.talk.size() < LINES_IN_CHAT[0] or chat.talk.size() > LINES_IN_CHAT[1]):
			_problem(where, "a chat has %d to %d lines" % LINES_IN_CHAT)


## Nobody can be the special guest and perform in the same night.
func _check_vip_is_free(shift: Dictionary, where: String) -> void:
	for show: Dictionary in shift.shows:
		for person: Dictionary in _acts.get(show.act, {}).get("people", []):
			if person.who == shift.vip.who:
				_problem(where, "%s is the special guest, and performs" % person.who)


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
