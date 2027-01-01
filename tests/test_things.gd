extends TestCase
## Decoration that is written down in a pack: how it looks, where it stands, and what is refused.

const MOST_TRIANGLES := 12000
const BOX := {"shape": "box", "paint": "wood", "size": [0.2, 0.4, 0.6]}
const THING := {"at": [1.0, 0.0, 2.0], "parts": [BOX]}


class ThingPack extends PackFiles:
	var _files: Dictionary
	var _pictures: PackedStringArray

	func _init(files: Dictionary, pictures: PackedStringArray = []) -> void:
		_files = files
		_pictures = pictures

	func has(file: String) -> bool:
		return _files.has(file)

	func has_picture(name: String) -> bool:
		return name in _pictures

	func picture_size(name: String) -> Vector2i:
		return Vector2i(256, 256) if name in _pictures else Vector2i.ZERO

	func read_json(file: String) -> Variant:
		return _files[file]


func _enter_tree() -> void:
	Progress._file = "user://test_things.json"
	for list: Dictionary in [Progress.stars, Progress.upgrades, Progress.seen, Progress.hidden]:
		list.clear()
	Progress.cafe_name = ""


func _problems(change: Dictionary, pictures: PackedStringArray = []) -> PackedStringArray:
	return PackChecker.check(ThingPack.new({"things.json": {"stool": THING.merged(change, true)}}, pictures), null).problems


func _triangles(node: Node) -> int:
	var count := 0
	for child in node.get_children():
		count += _triangles(child)
	if node is MeshInstance3D:
		for i: int in node.mesh.get_surface_count():
			count += node.mesh.surface_get_array_index_len(i) / 3
	return count


func _decor() -> PackedStringArray:
	return PackedStringArray(Content.all.upgrades.keys().filter(func(id: String) -> bool: return Content.all.upgrades[id].has("thing")))


func test_every_piece_can_be_drawn_on_a_phone() -> void:
	is_true(not Content.all.things.is_empty(), "there is decoration")
	for id in Content.all.things:
		var thing := CafeThing.new(Content.all.things[id], 0.0)
		add_child(thing)
		var count := _triangles(thing)
		is_true(count > 0 and count <= MOST_TRIANGLES, "%s has %d triangles" % [id, count])
		thing.free()


func test_every_piece_is_for_sale() -> void:
	var sold := Array(_decor()).map(func(id: String) -> String: return Content.all.upgrades[id].thing)
	for id in Content.all.things:
		equal(sold.count(id), 1, id + " is sold:")


func test_what_belongs_to_the_counter_moves_with_it() -> void:
	for is_by_counter: bool in [false, true]:
		var thing := CafeThing.new(THING.merged({"by_counter": is_by_counter}), 1.4)
		equal(thing.position, Vector3(1, 0, 3.4 if is_by_counter else 2.0))
		thing.free()


func test_what_swings_and_swims_never_stands_still() -> void:
	var moving := [{"motion": "swing", "size": 0.2, "seconds": 4.0, "at": [0.0, 1.0, 0.0], "parts": [BOX]},
		{"motion": "swim", "size": 0.3, "seconds": 4.0, "at": [0.0, 0.5, 0.0], "parts": [BOX]}]
	var thing := CafeThing.new(THING.merged({"moving": moving}), 0.0)
	thing._process(1.0)
	is_true(is_equal_approx(thing._moving[0].rotation.z, 0.2), "the pendulum is at its side")
	is_true(is_equal_approx(thing._moving[1].position.x, 0.3), "the fish is at the glass")
	thing._process(1.0)
	is_true(absf(thing._moving[0].rotation.z) < 0.001, "the pendulum is back in the middle")
	is_true(is_equal_approx(thing._moving[1].rotation.y, PI), "the fish has turned around")
	thing.free()


func test_a_good_thing_passes() -> void:
	equal(_problems({}), PackedStringArray())
	equal(_problems({"turn": [0.0, 1.5, 0.0], "by_counter": true}), PackedStringArray())
	equal(_problems({"parts": [{"shape": "picture", "picture": "film", "size": [0.6, 0.9]}]}, ["art/things/film"]), PackedStringArray())


func test_finds_what_is_wrong_in_a_thing() -> void:
	var fish := {"motion": "swim", "size": 0.3, "seconds": 4.0, "at": [0.0, 0.5, 0.0], "parts": [BOX]}
	var many := []
	many.resize(9)
	many.fill(fish)
	for change: Dictionary in [{"at": null}, {"at": [0.0, 0.0, 40.0]}, {"turn": "left"}, {"by_counter": 1.0}, {"parts": []}, {"parts": "x"},
		{"height": 2.0}, {"moving": "yes"}, {"moving": ["x"]}, {"moving": many}, {"moving": [fish.merged({"motion": "fly"}, true)]},
		{"moving": [fish.merged({"motion": null}, true)]}, {"moving": [fish.merged({"seconds": 0.0}, true)]},
		{"moving": [fish.merged({"size": "big"}, true)]}, {"moving": [fish.merged({"parts": [{"shape": "egg"}]}, true)]},
		{"parts": [{"shape": "picture", "picture": "lost", "size": [0.6, 0.9]}]}, {"parts": [{"shape": "picture", "size": [0.6, 0.9]}]},
		{"parts": [{"shape": "picture", "picture": 5.0, "size": [1.0, 1.0]}]}, {"parts": [{"shape": "picture", "picture": "x"}]}]:
		is_true(not _problems(change).is_empty(), "finds " + str(change))
	is_true(not PackChecker.check(ThingPack.new({"things.json": {"stool": "x"}}), null).problems.is_empty(), "not a thing at all")
	is_true(not PackChecker.check(ThingPack.new({"things.json": []}), null).problems.is_empty(), "not a group of things")


func test_moving_parts_count_for_the_limit() -> void:
	var vase := {"shape": "lathe", "paint": "wood", "sides": 48.0, "line": []}
	for i in 24:
		vase.line.append([0.1 + i % 2, i * 0.1])
	var heavy := {"motion": "swim", "size": 0.3, "seconds": 4.0, "at": [0.0, 0.5, 0.0], "parts": [vase]}
	equal(_problems({"moving": [heavy]}), PackedStringArray())
	var many := []
	many.resize(PackChecker.MOST_MOVING)
	many.fill(heavy)
	is_true(not _problems({"moving": many}).is_empty(), "a whole school of heavy fish")


func test_a_wild_line_is_counted_as_it_is_drawn() -> void:
	var wild := {"shape": "lathe", "paint": "wood", "sides": 48.0, "line": []}
	for i in 24:
		wild.line.append([0.1 + 4.0 * (i % 2), 2.0 * (i % 3)])
	var pipe := {"shape": "pipe", "paint": "wood", "radius": 0.1, "line": [[0.0, 0.0, 0.0], [1.0, 3.0, 0.0], [0.0, 1.0, 4.0]]}
	for part: Dictionary in [wild, pipe]:
		var node := CafeThing.new({"at": [0, 0, 0], "parts": [part]}, 0.0)
		var guess := PackChecker.new()._triangles(part)
		is_true(guess >= _triangles(node) and guess < _triangles(node) * 1.2, "%s: %d for %d" % [part.shape, guess, _triangles(node)])
		node.free()
	is_true(not _problems({"parts": [wild, wild]}).is_empty(), "too much for a phone")


func test_a_pack_cannot_bring_too_much() -> void:
	var things := {}
	for i in PackChecker.MOST_THINGS:
		things["stool%d" % i] = THING
	equal(PackChecker.check(ThingPack.new({"things.json": things}), null).problems, PackedStringArray())
	things["one more"] = THING
	is_true(not PackChecker.check(ThingPack.new({"things.json": things}), null).problems.is_empty(), "too many things")
	var wall := []
	var pictures: PackedStringArray = []
	for i in PackChecker.MOST_HUNG + 1:
		wall.append({"shape": "picture", "picture": "film%d" % i, "size": [0.1, 0.1]})
		pictures.append("art/things/film%d" % i)
	is_true(not _problems({"parts": wall}, pictures).is_empty(), "too many pictures")
	equal(_problems({"parts": wall.slice(1)}, pictures), PackedStringArray())


func test_a_thing_is_sold_only_once() -> void:
	var sold := {"name": "x", "note": "x", "shelf": "decor", "prices": [5.0], "effect": {"tips": 1.02}, "thing": "stool"}
	var pictures: PackedStringArray = ["art/upgrades/a", "art/upgrades/b"]
	var files := {"things.json": {"stool": THING}, "upgrades.json": {"a": sold}}
	var content := PackContent.new()
	equal(PackChecker.check(ThingPack.new(files, pictures), content).problems, PackedStringArray())
	equal(content.add(ThingPack.new(files, pictures)), PackedStringArray())
	var second := ThingPack.new({"upgrades.json": {"b": sold}}, pictures)
	is_true(not PackChecker.check(second, content).problems.is_empty(), "another pack sells it again")
	files["upgrades.json"] = {"a": sold, "b": sold}
	is_true(not PackChecker.check(ThingPack.new(files, pictures), PackContent.new()).problems.is_empty(), "twice in one pack")


func test_two_packs_cannot_bring_the_same_thing() -> void:
	var content := PackContent.new()
	equal(content.add(ThingPack.new({"things.json": {"stool": THING}})), PackedStringArray())
	is_true(not content.add(ThingPack.new({"things.json": {"stool": THING}})).is_empty(), "the second is refused")
	equal(content.things.size(), 1)


func test_what_is_put_away_still_helps() -> void:
	var owned: Dictionary[String, int] = {"zeer": 1, "oud": 1}
	var night := Content.night("cairo-02")
	var plain := ShiftSetup.from_night(night, 0, Content.all)
	var setup := ShiftSetup.from_night(night, 0, Content.all, 0, owned)
	equal(setup.things, ["zeer", "oud"] as Array[String])
	setup.put_away(["zeer", "nothing", "slip"])
	equal(setup.things, ["oud"] as Array[String])
	is_true(setup.patience > plain.patience, "the water keeps people happy")


func test_every_piece_helps_a_little() -> void:
	for id in _decor():
		var plain := ShiftSetup.of_cafe(Content.all, {} as Dictionary[String, int])
		var better := ShiftSetup.of_cafe(Content.all, {id: 1} as Dictionary[String, int])
		var is_better := better.patience > plain.patience or better.tips > plain.tips or better.brewing < plain.brewing
		is_true(is_better or better.rounds > plain.rounds or better.gap < plain.gap, id + " is good for something")


func test_the_sign_shows_the_name_and_long_ones_fit() -> void:
	for name in ["", "قهوة", "م".repeat(Progress.LONGEST_NAME)]:
		Progress.cafe_name = name
		var room := CafeRoom.new(CafeFloor.new(2), Content.stage(0), null, true)
		var words: Label3D = room.find_children("*", "Label3D", true, false)[0]
		equal(words.text, name if name else SignLetters.NAME)
		var width := SignLetters.FONT.get_string_size(words.text, HORIZONTAL_ALIGNMENT_CENTER, -1, SignLetters.LETTERS).x
		is_true(width * words.pixel_size <= CafeRoom.SIGN_WIDTH + 0.01, "%s fits on the sign" % words.text)
		room.free()
	Progress.cafe_name = ""


func test_the_window_goes_to_every_piece() -> void:
	var preview := CafePreview.new()
	preview.size = Vector2(500, 320)
	add_child(preview)
	preview.show_stage(0, null)
	var owned: Dictionary[String, int] = {}
	for id in _decor():
		owned[id] = 1
	preview.show_decor(ShiftSetup.of_cafe(Content.all, owned))
	for id in _decor():
		preview.look_at_piece(Content.all.upgrades[id])
		var eye := preview._next_middle + preview._next_step_back
		is_true(absf(eye.x) < CafeRoom.WIDTH / 2.0 and eye.z > CafeRoom.FRONT and eye.z < CafeRoom.BACK, "%s is seen from inside: %s" % [id, eye])
		is_true(eye.y > 0.3, "%s is not seen from under the floor: %s" % [id, eye])
	preview.look_at_piece({"thing": "zeer"}, false)
	is_true(not preview._pieces["thing zeer"].visible, "an empty place")
	var before := preview._next_middle
	preview.look_at_piece({"thing": "nothing"})
	preview.look_at_piece({})
	equal(preview._next_middle, before, "nobody looks at nothing:")
