class_name PackContent
extends RefCounted
## What one or more packs bring together: drinks, people, groups of friends, places, nights
## what the shop sells, the stages of the café, things to decorate it with, the rival,
## the big nights, what the way through Egypt looks like, the stations of the radio, and the books.

## Every part is a JSON file of the same name in the pack.
const PARTS: PackedStringArray = ["drinks", "people", "groups", "places", "nights", "upgrades", "stages", "things", "street",
	"moves", "parties", "acts", "sights", "lands", "stations", "accounts"]
## The parts that are groups of named things.
const NAMED: PackedStringArray = ["drinks", "people", "places", "upgrades", "things", "moves", "parties", "acts", "sights", "lands",
	"stations"]
## The parts that are one group of fields, which only one pack can have.
const SINGLE: PackedStringArray = ["street", "accounts"]

var drinks: Dictionary[String, Dictionary] = {}
var people: Dictionary[String, Dictionary] = {}
## People who come in together. The first one orders.
var groups: Array = []
var places: Dictionary[String, Dictionary] = {}
## Night id to night, in the order they are played.
var nights: Dictionary[String, Dictionary] = {}
var upgrades: Dictionary[String, Dictionary] = {}
## What the café looks like, from a few crates on a corner to a hall for pashas. See [Recipe].
var stages: Array = []
## Decoration: id to where it stands and what it is made of. See [CafeThing].
var things: Dictionary[String, Dictionary] = {}
## The café across the street: whose it is, how both look from outside, who sits there, what the
## player can do about it, and what happens when its owner gives up. See [Street].
var street: Dictionary = {}
## What the rival does from time to time: id to what is said and the answers.
var moves: Dictionary[String, Dictionary] = {}
## Big nights that people book: id to who comes to ask, who is on the stage and what happens at the
## height of the night. See [Party].
var parties: Dictionary[String, Dictionary] = {}
## Who and what the player can hire for a big night. See [PartyPlan].
var acts: Dictionary[String, Dictionary] = {}
## What can stand along the way: id to how wide it is and what it is made of. See [Recipe].
var sights: Dictionary[String, Dictionary] = {}
## The land of a place, by the id of the place: its ground, is there water, and its sights. A place
## without one looks like a street in a city. See [WayLand].
var lands: Dictionary[String, Dictionary] = {}
## Stations the radio can play live: id to name and address.
var stations: Dictionary[String, Dictionary] = {}
## The books of the café: their chapters, who gets how much on payday, what the drinks are made of.
## See [Accounts].
var accounts: Dictionary = {}


## Adds everything in a pack. If anything is wrong it adds nothing and says what.
func add(files: PackFiles) -> PackedStringArray:
	var problems: PackedStringArray = []
	var parts: Dictionary[String, Variant] = {}
	for part in PARTS:
		if files.has(part + ".json"):
			parts[part] = files.read_json(part + ".json")
			if parts[part] == null:
				problems.append(part + ".json cannot be read")
	if parts.is_empty():
		problems.append("the pack is empty")
	for part: String in NAMED:
		if parts.get(part) != null:
			problems.append_array(_clashes(part, parts[part], get(part)))
	for part in ["groups", "stages"]:
		if parts.get(part) != null and parts[part] is not Array:
			problems.append(part + ".json must be a list")
	if parts.get("stages") and stages:
		problems.append("stages: another pack has them already")
	for part in SINGLE:
		if parts.get(part) != null and (parts[part] is not Dictionary or get(part)):
			problems.append(part + ": it must be a group of fields, and only one pack can have it")
	if parts.get("nights") != null:
		parts.nights = _nights_by_id(parts.nights, problems)
	if problems.is_empty():
		_take(parts)
	return problems


## Ids of the nights of one place, in order.
func nights_of(place: String) -> PackedStringArray:
	var ids: PackedStringArray = []
	for id in nights:
		if nights[id].place == place:
			ids.append(id)
	return ids


## Every night, in the order of the journey.
func all_nights() -> PackedStringArray:
	var ids: PackedStringArray = []
	for place in places_in_order():
		ids.append_array(nights_of(place))
	return ids


## What the shop gets when this many nights are won.
func arrivals(nights_won: int) -> PackedStringArray:
	return PackedStringArray(upgrades.keys().filter(func(id: String) -> bool:
		return upgrades[id].get("nights", []).any(func(after: float) -> bool: return int(after) == nights_won)))


## Ids of the places, in the order they are played.
func places_in_order() -> Array[String]:
	var ids := places.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return places[a].order < places[b].order)
	return ids


## What somebody can perform: the act whose first person they are, or an empty text.
func act_of(who: String) -> String:
	for id in acts:
		if not acts[id].get("is_extra", false) and acts[id].has("people") and acts[id].people[0].who == who:
			return id
	return ""


## Everybody who belongs to an act.
func people_of_act(id: String) -> PackedStringArray:
	return PackedStringArray(acts.get(id, {}).get("people", []).map(func(person: Dictionary) -> String: return person.who))


func _take(parts: Dictionary[String, Variant]) -> void:
	for part: String in NAMED + SINGLE + PackedStringArray(["nights"]):
		get(part).merge(parts.get(part, {}))
	groups.append_array(parts.get("groups", []))
	stages.append_array(parts.get("stages", []))


## A pack adds new things. To change a thing, publish a new version of the pack that brought it.
func _clashes(part: String, added: Variant, present: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = []
	if added is not Dictionary:
		return [part + ".json must be a group of named things"]
	for key: String in added:
		if added[key] is not Dictionary:
			problems.append("%s: %s is not a group of fields" % [part, key])
		elif present.has(key):
			problems.append("%s: %s is already there" % [part, key])
	return problems


func _nights_by_id(list: Variant, problems: PackedStringArray) -> Dictionary:
	var by_id := {}
	if list is not Array:
		problems.append("nights.json must be a list")
		return by_id
	for night: Variant in list:
		var id: Variant = night.get("id") if night is Dictionary else null
		if id is not String or not id.is_valid_filename() or by_id.has(id) or nights.has(id):
			problems.append("nights: an id is missing, unusable or used twice: %s" % id)
		else:
			by_id[id] = night
	return by_id
