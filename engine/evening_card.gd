class_name EveningCard
extends RefCounted
## Something that waits for the player between two nights: a move of the rival that wants an
## answer, what came of an answer from some evenings ago, the rival giving up, somebody who
## wants to book the café, or something about the books.

## Names it in the saved game. See [Street].
var key := ""
var title := ""
## [[who, words], ...]
var talk: Array = []
## What the player has to know after that, if nobody says it.
var told := ""
## Only a move and a booking have these.
var question := ""
var choices: Array = []
## The answer from back then that this came of.
var about := ""
## What it brings when it has no choices: money, fame, street.
var gain: Dictionary = {}


func is_move() -> bool:
	return kind() == Street.MOVE and is_question()


## Somebody wants the café for a party. See [Bookings].
func is_booking() -> bool:
	return kind() == Bookings.PARTY


## Something about the books: see [member Accounts.CARDS].
func is_of_accounts() -> bool:
	return kind() in Accounts.CARDS


func is_chapter() -> bool:
	return kind() == Accounts.CHAPTER


## The chapter of the books, the party or the move: whatever comes after the kind of the card.
func about_what() -> String:
	return key.get_slice(Street.BETWEEN, 1)


## Does it want one of several answers?
func is_question() -> bool:
	return not choices.is_empty()


## What this is about: one of the words above, or of [Accounts].
func kind() -> String:
	return key.get_slice(Street.BETWEEN, 0)
