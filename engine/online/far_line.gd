class_name FarLine
extends Node
## The line between two phones at a table. Each one has a letter that only it writes: see [FarLetter].

## The letter of the other one has changed.
signal heard

## The phone of the host mixes the tiles and deals.
var is_host := false
var kind := 0
var me := FarName.new()
var other := FarName.new()
## Who the other one is, so that the score between the two can be kept.
var other_id := ""
var mine := FarLetter.new()
var theirs := FarLetter.new()
## Matches that were played to their end on this line.
var matches := 0


## The own letter has changed.
func send() -> void:
	pass


## Asks for another match. See [method is_agreed].
func want_more() -> void:
	mine.wants = matches + 1
	send()


## Both want to play another match.
func is_agreed() -> bool:
	var is_gone := mine.left != FarLetter.Left.NO or theirs.left != FarLetter.Left.NO
	return not is_gone and mini(mine.wants, theirs.wants) > matches


## Leaves the table.
func stand_up() -> void:
	if mine.left == FarLetter.Left.NO:
		mine.left = FarLetter.Left.STOOD_UP
		send()


## Seconds since anything came through at all. It is the own phone that has no internet then.
func silence() -> float:
	return 0.0


## Goes away for good.
func leave() -> void:
	stand_up()
	queue_free()


func _take(text: String) -> void:
	var letter := FarLetter.from_text(text)
	if letter:
		theirs = letter
		heard.emit()
