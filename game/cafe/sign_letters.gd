class_name SignLetters
extends Label3D
## The name of a café, painted on its sign. A long name gets smaller letters.

const FONT := preload("res://fonts/Rakkas-Regular.woff2")
const LETTERS := 96
const LETTER_SIZE := 0.0052
## What the café is called until the player gives it a name.
const NAME := "حكاوي القهاوي"


## [param width] is the room on the sign, in metres.
func _init(words: String, width: float, ink := Color("f2cf7a"), edge := Color("3a100c")) -> void:
	text = words
	font = FONT
	font_size = LETTERS
	outline_size = 14
	var length := FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, -1, LETTERS).x
	pixel_size = minf(LETTER_SIZE, width / maxf(length, 1.0))
	modulate = ink
	outline_modulate = edge


## The sign over the player's café.
static func ours(width: float) -> SignLetters:
	return SignLetters.new(Progress.cafe_name if Progress.cafe_name else NAME, width)
