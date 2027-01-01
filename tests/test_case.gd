class_name TestCase
extends Node
## Base of the test files.

var problems: PackedStringArray = []
## Set it in a test that makes the game report an error on purpose.
var expects_errors := false


func equal(got: Variant, wanted: Variant, what := "") -> void:
	if typeof(got) != typeof(wanted) or got != wanted:
		problems.append("%s got %s, wanted %s" % [what, got, wanted])


func is_true(value: bool, what: String) -> void:
	if not value:
		problems.append(what)


## A small description of a pack, for tests that never open it.
func pack(id: String, version: int, engine := 1, needs := {}, path := "") -> PackInfo:
	var info := PackInfo.from_json({"id": id, "version": version, "title": id, "engine": engine, "needs": needs})
	info.path = path
	return info


func versions(picked: Dictionary[String, PackInfo]) -> Dictionary:
	var found := {}
	for id in picked:
		found[id] = picked[id].version
	return found


## Waits until [param what] is true. Returns false if that takes too long.
func wait_for(what: Callable, seconds := 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not what.call():
		await get_tree().process_frame
	return what.call()


func party_plan(id: String, picks: Array = [], price := 400) -> PartyPlan:
	var plan := PartyPlan.new()
	plan.id = id
	plan.price = price
	plan.picks.assign(picks)
	return plan


## Books whose chapters were all read, but of which none counts yet: no card about them gets in the way.
func read_books() -> Accounts:
	var accounts := Accounts.new()
	for id in Accounts.CHAPTERS:
		accounts.chapters[id] = 0
	return accounts
