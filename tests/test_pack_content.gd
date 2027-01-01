extends TestCase

const CAIRO := "res://packs/cairo"


## A pack made up in memory: file name to parsed JSON.
class FakeFiles extends PackFiles:
	var parts: Dictionary
	## Who has a body.
	var bodies: PackedStringArray = []

	func _init(from: Dictionary) -> void:
		parts = from

	func has(file: String) -> bool:
		return parts.has(file.get_basename()) or file.get_extension() == "person" and file.get_file().get_basename() in bodies

	func has_picture(name: String) -> bool:
		return not name.contains("faceless")

	func picture_size(name: String) -> Vector2i:
		return Vector2i(3000, 10) if name.contains("huge") else Vector2i(256, 256)

	func read_json(file: String) -> Variant:
		return parts.get(file.get_basename())


func _cairo() -> PackContent:
	var content := PackContent.new()
	content.add(PackFiles.open(CAIRO))
	return content


## A correct pack with one night, borrowed from Cairo.
func _one_night(change := {}) -> FakeFiles:
	var night: Dictionary = _cairo().nights["cairo-02"].duplicate(true)
	night.merge({"id": "moon-01", "place": "moon"}, true)
	night.merge(change, true)
	return FakeFiles.new({"places": {"moon": {"name": "القمر", "area": "هناك", "order": 99}}, "nights": [night]})


func _problems(change: Dictionary) -> PackedStringArray:
	return PackChecker.check(_one_night(change), _cairo()).problems


func test_the_built_in_pack_is_right() -> void:
	var checker := PackChecker.check(PackFiles.open(CAIRO), PackContent.new())
	equal(checker.problems, PackedStringArray())
	equal(checker.level, EngineInfo.LEVEL)
	equal(_cairo().nights_of("cairo").size(), 12, "nights in the game")


func test_pictures_and_sounds_of_the_built_in_pack_are_there() -> void:
	var files := PackFiles.open(CAIRO)
	for key in _cairo().people:
		is_true(files.picture("art/people/" + key) != null, "picture of " + key)
	for time in ["day", "night"]:
		is_true(files.picture("art/places/cairo_" + time) != null, "place at " + time)
	is_true(files.sound("sound/cairo-01-1") != null, "first line is recorded")


func test_a_good_night_passes() -> void:
	equal(_problems({}), PackedStringArray())


func test_finds_what_is_wrong_in_a_night() -> void:
	var shift: Dictionary = _cairo().nights["cairo-02"].shift
	for change: Dictionary in [
		{"title": ""}, {"time": "noon"}, {"talk": []}, {"talk": [["boss"]]}, {"talk": [["nobody", "x"]]}, {"talk": "x"}, {"choices": []},
		{"choices": [1, 2]}, {"goal": null}, {"goal": {"kind": "serve", "count": 0, "text": "x"}}, {"shift": 5}, {"place": "mars"},
		{"shift": shift.merged({"menu": ["poison"]}, true)}, {"shift": shift.merged({"menu": []},
			true)}, {"shift": shift.merged({"tables": 50}, true)},
		{"shift": shift.merged({"seconds": "80"}, true)}, {"shift": shift.merged({"events": [{"kind": "cat"}]}, true)},
		{"shift": shift.merged({"vip": {"who": "nobody", "after": 1}}, true)}, {"mood": ["rain"]},
	]:
		is_true(not _problems(change).is_empty(), "should notice %s" % str(change).left(80))


func test_a_feature_no_engine_knows_is_a_problem() -> void:
	var shift: Dictionary = _cairo().nights["cairo-02"].shift
	is_true(not _problems({"goal": {"kind": "fly", "count": 1, "text": "x"}}).is_empty(), "goal")
	is_true(not _problems({"shift": shift.merged({"events": [{"kind": "ufo", "at": 5}]}, true)}).is_empty(), "event")
	is_true(not _problems({"wheather": "sand"}).is_empty(), "misspelt field")


func test_a_pack_may_not_change_what_another_one_brought() -> void:
	var content := _cairo()
	var problems := content.add(FakeFiles.new({"drinks": {"tea": {"name": "x", "price": 1, "time": 1},
		"new": {"name": "x", "price": 1, "time": 1}}}))
	equal(problems.size(), 1)
	is_true(not content.drinks.has("new"), "nothing of a bad pack is taken")
	equal(content.drinks.tea.name, "شاي")


func test_a_pack_can_bring_new_drinks_and_people() -> void:
	var content := _cairo()
	var files := FakeFiles.new({"drinks": {"moon_tea": {"name": "شاي القمر", "price": 99, "time": 2}}, "people": {"astro": {"name": "رائد"}}})
	files.bodies = ["astro"]
	equal(PackChecker.check(files, content).problems, PackedStringArray())
	equal(content.add(files), PackedStringArray())
	equal(content.drinks.moon_tea.name, "شاي القمر")


func test_new_people_need_a_picture_and_a_body() -> void:
	var files := FakeFiles.new({"people": {"faceless": {"name": "حد"}}})
	equal(PackChecker.check(files, _cairo()).problems.size(), 2)
	files.bodies = ["faceless"]
	equal(PackChecker.check(files, _cairo()).problems.size(), 1)


func test_drinks_are_served_in_cups_the_engine_knows() -> void:
	var files := FakeFiles.new({"drinks": {"tea2": {"name": "شاي", "price": 9, "time": 2, "cup": "bucket", "color": "brown-ish"}}})
	var problems := PackChecker.check(files, null).problems
	is_true(problems.has("drink tea2: the engine does not know cup.bucket"), "the cup is refused")
	is_true(problems.has("drink tea2: color must be written like a8380e"), "the colour is refused")


func test_every_feature_has_a_level_this_engine_reaches() -> void:
	var highest := 0
	for feature in EngineInfo.FEATURES:
		highest = maxi(highest, EngineInfo.FEATURES[feature])
	equal(highest, EngineInfo.LEVEL, "raise LEVEL together with FEATURES:")


func test_pictures_are_measured_before_they_are_opened() -> void:
	var picture := Image.create_empty(300, 170, false, Image.FORMAT_RGBA8)
	picture.fill(Color(1, 0, 0, 0.5))
	equal(PictureSize.of(picture.save_png_to_buffer(), "png"), Vector2i(300, 170), "png")
	equal(PictureSize.of(picture.save_webp_to_buffer(), "webp"), Vector2i(300, 170), "webp without loss")
	equal(PictureSize.of(picture.save_webp_to_buffer(true, 0.8), "webp"), Vector2i(300, 170), "webp with alpha")
	picture.convert(Image.FORMAT_RGB8)
	equal(PictureSize.of(picture.save_webp_to_buffer(true, 0.8), "webp"), Vector2i(300, 170), "plain webp")
	equal(PictureSize.of(PackedByteArray([1, 2, 3]), "png"), Vector2i.ZERO, "junk")
	var files := PackFiles.open(CAIRO)
	is_true(files._make_picture(Image.create_empty(PackFiles.MOST_PIXELS + 1, 1, false,
		Image.FORMAT_RGB8).save_png_to_buffer(), "png") == null, "too wide")


func test_a_vip_and_friends_keep_to_the_rules() -> void:
	var shift: Dictionary = _cairo().nights["cairo-02"].shift
	var vip := {"who": "n1", "after": 1}
	equal(_problems({"shift": shift.merged({"vip": vip.merged({"perfect": true})}, true)}), PackedStringArray())
	for key in ["perfect", "double"]:
		is_true(_problems({"shift": shift.merged({"vip": vip.merged({key: "yes"})}, true)}).size() > 0, key + " must be yes or no")
	var files := _one_night()
	files.parts.groups = [["n1", "n1", "n1", "n1", "n1"]]
	is_true(PackChecker.check(files, _cairo()).problems.size() > 0, "five at a table")


func test_finds_what_is_wrong_in_the_shop() -> void:
	var good := {"name": "راديو", "note": "أم كلثوم", "prices": [100, 200], "effect": {"patience": 1.1}, "look": "tv"}
	equal(_shop_problems(good), PackedStringArray())
	for change: Dictionary in [
		{"name": ""}, {"note": 5}, {"prices": []}, {"prices": "x"}, {"prices": [0]}, {"prices": [1, 2, 3, 4, 5, 6, 7, 8, 9]}, {"nights": [1]},
		{"nights": [1, "x"]}, {"effect": {}}, {"effect": null}, {"effect": {"patience": 99}}, {"effect": {"magic": 1}}, {"effect": {"bonus": 5}},
		{"look": "stage"}, {"look": 5}, {"shelf": 5}, {"shelf": "cafe"}, {"look": "stage", "shelf": "cafe"},
		{"look": "spaceship"}, {"colour": "red"}, {"effect": {"speed": -0.5}}, {"effect": {"gap": 2}}, {"effect": {"patience": 0.5}},
	]:
		is_true(_shop_problems(good.merged(change, true)).size() > 0, "finds " + str(change))
	for name in ["faceless", "huge"]:
		equal(PackChecker.check(FakeFiles.new({"upgrades": {name: good}}), _cairo()).problems.size(), 1, name + ":")


func _shop_problems(upgrade: Dictionary) -> PackedStringArray:
	return PackChecker.check(FakeFiles.new({"upgrades": {"radio": upgrade}}), _cairo()).problems


func test_every_night_can_be_won() -> void:
	var shift: Dictionary = _cairo().nights["cairo-02"].shift.duplicate(true)
	shift.erase("vip")
	shift.merge({"events": [], "perfect": 0, "seconds": 80, "gap": 4}, true)
	var vip := {"who": "n1", "after": 1}
	for kind in ["vip", "drum", "perfect"]:
		var goal := {"kind": kind, "count": 7, "text": "x"}
		equal(_problems({"goal": goal, "shift": shift}).size(), 1, kind + " without what it needs:")
		var good := shift.merged({"vip": vip.merged({"perfect": true}), "events": [{"kind": "drum", "at": 10}]}, true)
		equal(_problems({"goal": goal, "shift": good}), PackedStringArray(), kind)
	equal(_problems({"shift": shift.merged({"events": [{"kind": "cat", "at": 80}]}, true)}).size(), 1, "a cat after the end:")
	equal(_problems({"shift": shift.merged({"vip": vip.merged({"after": 30}, true)}, true)}).size(), 1, "a vip after the end:")


func test_recipes_and_their_needs_are_checked() -> void:
	var good := {"name": "شاي", "note": "x", "prices": [10], "nights": [3], "effect": {"tips": 1.01}, "shelf": "menu",
		"adds": "tea", "needs": {"grind": 2}}
	equal(_shop_problems(good), PackedStringArray())
	for change: Dictionary in [
		{"adds": "poison"}, {"adds": 5}, {"shelf": "roof"}, {"shelf": null},
		{"needs": {"spaceship": 1}}, {"needs": {"grind": 99}}, {"needs": {"grind": "x"}},
		{"needs": ["grind"]}, {"needs": {"radio": 1}},
	]:
		is_true(_shop_problems(good.merged(change, true)).size() > 0, "finds " + str(change))


func test_what_must_be_sold_is_on_the_menu() -> void:
	var shift: Dictionary = _cairo().nights["cairo-02"].shift
	var goal := {"kind": "sell", "count": 3, "text": "x", "drink": "mint"}
	equal(_problems({"goal": goal}).size(), 1, "not on the menu:")
	equal(_problems({"goal": goal, "shift": shift.merged({"menu": ["tea", "mint"]}, true)}), PackedStringArray(), "on the menu:")
	is_true(not _problems({"goal": goal.merged({"drink": "poison"}, true)}).is_empty(), "unknown")
	is_true(not _problems({"goal": {"kind": "sell", "count": 3, "text": "x"}}).is_empty(), "nothing to sell")


func test_goals_stay_within_reach() -> void:
	var shift: Dictionary = _cairo().nights["cairo-02"].shift
	for kind: String in PackChecker.GOAL_COUNTS:
		var range: Array = PackChecker.GOAL_COUNTS[kind]
		var good := shift.merged({"vip": {"who": "n1", "after": 1, "perfect": true}, "events": [{"kind": "drum", "at": 10}]}, true)
		for count: int in range:
			equal(_problems({"goal": {"kind": kind, "count": count, "text": "x", "drink": "tea"}, "shift": good}),
				PackedStringArray(), "%s %d:" % [kind, count])
		equal(_problems({"goal": {"kind": kind, "count": range[1] + 1, "text": "x", "drink": "tea"}, "shift": good}).size(),
			1, kind + " too high:")
	is_true(not _problems({"goal": {"kind": "serve", "count": 5, "text": "x", "drink": 5}}).is_empty(), "a drink must be a name")


func test_an_answer_may_not_cut_the_night_before_its_events() -> void:
	var night: Dictionary = _cairo().nights["cairo-02"]
	var choices: Array = night.choices.duplicate(true)
	choices[0].effect = {"seconds": -45}
	equal(_problems({"choices": choices}).size(), 1, "the cat comes after the end:")


func test_a_broken_price_list_is_only_a_problem() -> void:
	var files := FakeFiles.new({"upgrades": {
		"a": {"name": "x", "note": "x", "prices": 5, "effect": {"tips": 1.1}},
		"b": {"name": "x", "note": "x", "prices": [5], "effect": {"tips": 1.1}, "needs": {"a": 1}},
	}})
	is_true(PackChecker.check(files, _cairo()).problems.size() > 0, "found without an error in the game")
