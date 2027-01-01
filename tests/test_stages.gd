extends TestCase
## The looks of the café, and the furniture that is written down in a pack.

const BOX := {"shape": "box", "paint": "wood", "size": [0.2, 0.4, 0.6], "at": [1.0, 0.0, 0.0]}
## One chair is drawn up to 32 times, a table 8 times.
const MOST_TRIANGLES := {"chair": 2500, "table": 4200, "light": 6000, "counter": 2500}


class StagePack extends PackFiles:
	var _stages: Variant

	func _init(stages: Variant) -> void:
		_stages = stages

	func has(file: String) -> bool:
		return file == "stages.json"

	func has_picture(_name: String) -> bool:
		return true

	func picture_size(_name: String) -> Vector2i:
		return Vector2i(256, 256)

	func read_json(_file: String) -> Variant:
		return _stages


func _bounds(parts: Array) -> AABB:
	return Recipe.mesh(parts).get_aabb()


func _triangles(mesh: Mesh) -> int:
	var count := 0
	for i in mesh.get_surface_count():
		count += mesh.surface_get_array_index_len(i) / 3
	return count


## A stage from the game with something changed, as it would come in a pack.
func _problems(change: Dictionary) -> PackedStringArray:
	return PackChecker.check(StagePack.new([Content.stage(1).merged(change, true)]), null).problems


func _piece_problems(change: Dictionary) -> PackedStringArray:
	return _problems({"chair": [BOX.merged(change, true)]})


func test_a_mirrored_piece_stands_on_the_other_side() -> void:
	equal(_bounds([BOX]).get_center().snappedf(0.01), Vector3(1, 0, 0))
	var twins := _bounds([{"shape": "both", "parts": [BOX]}])
	equal(twins.get_center().snappedf(0.01), Vector3.ZERO)
	equal(snappedf(twins.size.x, 0.01), 2.2)


func test_a_leaning_piece_leans_the_other_way_on_the_other_side() -> void:
	var twins := _bounds([{"shape": "both", "parts": [BOX.merged({"turn": [0.0, 0.0, 0.5]})]}])
	equal(snappedf(twins.position.x, 0.01), snappedf(-twins.end.x, 0.01))


func test_a_ring_goes_all_around() -> void:
	var ring := _bounds([{"shape": "ring", "count": 4.0, "parts": [BOX.merged({"size": [0.2, 0.2, 0.2]}, true)]}])
	equal(ring.get_center().snappedf(0.01), Vector3.ZERO)
	is_true(ring.size.is_equal_approx(Vector3(2.2, 0.2, 2.2)), "size of the ring: %s" % ring.size)


func test_every_shape_and_paint_exists() -> void:
	for feature: String in EngineInfo.FEATURES:
		if feature.begins_with("paint."):
			is_true(CafePaint.named(feature.trim_prefix("paint.")) != null, feature)
	for part: Dictionary in [BOX, {"shape": "cylinder", "radius": [0.1, 0.2], "height": 1.0}, {"shape": "ball", "radius": 0.2},
		{"shape": "lathe", "line": [[0.1, 0.0], [0.2, 1.0]]}, {"shape": "pipe", "radius": 0.1, "line": [[0.0, 0.0, 0.0], [0.0, 1.0, 0.0]]}]:
		is_true(_bounds([part.merged({"paint": "wood"})]).size.y > 0.3, "shape " + part.shape)


func test_every_stage_can_be_drawn_on_a_phone() -> void:
	for level in Content.all.stages.size():
		var stage := Content.stage(level)
		for thing: String in MOST_TRIANGLES:
			var count := _triangles(Recipe.mesh(stage[thing]))
			is_true(count > 0 and count <= MOST_TRIANGLES[thing], "%s of %s has %d triangles" % [thing, stage.id, count])
		for cover: String in ["floor", "wall"]:
			is_true(not stage.has(cover) or Content.stage_picture(stage[cover].picture) != null, "%s of %s" % [cover, stage.id])


func test_people_sit_and_eat_at_the_same_height_in_every_stage() -> void:
	for level in Content.all.stages.size():
		var stage := Content.stage(level)
		is_true(absf(_bounds(stage.table).end.y - 0.86) < 0.04, "%s: the table is %.2f high" % [stage.id, _bounds(stage.table).end.y])
		is_true(absf(_bounds(stage.chair).position.y) < 0.06, stage.id + ": the chair stands on the floor")


func test_there_is_always_a_stage() -> void:
	equal(Content.stage(-1), Content.all.stages[0])
	equal(Content.stage(99), Content.all.stages[-1])


func test_a_good_stage_passes() -> void:
	equal(_problems({}), PackedStringArray())
	equal(_piece_problems({}), PackedStringArray())


func test_finds_what_is_wrong_in_a_stage() -> void:
	for change: Dictionary in [{"name": ""}, {"note": 3}, {"chair": []}, {"table": null}, {"light": "x"}, {"counter": [5]},
		{"dado": "blue-ish"}, {"backs": "no"}, {"backs": null}, {"floor": {"picture": "dirt"}}, {"wall": "mud"},
		{"floor": {"size": 2.0}}, {"roof": 1}]:
		is_true(not _problems(change).is_empty(), "finds " + str(change))
	is_true(not PackChecker.check(StagePack.new(["x"]), null).problems.is_empty(), "not a stage at all")
	is_true(not PackChecker.check(StagePack.new({}), null).problems.is_empty(), "not a list")


func test_finds_what_is_wrong_in_a_piece() -> void:
	for change: Dictionary in [{"shape": "egg"}, {"paint": "gold-ish"}, {"size": [1.0, 1.0]}, {"size": "big"}, {"at": [0.0, 0.0, 99.0]},
		{"turn": ["x", 0.0, 0.0]}, {"colour": "red"}, {"shape": "ball"}, {"shape": "ball", "radius": 0},
		{"shape": "cylinder", "radius": [1.0, 1.0]},
		{"shape": "lathe", "line": [[0.0, 0.0]]}, {"shape": "pipe", "radius": 0.1, "line": [[0.0, 0.0], [1.0, 1.0]]}, {"sides": 500},
		{"shape": "ring", "count": 99.0, "parts": [BOX]}, {"shape": "ring", "count": 2.0, "from": "x", "parts": [BOX]}, {"shape": "both"},
		{"shape": "both", "parts": [{"shape": "both", "parts": [BOX]}]}]:
		is_true(not _piece_problems(change).is_empty(), "finds " + str(change))
	var many := []
	many.resize(400)
	many.fill(BOX)
	is_true(not _problems({"chair": many}).is_empty(), "too many pieces")
	var vase := {"shape": "lathe", "paint": "wood", "sides": 48.0, "line": []}
	for i in 24:
		vase.line.append([0.1 + i % 2, i * 0.1])
	is_true(not _problems({"chair": [vase]}).is_empty(), "one piece with too many triangles")


func test_only_one_pack_brings_the_stages() -> void:
	var content := PackContent.new()
	equal(content.add(StagePack.new([Content.stage(0)])), PackedStringArray())
	is_true(not content.add(StagePack.new([Content.stage(1)])).is_empty(), "the second is refused")
	equal(content.stages.size(), 1)
