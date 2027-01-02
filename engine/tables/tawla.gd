class_name Tawla
extends RefCounted
## A game of tawla and the score of the match. Nothing is shown here.
##
## Each player counts the points in their own direction: everybody starts far away, at 24, and goes
## home to 1. Point p of one player is point 25 - p of the other. 25 is where a piece waits that was
## hit, and 0 is off the board. A move is a Vector2i: the point a piece leaves, and the die it uses.

## Ordinary: a lone piece is hit and starts again. Locked: it is held down instead. Thirty-one: one
## piece is enough to keep a point.
enum Kind { ORDINARY, LOCKED, THIRTY_ONE }

const PIECES := 15
const OFF := 0
const BAR := 25
const FAR := 24
const HALF := 12
const HOME := 6
const TARGET := 3
const TARGET_OF_31 := 31
## More than one move apart in the same throw never needs more than these.
const DICE_OF_A_DOUBLE := 4
const NONE := Vector2i(-1, -1)
## Nobody holds a mother in a way that ends the round.
const NOT_YET := -2


## How a game ended.
class Outcome:
	## 0, 1, or -1 if nobody won.
	var winner := -1
	var points := 0
	## The other one did not get a single piece off.
	var is_mars := false
	## It was decided by holding down the last piece at its start.
	var is_by_mother := false


var kind := Kind.ORDINARY
## For both players how many pieces are on each point, from [constant OFF] to [constant BAR].
var pieces: Array[PackedInt32Array] = []
## For both players, 1 where a lone piece is held down.
var held: Array[PackedByteArray] = []
var turn := 0
## The dice that were not used yet.
var dice: PackedInt32Array = []
var score: PackedInt32Array = [0, 0]
## Empty while the game goes on.
var outcome: Outcome


static func set_up(how: Kind, points: PackedInt32Array = [0, 0], starter := 0) -> Tawla:
	var game := Tawla.new()
	game.kind = how
	game.score = points.duplicate()
	game.turn = starter
	for player in 2:
		var start: PackedInt32Array = []
		start.resize(BAR + 1)
		if how == Kind.ORDINARY:
			start[FAR] = 2
			start[13] = 5
			start[8] = 3
			start[6] = 5
		else:
			start[FAR] = PIECES
		game.pieces.append(start)
		var free: PackedByteArray = []
		free.resize(BAR + 1)
		game.held.append(free)
	return game


## The same point, as the other player counts it.
static func across(point: int) -> int:
	return BAR - point


func target() -> int:
	return TARGET_OF_31 if kind == Kind.THIRTY_ONE else TARGET


func throw_dice(luck: RandomNumberGenerator) -> Vector2i:
	var thrown := Vector2i(Luck.die(luck), Luck.die(luck))
	use_dice(thrown)
	return thrown


func use_dice(thrown: Vector2i) -> void:
	dice = [maxi(thrown.x, thrown.y), mini(thrown.x, thrown.y)]
	if thrown.x == thrown.y:
		dice.resize(DICE_OF_A_DOUBLE)
		dice.fill(thrown.x)


## Where a move ends.
static func goal(move: Vector2i) -> int:
	return maxi(OFF, move.x - move.y)


## May a piece of [param player] come down on [param point]?
func is_free(player: int, point: int) -> bool:
	var others := pieces[1 - player][across(point)]
	match kind:
		Kind.THIRTY_ONE:
			return others == 0
		Kind.LOCKED:
			if held[player][point]:
				return false
			return others <= 1 or held[1 - player][across(point)] == 1
		_:
			return others <= 1


## Every piece is in the last quarter, so they may leave the board.
func is_home(player: int) -> bool:
	for point in range(HOME + 1, BAR + 1):
		if pieces[player][point]:
			return false
	return true


## Everything one die allows, without a thought for the other one.
func steps(die: int, player := turn) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if pieces[player][BAR]:
		if is_free(player, BAR - die):
			found.append(Vector2i(BAR, die))
		return found
	var may_leave := is_home(player)
	var must_wait := _waits_for_runner(player)
	var is_highest := true
	for point in range(FAR, 0, -1):
		if pieces[player][point] == 0:
			continue
		if not held[player][point] and not (must_wait and point == FAR):
			if point > die:
				if is_free(player, point - die):
					found.append(Vector2i(point, die))
			elif may_leave and (point == die or is_highest):
				found.append(Vector2i(point, die))
		is_highest = false
	return found


## What the rules allow now: as many dice as possible must be used, and the higher one if it can only
## be one of them. A move that ends the round is always allowed.
func moves() -> Array[Vector2i]:
	var known := {}
	var most := _depth(known)
	var found: Array[Vector2i] = []
	var last: Array[Vector2i] = []
	if most == 0:
		return found
	for die in _different_dice():
		for move in steps(die):
			var after := copy()
			after._go(move)
			if after._is_round_over():
				last.append(move)
			elif 1 + after._depth(known) >= most:
				found.append(move)
	if most == 1 and dice.size() == 2 and dice[0] != dice[1] and found:
		var highest: int = found.map(func(move: Vector2i) -> int: return move.y).max()
		found = found.filter(func(move: Vector2i) -> bool: return move.y == highest)
	return found + last


## Moves a piece of the player whose turn it is. Returns whether it came down on a lone piece.
func play(move: Vector2i) -> bool:
	var has_met := _go(move)
	_check_end()
	return has_met


func end_turn() -> void:
	dice = []
	turn = 1 - turn


func is_over() -> bool:
	return outcome != null


## Somebody stands up in the middle of a game, so the other one wins it. Nobody gets away that way from
## a mars that is near, or from a mother that is held.
func give_up(player: int) -> void:
	var other := 1 - player
	var left := PIECES - pieces[player][OFF]
	if kind == Kind.THIRTY_ONE:
		_end(other, left, false)
		return
	var is_mother_held := held[player][FAR] and not held[other][FAR]
	var is_mars := is_mother_held or left == PIECES and is_home(other)
	_end(other, 2 if is_mars else 1, is_mars)


func match_winner() -> int:
	return score.find(maxi(score[0], score[1])) if maxi(score[0], score[1]) >= target() else -1


func copy() -> Tawla:
	var other := Tawla.new()
	other.kind = kind
	for player in 2:
		other.pieces.append(pieces[player].duplicate())
		other.held.append(held[player].duplicate())
	other.turn = turn
	other.dice = dice.duplicate()
	other.score = score.duplicate()
	return other


## The same position always has the same key.
func key() -> int:
	return hash([pieces, held, dice])


## In thirty-one the first piece must be past the middle before the next one may start.
func _waits_for_runner(player: int) -> bool:
	if kind != Kind.THIRTY_ONE or pieces[player][FAR] == PIECES:
		return false
	for point in HALF + 1:
		if pieces[player][point]:
			return false
	return true


func _different_dice() -> PackedInt32Array:
	return dice.slice(0, 1) if dice.size() != 2 or dice[0] == dice[1] else dice


## How many of the dice can still be used. [param known] remembers positions seen before.
func _depth(known: Dictionary) -> int:
	if dice.is_empty() or pieces[turn][OFF] == PIECES:
		return 0
	var here := key()
	if known.has(here):
		return known[here]
	var most := 0
	for die in _different_dice():
		for move in steps(die):
			var after := copy()
			after._go(move)
			most = maxi(most, 1 + after._depth(known))
			if most == dice.size():
				known[here] = most
				return most
	known[here] = most
	return most


func _go(move: Vector2i) -> bool:
	var other := 1 - turn
	var to := goal(move)
	pieces[turn][move.x] -= 1
	if move.x < BAR and pieces[turn][move.x] == 0:
		held[other][across(move.x)] = 0
	var has_met := false
	if to != OFF and pieces[other][across(to)] == 1 and not held[other][across(to)]:
		has_met = true
		if kind == Kind.ORDINARY:
			pieces[other][across(to)] = 0
			pieces[other][BAR] += 1
		else:
			held[other][across(to)] = 1
	pieces[turn][to] += 1
	dice.remove_at(dice.find(move.y))
	return has_met


func _check_end() -> void:
	var holder := _holder_of_mother()
	if holder != NOT_YET:
		_end(holder, 0 if holder < 0 else 2, holder >= 0)
		outcome.is_by_mother = true
		return
	if pieces[turn][OFF] < PIECES:
		return
	var left_by_other := PIECES - pieces[1 - turn][OFF]
	var is_mars := kind != Kind.THIRTY_ONE and left_by_other == PIECES
	_end(turn, left_by_other if kind == Kind.THIRTY_ONE else 2 if is_mars else 1, is_mars)


func _is_round_over() -> bool:
	return pieces[turn][OFF] == PIECES or _holder_of_mother() != NOT_YET


## The last piece somebody left at the start is called the mother. Whoever holds it down while their own
## start is empty has won. If both mothers are held, nobody has, and this is -1.
func _holder_of_mother() -> int:
	if kind != Kind.LOCKED:
		return NOT_YET
	if held[0][FAR] and held[1][FAR]:
		return -1
	for loser in 2:
		if held[loser][FAR] and pieces[1 - loser][FAR] == 0:
			return 1 - loser
	return NOT_YET


func _end(winner: int, points: int, is_mars: bool) -> void:
	outcome = Outcome.new()
	outcome.winner = winner
	outcome.points = points
	outcome.is_mars = is_mars
	if winner >= 0:
		score[winner] += points
