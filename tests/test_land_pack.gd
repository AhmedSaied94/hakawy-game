extends TestCase
## What a pack may say about the way through a place and about the radio, and what is refused.

const CAIRO := "res://packs/cairo"

var _sights: Dictionary = PackFiles.open(CAIRO).read_json("sights.json")
var _land: Dictionary = PackFiles.open(CAIRO).read_json("lands.json").cairo
var _station: Dictionary = PackFiles.open(CAIRO).read_json("stations.json").quran


class TextPack extends PackFiles:
	var _parts: Dictionary

	func _init(parts: Dictionary) -> void:
		_parts = parts

	func has(file: String) -> bool:
		return _parts.has(file)

	func read_json(file: String) -> Variant:
		return _parts[file]


func _check(parts: Dictionary) -> PackChecker:
	var before := PackContent.new()
	before.add(PackFiles.open(CAIRO))
	return PackChecker.check(TextPack.new(parts), before)


func _sight_problems(change: Dictionary) -> PackedStringArray:
	return _check({"sights.json": {"test": _sights.palm.merged(change, true)}}).problems


func _land_problems(change: Dictionary) -> PackedStringArray:
	return _check({"lands.json": {"test": _land.merged(change, true)}}).problems


func _station_problems(change: Dictionary) -> PackedStringArray:
	return _check({"stations.json": {"test": _station.merged(change, true)}}).problems


func test_the_right_ones_pass_and_need_a_new_engine() -> void:
	for part: Dictionary in [{"sights.json": {"test": _sights.palm}}, {"lands.json": {"test": _land}}, {"stations.json": {"test": _station}}]:
		var checker := _check(part)
		equal(checker.problems, PackedStringArray())
		equal(checker.level, 5, part.keys()[0])


func test_what_is_wrong_with_a_sight() -> void:
	for change: Dictionary in [{"wide": 0}, {"wide": 99}, {"wide": "1"}, {"parts": "palm"}, {"parts": [{"shape": "star"}]}, {"high": 2}]:
		is_true(not _sight_problems(change).is_empty(), str(change))


func test_a_sight_may_not_be_too_much_for_a_phone() -> void:
	var ball := {"shape": "ball", "paint": "stone", "radius": 1, "sides": 32, "at": [0, 0, 0]}
	var many := []
	many.resize(40)
	many.fill(ball)
	is_true(not _sight_problems({"parts": many}).is_empty(), "forty balls")


func test_what_is_wrong_with_a_land() -> void:
	for change: Dictionary in [{"ground": "lava"}, {"water": 1}, {"beside": ["ufo"]}, {"beside": "palm"}, {"far": "ufo"}, {"sky": "red"},
			{"beside": ["palm", "palm", "palm", "palm", "palm", "palm", "palm", "palm", "palm"]}]:
		is_true(not _land_problems(change).is_empty(), str(change))


func test_what_is_wrong_with_a_station() -> void:
	for change: Dictionary in [{"name": ""}, {"name": "x".repeat(99)}, {"url": ""}, {"url": "http://example.com"}, {"url": "file:///etc"},
			{"url": "https://" + "x".repeat(400)}, {"volume": 9}]:
		is_true(not _station_problems(change).is_empty(), str(change))


func test_ids_belong_to_the_first_pack() -> void:
	var content := PackContent.new()
	content.add(PackFiles.open(CAIRO))
	is_true(not content.add(TextPack.new({"stations.json": {"quran": _station}})).is_empty(), "Cairo has it already")


func test_every_place_of_egypt_has_a_land() -> void:
	for land: Dictionary in Content.all.lands.values():
		for sight: String in land.beside + [land.far]:
			is_true(Content.all.sights.has(sight), sight)
