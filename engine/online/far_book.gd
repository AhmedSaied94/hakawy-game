class_name FarBook
extends RefCounted
## What this phone remembers about playing with others far away: what the player is called there, who won
## how often, and how Firestore knows the phone again.

const FILE := "user://far.json"
## Nobody remembers more people than this. Those who were not seen for the longest time go first.
const MOST := 60

static var file := FILE
static var _book: FarBook

var me := FarName.any()
## See [member Firestore.renewal].
var renewal := ""
## The other phone to [the matches won here, and those won there]. The last one played with is at the end.
var scores: Dictionary[String, Array] = {}


static func ours() -> FarBook:
	if _book == null:
		_book = _read()
	return _book


## Writes down a match. Returns the score between the two.
func write_down(other: String, is_won: bool) -> PackedInt32Array:
	var score := score_with(other)
	score[0 if is_won else 1] += 1
	scores.erase(other)
	scores[other] = Array(score)
	while scores.size() > MOST:
		scores.erase(scores.keys()[0])
	save()
	return score


func score_with(other: String) -> PackedInt32Array:
	return PackedInt32Array(scores.get(other, [0, 0]))


func save() -> void:
	var paper := FileAccess.open(file, FileAccess.WRITE)
	if paper == null:
		push_error("Cannot save who was played with: " + error_string(FileAccess.get_open_error()))
		return
	paper.store_string(JSON.stringify({"me": me.to_text(), "renewal": renewal, "scores": scores}))


static func _read() -> FarBook:
	var book := FarBook.new()
	var data: Variant = PackFiles.parse(FileAccess.get_file_as_bytes(file)) if FileAccess.file_exists(file) else null
	if data is not Dictionary:
		return book
	if data.get("me") is String:
		book.me = FarName.from_text(data.me)
	if data.get("renewal") is String:
		book.renewal = data.renewal
	var kept: Variant = data.get("scores")
	if kept is Dictionary:
		for other: String in kept:
			var score: Variant = kept[other]
			if score is Array and score.size() == 2 and score[0] is float and score[1] is float:
				book.scores[other] = [maxi(int(score[0]), 0), maxi(int(score[1]), 0)]
	return book
