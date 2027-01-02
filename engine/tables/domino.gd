class_name Domino
extends RefCounted
## A round of domino and the score of the match. Nothing is shown here.
##
## A tile is a Vector2i of its two numbers. A move is one too: the number of the tile in the hand,
## and the [enum End] it goes to. Of four players, those across from each other belong together:
## 0 and 2 play against 1 and 3.

enum End { FIRST, LEFT, RIGHT, UP, DOWN }

const TARGET := 101
const HIGHEST := 6
const TILES_EACH := 7
const NONE := Vector2i(-1, -1)
## In the American game the open ends count when they make a multiple of this.
const FIVE := 5


## How a round ended.
class Outcome:
	## The player who won, or -1 if nobody did.
	var winner := -1
	## Nobody could go on.
	var is_blocked := false
	var points := 0


var is_american := false
## Whoever has this many points wins the match.
var goal := TARGET
## The tiles of every player. 0 is the one who holds the phone.
var hands: Array[Array] = []
var stock: Array[Vector2i] = []
## What lies on the table from left to right. The second number of a tile touches the first one of
## the next.
var line: Array[Vector2i] = []
## The first double of an American round is open on all four sides. This is its place in the line.
var spinner := -1
## What grows out of the spinner. The first number of a tile is nearer to it.
var up: Array[Vector2i] = []
var down: Array[Vector2i] = []
var turn := 0
## The tile that has to open the match, or NONE.
var must := NONE
var score: PackedInt32Array = [0, 0]
## For every player the numbers they had to pass on. Everybody at the table saw that.
var lacks: Array[Array] = []
## Empty while the round goes on.
var outcome: Outcome

var _passes := 0
## The score when the tiles were dealt.
var _score_before: PackedInt32Array = [0, 0]


## All the tiles there are, in order.
static func heap() -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for high in HIGHEST + 1:
		for low in high + 1:
			tiles.append(Vector2i(low, high))
	return tiles


## Mixes the tiles and deals a round. Whoever won the last one begins as [param starter]. Nobody did
## yet if that is -1.
static func deal(players: int, american: bool, luck: RandomNumberGenerator, points: PackedInt32Array = [0, 0], starter := -1) -> Domino:
	var tiles := heap()
	Luck.shuffle(tiles, luck)
	return deal_from(tiles, players, american, points, starter)


## The same with tiles that are mixed already. The first seven are those of the first player, and the
## last one of all is the first to be drawn.
static func deal_from(tiles: Array[Vector2i], players: int, american: bool, points: PackedInt32Array = [0, 0], starter := -1) -> Domino:
	var game := Domino.new()
	game.is_american = american
	game.score = points.duplicate()
	game._score_before = points.duplicate()
	for player in players:
		game.hands.append(tiles.slice(player * TILES_EACH, (player + 1) * TILES_EACH))
		game.lacks.append([])
	game.stock = tiles.slice(players * TILES_EACH)
	game.turn = starter if starter >= 0 else game._find_first()
	return game


static func team(player: int) -> int:
	return player % 2


static func pips(tiles: Array) -> int:
	return tiles.reduce(func(sum: int, tile: Vector2i) -> int: return sum + tile.x + tile.y, 0)


static func is_double(tile: Vector2i) -> bool:
	return tile.x == tile.y


## The open ends, each as its [enum End] and its number.
func ends() -> Array[Vector2i]:
	if line.is_empty():
		return []
	var open: Array[Vector2i] = [Vector2i(End.LEFT, line[0].x), Vector2i(End.RIGHT, line[-1].y)]
	# The spinner opens up and down once something lies on both of its sides.
	if is_american and spinner > 0 and spinner < line.size() - 1:
		open.append(Vector2i(End.UP, up[-1].y if up else line[spinner].x))
		open.append(Vector2i(End.DOWN, down[-1].y if down else line[spinner].x))
	return open


func moves(player := turn) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var open := ends()
	for i in hands[player].size():
		var tile: Vector2i = hands[player][i]
		if line.is_empty():
			if must == NONE or must == tile:
				found.append(Vector2i(i, End.FIRST))
			continue
		for end in open:
			if tile.x == end.y or tile.y == end.y:
				found.append(Vector2i(i, end.x))
	return found


## What the open ends of an American round make together. A double counts with both halves.
func open_sum() -> int:
	if line.is_empty():
		return 0
	if line.size() == 1:
		return line[0].x + line[0].y
	var sum := _worth(line[0], line[0].x) + _worth(line[-1], line[-1].y)
	for arm: Array[Vector2i] in [up, down]:
		if arm:
			sum += _worth(arm[-1], arm[-1].y)
	return sum


## Puts a tile down. Returns the points this brings at once.
func play(move: Vector2i) -> int:
	var player := turn
	var tile: Vector2i = hands[player].pop_at(move.x)
	must = NONE
	_passes = 0
	_put(tile, move.y)
	var gain := 0
	if is_american and open_sum() % FIVE == 0:
		gain = open_sum()
		score[team(player)] += gain
	if hands[player].is_empty():
		_end(player, false)
	elif is_closed():
		_end_blocked()
	else:
		turn = (player + 1) % hands.size()
	return gain


## All seven tiles of every open number lie on the table, so nothing can ever follow. Everybody sees
## that: nobody draws any more. While the double of the number is still missing it is not closed.
func is_closed() -> bool:
	var lying := line + up + down
	return ends().all(func(end: Vector2i) -> bool:
		return lying.filter(func(tile: Vector2i) -> bool: return tile.x == end.y or tile.y == end.y).size() > HIGHEST)


## Takes a tile from the stock.
func draw() -> Vector2i:
	var tile: Vector2i = stock.pop_back()
	hands[turn].append(tile)
	return tile


## The player has nothing that fits, and there is nothing left to draw.
func skip() -> void:
	for end in ends():
		if end.y not in lacks[turn]:
			lacks[turn].append(end.y)
	_passes += 1
	turn = (turn + 1) % hands.size()
	if _passes >= hands.size():
		_end_blocked()


## Nobody can go on. Whoever holds the least has won, unless somebody of the others holds as little.
func _end_blocked() -> void:
	var left := hands.map(pips)
	var lowest: int = left.min()
	var winner := left.find(lowest)
	for player in left.size():
		if left[player] == lowest and team(player) != team(winner):
			_end(-1, true)
			return
	_end(winner, true)


func is_over() -> bool:
	return outcome != null


## Somebody stands up in the middle of a round, so the others win it. What the round brought the player
## before is gone: nobody wins a match by leaving.
func give_up(player: int) -> void:
	score[team(player)] = _score_before[team(player)]
	_end((player + 1) % hands.size(), false)


## The team that won the whole match, or -1.
func match_winner() -> int:
	if maxi(score[0], score[1]) < goal or score[0] == score[1]:
		return -1
	return 0 if score[0] > score[1] else 1


## Another table with the same tiles, to try something on.
func copy() -> Domino:
	var other := Domino.new()
	other.is_american = is_american
	other.goal = goal
	for player in hands.size():
		other.hands.append(hands[player].duplicate())
		other.lacks.append(lacks[player].duplicate())
	other.stock = stock.duplicate()
	other.line = line.duplicate()
	other.spinner = spinner
	other.up = up.duplicate()
	other.down = down.duplicate()
	other.turn = turn
	other.must = must
	other.score = score.duplicate()
	other._passes = _passes
	other._score_before = _score_before.duplicate()
	return other


## The highest double opens a match, or the heaviest tile if nobody has a double.
func _find_first() -> int:
	var openers := hands.map(opener)
	var worth := openers.map(_opening_worth)
	var starter := worth.find(worth.max())
	must = openers[starter]
	return starter


## The tile of a hand that would open a match.
static func opener(hand: Array) -> Vector2i:
	return hand.reduce(func(best: Vector2i, tile: Vector2i) -> Vector2i:
		return tile if _opening_worth(tile) > _opening_worth(best) else best)


static func _opening_worth(tile: Vector2i) -> int:
	return tile.x + tile.y + (100 if is_double(tile) else 0)


func _put(tile: Vector2i, end: int) -> void:
	match end:
		End.FIRST, End.RIGHT:
			line.append(tile if line.is_empty() else _turned(tile, line[-1].y))
			if spinner < 0 and is_double(tile):
				spinner = line.size() - 1
		End.LEFT:
			var tile_here := _turned(tile, line[0].x)
			line.push_front(Vector2i(tile_here.y, tile_here.x))
			if spinner >= 0:
				spinner += 1
			elif is_double(tile):
				spinner = 0
		_:
			var arm := up if end == End.UP else down
			arm.append(_turned(tile, arm[-1].y if arm else line[spinner].x))


## The tile with [param number] first.
static func _turned(tile: Vector2i, number: int) -> Vector2i:
	return tile if tile.x == number else Vector2i(tile.y, tile.x)


static func _worth(tile: Vector2i, number: int) -> int:
	return number * 2 if is_double(tile) else number


func _end(winner: int, is_blocked: bool) -> void:
	outcome = Outcome.new()
	outcome.winner = winner
	outcome.is_blocked = is_blocked
	if winner < 0:
		return
	for player in hands.size():
		if team(player) != team(winner):
			outcome.points += pips(hands[player])
	if is_american:
		outcome.points = roundi(outcome.points / float(FIVE)) * FIVE
	score[team(winner)] += outcome.points
