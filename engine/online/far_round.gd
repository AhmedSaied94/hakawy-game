class_name FarRound
extends RefCounted
## One round of domino between two phones, which see nothing of each other but letters.
##
## The phone of the host mixes the tiles. It sends the other one their own seven, and the seal of the
## whole heap: nobody can find another heap with the same seal. When the round is over the heap is
## opened, and the other phone plays the round once more to see that everything was right.
##
## In letters the host is 0 and the guest 1. In [member game] the one who holds the phone is 0. A turn
## is written like "265R": two drawn, and then the six-five to the right. "3-" is a pass.

const ENDS := "FLRUD"
const PASS := "-"
const TILES := 28
const SEAL := 64
const SALT := 16


## What the other one did.
class Turn:
	var drawn := 0
	## The tile, or NONE after which they passed.
	var tile := Domino.NONE
	var end := Domino.End.FIRST


var game: Domino
var is_host := false

## The turns of both so far, as they were written.
var _turns: PackedStringArray = []
## Only the host knows the heap before the round is over.
var _heap: Array[Vector2i] = []
var _salt := ""
var _seal := ""
## Who begins, and if it is the one with the highest double.
var _first := 0
var _opens := false
## The tiles the guest was given, in the order in which they come out of the heap.
var _given: Array[Vector2i] = []


## Deals on the phone of the host. [param starter] won the last round, or is -1.
static func host(american: bool, goal: int, score: PackedInt32Array, starter: int, tiles: Array[Vector2i] = []) -> FarRound:
	var round_here := FarRound.new()
	round_here.is_host = true
	round_here._heap = tiles if tiles else _mixed()
	round_here._salt = Crypto.new().generate_random_bytes(SALT).hex_encode()
	round_here._seal = _seal_of(round_here._heap, round_here._salt)
	round_here._opens = starter < 0
	round_here.game = Domino.deal_from(round_here._heap, 2, american, score, starter)
	round_here.game.goal = goal
	round_here._first = round_here.game.turn
	return round_here


## Takes the seat of the guest. [param starter] won the last round, or is -1: 0 is the guest. Returns
## null if the deal makes no sense.
static func guest(letter: Dictionary, american: bool, goal: int, score: PackedInt32Array, starter: int) -> FarRound:
	var hand := to_tiles(letter.get("hand"))
	var seal: Variant = letter.get("seal")
	var first: Variant = letter.get("first")
	if hand.size() != Domino.TILES_EACH or seal is not String or seal.length() != SEAL or letter.get("opens") is not bool:
		return null
	if first is not float or first not in [0.0, 1.0] or letter.opens != (starter < 0) or (starter >= 0 and int(first) != 1 - starter):
		return null
	var round_here := FarRound.new()
	round_here._seal = seal
	round_here._first = int(first)
	round_here._opens = letter.opens
	round_here._given = hand.duplicate()
	var tiles := hand.duplicate()
	while tiles.size() < TILES:
		tiles.append(Domino.NONE)
	round_here.game = Domino.deal_from(tiles, 2, american, score, 1 - round_here._first)
	round_here.game.goal = goal
	if round_here._opens and round_here.game.turn == 0:
		round_here.game.must = Domino.opener(hand)
	return round_here


## What the guest may know.
func deal() -> Dictionary:
	return {"hand": to_text(game.hands[1]), "first": _first, "opens": _opens, "seal": _seal}


## What everybody may know once the round is over.
func opened() -> Dictionary:
	return {"heap": to_text(_heap), "salt": _salt}


## Writes down a turn of the one who holds the phone. Call it after they drew and before they play.
func tell(drawn: int, move: Vector2i) -> String:
	var words := "%d-" % drawn
	if move != Domino.NONE:
		words = "%d%s%s" % [drawn, to_text([game.hands[0][move.x]]), ENDS[move.y]]
	_turns.append(words)
	if not is_host:
		return words
	# Nobody chooses what they draw, so the guest need not ask for it.
	var next := _after(move)
	var found: Array[Vector2i] = []
	if not next.is_over():
		found = _draw_until_it_fits(next)
	return words + "+" + to_text(found) if found else words


## Reads a turn of the other one. Returns null if they cannot have done that.
func hear(words: String) -> Turn:
	var parts := words.split("+")
	var turn := _read(parts[0])
	if turn == null or parts.size() > (1 if is_host else 2):
		return null
	if not (_can_be(turn) if is_host else _could_be(turn)):
		return null
	if parts.size() == 2:
		var found := to_tiles(parts[1])
		if found.is_empty() or found.any(_is_known) or turn.tile in found or not _uncover(found, turn.drawn):
			return null
		_given.append_array(found)
	_turns.append(parts[0])
	return turn


## If the round is over after this move of whoever's turn it is.
func is_last(move: Vector2i) -> bool:
	return _after(move).is_over()


## The same for a turn of the other one. Call it before they draw.
func is_last_turn(turn: Turn) -> bool:
	var next := game.copy()
	for i in turn.drawn:
		next.draw()
	if turn.tile == Domino.NONE:
		next.skip()
	else:
		next.hands[1][0] = turn.tile
		next.play(Vector2i(0, turn.end))
	return next.is_over()


## The move a turn of the other one comes to, or NONE for a pass. Call it after they drew.
func move_of(turn: Turn) -> Vector2i:
	if turn.tile == Domino.NONE:
		return Domino.NONE
	var hand := game.hands[1]
	var place := hand.find(turn.tile)
	if place < 0:
		place = hand.find(Domino.NONE)
		hand[place] = turn.tile
	return Vector2i(place, turn.end)


## The guest looks at the heap when the last turn was told, but before it is played. Returns false if
## anything was not as it should have been. What the host still holds can be seen from now on.
func open(letter: Dictionary) -> bool:
	var tiles := to_tiles(letter.get("heap"))
	var salt: Variant = letter.get("salt")
	if tiles.size() != TILES or salt is not String or _seal_of(tiles, salt) != _seal:
		return false
	var again := Domino.deal_from(tiles, 2, game.is_american, [0, 0], -1 if _opens else _first)
	if again.turn != _first:
		return false
	var taken := tiles.slice(Domino.TILES_EACH, Domino.TILES_EACH * 2)
	for i in _turns.size():
		if again.turn == 1:
			taken.append_array(_draw_until_it_fits(again.copy()))
		if i == _turns.size() - 1:
			_look_at(again)
		if not _play_again(again, _read(_turns[i])):
			return false
	return taken == _given.slice(0, taken.size())


static func to_text(tiles: Array) -> String:
	return "".join(tiles.map(func(tile: Vector2i) -> String: return "%d%d" % [tile.y, tile.x]))


## Different tiles out of a text, or none if it is not one.
static func to_tiles(text: Variant) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	if text is not String or text.length() % 2 or text.length() > TILES * 2:
		return tiles
	for i in range(0, text.length(), 2):
		var tile := Vector2i(_number(text[i + 1]), _number(text[i]))
		if tile.x < 0 or tile.y > Domino.HIGHEST or tile.x > tile.y or tile in tiles:
			return []
		tiles.append(tile)
	return tiles


static func _number(letter: String) -> int:
	return "0123456789".find(letter)


static func _mixed() -> Array[Vector2i]:
	var tiles := Domino.heap()
	Luck.shuffle(tiles, Luck.from_seed(Crypto.new().generate_random_bytes(8).decode_s64(0)))
	return tiles


static func _seal_of(tiles: Array[Vector2i], salt: String) -> String:
	return (salt + to_text(tiles)).sha256_text()


static func _read(words: String) -> Turn:
	var turn := Turn.new()
	var pass_or_tile := words.right(1) == PASS
	var number := words.left(-1 if pass_or_tile else -3)
	if number.is_empty() or number.length() > 2 or not number.is_valid_int() or int(number) < 0:
		return null
	turn.drawn = int(number)
	if pass_or_tile:
		return turn
	var tiles := to_tiles(words.right(3).left(2))
	var end := ENDS.find(words.right(1))
	if tiles.is_empty() or end < 0:
		return null
	turn.tile = tiles[0]
	turn.end = end as Domino.End
	return turn


## The round after a move of whoever's turn it is, on another table.
func _after(move: Vector2i) -> Domino:
	var next := game.copy()
	if move == Domino.NONE:
		next.skip()
	else:
		next.play(move)
	return next


static func _draw_until_it_fits(table: Domino) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	while table.moves().is_empty() and table.stock:
		found.append(table.draw())
	return found


## The host knows all the tiles.
func _can_be(turn: Turn) -> bool:
	return game.turn == 1 and _play_again(game.copy(), turn)


## The guest knows only where the own ones are, and what lies on the table.
func _could_be(turn: Turn) -> bool:
	if game.turn != 1 or turn.drawn > game.stock.size():
		return false
	if turn.tile == Domino.NONE:
		return turn.drawn == game.stock.size() and not game.line.is_empty()
	if _is_known(turn.tile):
		return false
	if game.line.is_empty():
		return turn.end == Domino.End.FIRST and turn.drawn == 0
	return game.ends().any(func(end: Vector2i) -> bool: return end.x == turn.end and (turn.tile.x == end.y or turn.tile.y == end.y))


## The one who holds the phone has this tile, or it lies on the table.
func _is_known(tile: Vector2i) -> bool:
	var seen: Array = game.hands[0] + game.line + game.up + game.down
	return tile in seen or Vector2i(tile.y, tile.x) in seen


## Plays a turn with tiles that are all known. Returns false if that is against the rules.
static func _play_again(table: Domino, turn: Turn) -> bool:
	if table.is_over() or _draw_until_it_fits(table).size() != turn.drawn:
		return false
	var moves := table.moves()
	if turn.tile == Domino.NONE:
		if moves.is_empty():
			table.skip()
			return true
		return false
	var move := Vector2i(table.hands[table.turn].find(turn.tile), turn.end)
	if move not in moves:
		return false
	table.play(move)
	return true


## The tiles the guest will draw next are known now. The other one takes [param before] first.
func _uncover(found: Array[Vector2i], before: int) -> bool:
	var top := game.stock.size() - 1 - before
	if found.size() > top + 1:
		return false
	for i in found.size():
		game.stock[top - i] = found[i]
	return true


## Everything is known now.
func _look_at(table: Domino) -> void:
	game.hands[1] = table.hands[0].duplicate()
	game.stock = table.stock.duplicate()
