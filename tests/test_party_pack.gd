extends TestCase
## What a pack may say about a big night and who performs there, and what is refused.

const CAIRO := "res://packs/cairo"

var _party: Dictionary = PackFiles.open(CAIRO).read_json("parties.json").sebou
var _match: Dictionary = PackFiles.open(CAIRO).read_json("parties.json").match
var _act: Dictionary = PackFiles.open(CAIRO).read_json("acts.json").duffs


class TextPack extends PackFiles:
	var _parts: Dictionary

	func _init(parts: Dictionary) -> void:
		_parts = parts

	func has(file: String) -> bool:
		return _parts.has(file)

	func read_json(file: String) -> Variant:
		return _parts[file]


func _before() -> PackContent:
	var content := PackContent.new()
	content.add(PackFiles.open(CAIRO))
	content.parties.clear()
	return content


func _check(parts: Dictionary) -> PackChecker:
	return PackChecker.check(TextPack.new(parts), _before())


func _party_problems(change: Dictionary, of := _party) -> PackedStringArray:
	return _check({"parties.json": {"test": of.merged(change, true)}}).problems


func _act_problems(change: Dictionary) -> PackedStringArray:
	return _check({"acts.json": {"test": _act.merged(change, true)}}).problems


func _without(data: Dictionary, key: String) -> Dictionary:
	var copy := data.duplicate()
	copy.erase(key)
	return copy


func test_the_right_ones_pass_and_need_a_new_engine() -> void:
	equal(_party_problems({}), PackedStringArray())
	equal(_party_problems({}, _match), PackedStringArray())
	equal(_act_problems({}), PackedStringArray())
	for part: Dictionary in [{"parties.json": {"test": _party}}, {"acts.json": {"test": _act}}]:
		equal(_check(part).level, 5, "older games leave it alone:")


func test_what_is_wrong_with_a_party() -> void:
	var host: Dictionary = _party.hosts[0]
	for change: Dictionary in [
		{"name": ""}, {"title": 3.0}, {"who": "nobody"}, {"banner": "x".repeat(60)}, {"after": -1.0}, {"price": "much"},
		{"talk": []}, {"yes": ["nobody", "x"]}, {"no": "x"}, {"happy": null}, {"poem": ["boss"]}, {"colors": ["red"]},
		{"colors": ["zzzzzz", "ffffff", "ffffff", "ffffff"]}, {"hosts": []}, {"hosts": [host, host, host, host, host]},
		{"hosts": [host.merged({"pose": "fly"}, true)]}, {"hosts": [host.merged({"at": [9.0, 0.0, 0.0]}, true)]},
		{"hosts": [host.merged({"holds": {"grip": "foot", "parts": []}}, true)]}, {"hosts": ["boss"]}, {"stand": []},
		{"picks": ["nothing"]}, {"picks": ["decor"], "loves": "duffs"}, {"moment": null}, {"match": []}, {"extra": 1.0},
	]:
		is_true(not _party_problems(change).is_empty(), "%s is wrong" % [change])


func test_what_is_wrong_with_the_moment() -> void:
	var moment: Dictionary = _party.moment
	var candles: Dictionary = PackFiles.open(CAIRO).read_json("parties.json").birthday.moment
	var heavy := []
	for i in 20:
		heavy.append({"shape": "ball", "paint": "gilt", "radius": 0.1})
	var ring := [{"shape": "ring", "count": 24.0, "parts": heavy}]
	for change: Dictionary in [
		{"kind": "sleep"}, {"title": ""}, {"at": [0.0]}, {"near": 40.0}, {"count": 1.0}, {"throws": heavy},
		{"targets": []}, {"relighs": 2.0}, {"parts": ring}, {"lit": "x"},
	]:
		is_true(not _party_problems({"moment": moment.merged(change, true)}).is_empty(), "%s is wrong" % [change])
	for change: Dictionary in [
		{"lit": []}, {"lit": ring}, {"throws": "x"}, {"throws": heavy}, {"relights": 0.0}, {"targets": [[0.0, 1.0, 0.0]]},
		{"targets": [1.0, 2.0, 3.0]},
	]:
		is_true(not _party_problems({"moment": candles.merged(change, true)}).is_empty(), "candles with %s are wrong" % [change])


func test_what_is_wrong_with_an_act() -> void:
	for change: Dictionary in [
		{"name": ""}, {"part": 0.9}, {"joy": 100.0}, {"people": []}, {"people": [1.0]}, {"is_loud": 1.0},
		{"cheer": null}, {"throws": []}, {"cost": 4.0},
	]:
		is_true(not _act_problems(change).is_empty(), "%s is wrong" % [change])
	is_true(not _check({"acts.json": {"test": _without(_act, "people")}}).problems.is_empty(), "nobody performs")


func test_a_score_board_belongs_on_the_stage() -> void:
	for change: Dictionary in [{"ours": ""}, {"board": [0.0, 90.0, 0.0]}, {"screen": null}, {"third": "x"}]:
		is_true(not _party_problems({"match": _match.match.merged(change, true)}, _match).is_empty(), "%s is wrong" % [change])


## Everything that is asked for while a big night goes on is there.
func test_cairo_has_every_recording() -> void:
	for id in Content.all.parties:
		for line: String in ["song", "happy", "sad"] if id != "match" else ["happy", "sad"]:
			is_true(Content.recording("parties/%s-%s" % [id, line]) != null, "%s-%s" % [id, line])
		if Content.all.parties[id].has("poem"):
			is_true(Content.recording("parties/%s-poem" % id) != null, id + "-poem")
	for id in Content.all.acts:
		if not Content.all.acts[id].get("is_extra", false):
			is_true(Content.recording("parties/%s-song" % id) != null, id + "-song")
	for line in ["start", "attack", "goal", "miss", "penalty", "whistle",
			"ours", "theirs", "quarrel", "shove-1", "shove-2", "peace", "friends", "legend"]:
		is_true(Content.recording("parties/" + line) != null, line)
	is_true(Content.recording("parties/nothing") == null, "nothing is nothing")


func test_everyone_on_a_stage_has_a_body() -> void:
	for id in Content.all.parties:
		var plan := PartyPlan.new()
		plan.id = id
		plan.picks.assign(Content.all.parties[id].picks)
		for who in PartyStage.who_comes(plan, Content.all):
			is_true(Content.person_model(who) != null, who)
