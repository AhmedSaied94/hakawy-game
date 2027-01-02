class_name FarLetter
extends RefCounted
## Everything one phone tells the other at a table. There is only one letter from each: whatever
## happens is added to it, and it is sent again as a whole. So nothing is lost when one goes missing.

enum Left { NO, STOOD_UP, TIRED_OF_WAITING }

## Nobody needs more than this.
const LONGEST := 6000
const MOST_TURNS := 60
const LONGEST_TURN := 40
const LARGEST := 1 << 20

## Rounds are counted from 1, through all the matches at this table.
var number := 0
## What the host deals, see [method FarRound.deal].
var deal := {}
## The own turns of this round.
var turns: PackedStringArray = []
## The heap, when the round is over, see [method FarRound.opened].
var opened := {}
## The last round that was seen to its end here.
var done := 0
## How many matches this one wants to play.
var wants := 1
## How often something was said, and which of the lines it was last.
var said := 0
var line := 0
var left := Left.NO


## A new round begins.
func begin(round_number: int, what_is_dealt := {}) -> void:
	number = round_number
	deal = what_is_dealt
	turns = []
	opened = {}


func to_text() -> String:
	return JSON.stringify({"number": number, "deal": deal, "turns": turns, "opened": opened, "done": done, "wants": wants,
		"said": said, "line": line, "left": left})


## Returns null if this is not a letter.
static func from_text(text: String) -> FarLetter:
	if text.is_empty() or text.length() > LONGEST:
		return null
	var data: Variant = PackFiles.parse(text.to_utf8_buffer())
	if data is not Dictionary:
		return null
	var letter := FarLetter.new()
	for name: String in ["number", "done", "wants", "said", "line"]:
		letter.set(name, _count(data.get(name)))
	letter.left = mini(_count(data.get("left")), Left.size() - 1) as Left
	for name: String in ["deal", "opened"]:
		if data.get(name) is Dictionary:
			letter.set(name, data[name])
	var told: Variant = data.get("turns")
	if told is not Array or told.size() > MOST_TURNS:
		return null
	for turn: Variant in told:
		if turn is not String or turn.length() > LONGEST_TURN:
			return null
		letter.turns.append(turn)
	return letter


static func _count(value: Variant) -> int:
	return int(clampf(value, 0, LARGEST)) if value is float else 0
