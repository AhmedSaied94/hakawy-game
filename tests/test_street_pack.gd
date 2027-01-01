extends TestCase
## What a pack may say about the café across the street, and what is refused.

const CAIRO := "res://packs/cairo"

var _street: Dictionary = PackFiles.open(CAIRO).read_json("street.json")
var _move: Dictionary = PackFiles.open(CAIRO).read_json("moves.json").tea_war


class TextPack extends PackFiles:
	var _parts: Dictionary

	func _init(parts: Dictionary) -> void:
		_parts = parts

	func has(file: String) -> bool:
		return _parts.has(file)

	func read_json(file: String) -> Variant:
		return _parts[file]


## Cairo without its rival, so that another pack can bring one.
func _before() -> PackContent:
	var content := PackContent.new()
	content.add(PackFiles.open(CAIRO))
	content.street = {}
	content.moves.clear()
	return content


func _check(parts: Dictionary) -> PackChecker:
	return PackChecker.check(TextPack.new(parts), _before())


func _street_problems(change: Dictionary) -> PackedStringArray:
	return _check({"street.json": _street.merged(change, true)}).problems


func _move_problems(change: Dictionary) -> PackedStringArray:
	return _check({"moves.json": {"test": _move.merged(change, true)}}).problems


func _answers(change: Dictionary) -> Dictionary:
	return {"choices": [_move.choices[0], _move.choices[1].merged(change, true)]}


func test_the_right_ones_pass_and_need_a_new_engine() -> void:
	equal(_street_problems({}), PackedStringArray())
	equal(_move_problems({}), PackedStringArray())
	for part: Dictionary in [{"street.json": _street}, {"moves.json": {"test": _move}}]:
		equal(_check(part).level, 4, "older games leave it alone:")


func test_what_is_wrong_with_a_rival() -> void:
	var trick: Dictionary = _street.tricks[0]
	var many := []
	many.resize(40)
	many.fill({"shape": "ring", "count": 24.0, "parts": [{"shape": "ball", "paint": "gilt", "radius": 0.1}]})
	for change: Dictionary in [
		{"who": "nobody"}, {"name": ""}, {"after": 0}, {"lost": 5}, {"guests": ["n1"]}, {"guests": ["a", "b", "c", "d", "e", "f"]},
		{"ours": []}, {"his": [{"shape": "box", "paint": "neon", "size": [1, 1, 1]}]}, {"his": many}, {"crown": 1},
		{"tricks": []}, {"tricks": [trick, trick, trick, trick]}, {"tricks": [1]}, {"tricks": [trick.merged({"price": 0}, true)]},
		{"tricks": [trick.merged({"pull": -5}, true)]}, {"tricks": [trick.merged({"reply": ["nobody", "x"]}, true)]},
		{"beaten": null}, {"beaten": _street.beaten.merged({"talk": []}, true)}, {"beaten": _street.beaten.merged({"fame": 900}, true)},
	]:
		is_true(not _street_problems(change).is_empty(), "should notice %s" % str(change).left(80))


func test_what_is_wrong_with_a_move() -> void:
	var later: Dictionary = _move.choices[1].later
	for change: Dictionary in [
		{"title": ""}, {"after": "7"}, {"talk": []}, {"talk": [["nobody", "x"]]}, {"question": null}, {"wheather": 1},
		{"choices": []}, {"choices": [_move.choices[0]]}, {"choices": [1, 2]}, _answers({"text": ""}), _answers({"reply": "x"}),
		_answers({"street": 90}), _answers({"money": "5"}), _answers({"monney": 5}), _answers({"later": 3}),
		_answers({"later": later.merged({"nights": 0}, true)}), _answers({"later": later.merged({"talk": []}, true)}),
		_answers({"later": later.merged({"fame": 99}, true)}), _answers({"later": later.merged({"soon": 1}, true)}),
	]:
		is_true(not _move_problems(change).is_empty(), "should notice %s" % str(change).left(80))


func test_a_poor_player_always_has_an_answer() -> void:
	is_true(not _move_problems(_answers({"money": -1})).is_empty(), "both answers cost money")
	for id in Content.all.moves:
		is_true(Content.all.moves[id].choices.any(func(choice: Dictionary) -> bool: return choice.get("money", 0) >= 0), id)


func test_the_name_of_a_move_can_be_saved() -> void:
	is_true(not _check({"moves.json": {"a/b": _move}}).problems.is_empty(), "a slash would be lost")


func test_there_is_one_rival() -> void:
	var content := _before()
	content.street = _street
	is_true(not content.add(TextPack.new({"street.json": _street})).is_empty(), "the second is refused")
	is_true(not content.add(TextPack.new({"street.json": [1]})).is_empty(), "a list is no rival")


## An answer before a night may have a result later as well.
func test_later_in_a_night() -> void:
	var night: Dictionary = _before().nights["cairo-01"]
	is_true(night.choices[0].has("later"), "the first answer of all")
	var checker := PackChecker.new()
	checker._check_later({"nights": 2, "talk": [["boss", "x"]], "money": 9e9}, "here")
	is_true(not checker.problems.is_empty(), "too much money")
