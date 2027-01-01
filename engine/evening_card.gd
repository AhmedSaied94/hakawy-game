class_name EveningCard
extends RefCounted
## Something that waits for the player between two nights: a move of the rival that wants an
## answer, what came of an answer from some evenings ago, or the rival giving up.

## Names it in the saved game. See [Street].
var key := ""
var title := ""
## [[who, words], ...]
var talk: Array = []
## Only a move has these.
var question := ""
var choices: Array = []
## The answer from back then that this came of.
var about := ""
## What it brings when it has no choices: money, fame, street.
var gain: Dictionary = {}


func is_move() -> bool:
	return not choices.is_empty()
