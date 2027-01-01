class_name EveningCard
extends RefCounted
## Something that waits for the player between two nights: a move of the rival that wants an
## answer, what came of an answer from some evenings ago, the rival giving up, or somebody who
## wants to book the café.

## Names it in the saved game. See [Street].
var key := ""
var title := ""
## [[who, words], ...]
var talk: Array = []
## Only a move and a booking have these.
var question := ""
var choices: Array = []
## The answer from back then that this came of.
var about := ""
## What it brings when it has no choices: money, fame, street.
var gain: Dictionary = {}


func is_move() -> bool:
	return not choices.is_empty() and not is_booking()


## Somebody wants the café for a party. See [Bookings].
func is_booking() -> bool:
	return key.get_slice(Street.BETWEEN, 0) == Bookings.PARTY


## Does it want one of several answers?
func is_question() -> bool:
	return not choices.is_empty()
