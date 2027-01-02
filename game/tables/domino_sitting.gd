class_name DominoSitting
extends Sitting
## A match of domino: the player against one other, or two against two.

const End := Domino.End
const KINDS: PackedStringArray = ["دومينو بلدي", "دومينو أمريكاني"]
const AMERICAN := 1
const ALONE: PackedStringArray = ["miser"]
## On the right, across and on the left, in the order of their turns.
const FOUR: PackedStringArray = ["miser", "waiter", "coal"]
const CHAIN_ZOOM := 1.2
const CHAIN_AT := Vector3(0, 0, -0.07)
## The player's own tiles lean towards them.
const HAND_AT := Vector3(0, 0.05, 0.565)
const LEAN := 0.5
const PICKED := Vector3(0, 0.03, -0.05)
## With more tiles than this they get smaller.
const MANY := 7
const WIDEST := 0.93
const TOUCH := 64.0
const TOUCH_MANY := 48.0
const STOCK_AT := Vector3(0.53, 0, -0.4)
const IN_STOCK := 7
const TEA_AT := Vector3(-0.53, 0, -0.3)
const SIDE := 0.585
const GAP := 1.12
const STANDING := PI / 2.0

var game: Domino

var _layout: ChainLayout
var _chain := Node3D.new()
var _mine: Array[MeshInstance3D] = []
var _theirs: Array[Array] = []
var _pile: Array[MeshInstance3D] = []
var _ghosts: Dictionary[Node3D, int] = {}
var _picked := -1
## The move the player has decided on.
var _choice := Domino.NONE
var _is_my_turn := false


func others() -> PackedStringArray:
	return ALONE if seats == 2 else PackedStringArray([FOUR[1], FOUR[0], FOUR[2]])


func talker() -> String:
	return FOUR[0]


func title() -> String:
	return KINDS[kind]


func target() -> int:
	return Domino.TARGET


func help() -> PackedStringArray:
	if kind == AMERICAN:
		return ["كل واحد 7 حتت، وأول دور ينزل أكبر دوبل.", "اجمع أطراف اللعب. لو المجموع 5 أو 10 أو 15 أو 20، تاخد النقط دي على طول.",
			"أول دوبل بيفتح من الأربع ناحيات، بعد ما يتلعب على يمينه وشماله.", "اللي يخلّص الأول ياخد اللي في إيد التاني، مقرّب لأقرب خمسة.",
			"العشرة من %d." % target()]
	return ["كل واحد 7 حتت، وأول دور ينزل أكبر دوبل. بعد كده اللي كسب يبدأ.",
		"مفيش معاك؟ اسحب من السوق لحد ما تلاقي. ولو السوق خلص، الدور يعدّي.",
		"اللي يخلّص الأول ياخد نقط كل اللي في إيد الخصم.", "لو اللعب قفل، صاحب أقل نقط هو اللي يكسب.",
		"لو أربعة، زيكا شريكك وقاعد قصادك. العشرة من %d." % target()]


func table_game() -> RefCounted:
	return game


func state() -> Dictionary:
	return {"kind": kind, "seats": seats, "mine": game.score[0], "theirs": game.score[1],
		"starter": game.outcome.winner if game.outcome else -1, "carried": 0}


func play() -> void:
	view.touched.connect(_touch)
	_bring_tea()
	_chain.position = CHAIN_AT
	view.table.add_child(_chain)
	var score: PackedInt32Array = [kept.get("mine", 0), kept.get("theirs", 0)]
	var starter: int = mini(kept.starter, seats - 1) if kept else -1
	while true:
		game = await _next_round(score, starter)
		scored.emit(score[0], score[1])
		await _deal()
		while game.outcome == null:
			if game.turn == 0:
				await _play_mine()
			else:
				await _play_theirs()
		_tell_outcome(game.match_winner())
		await _show_end()
		if game.match_winner() >= 0:
			finished.emit(game.match_winner() == 0)
			return
		score = game.score
		starter = game.outcome.winner
		await _ask_for_next("الدور اللي بعده")
		_clear()


func _bring_tea() -> void:
	if seats == 2:
		view.add(GamePieces.tea(), _lies(TEA_AT, 0.0, 1.15))


## Somebody mixes the tiles. [param starter] won the last round, or is -1.
func _next_round(score: PackedInt32Array, starter: int) -> Domino:
	return Domino.deal(seats, kind == AMERICAN, luck, score, starter)


func _deal() -> void:
	_layout = ChainLayout.new()
	_chain.scale = Vector3.ONE * CHAIN_ZOOM
	_theirs.clear()
	for player in range(1, seats):
		_theirs.append([])
	for i in Domino.TILES_EACH:
		for player in seats:
			_add_to_hand(player, i)
		_arrange()
		Sounds.play("clink", -6.0)
		await _wait(0.09)
	_show_stock()
	await _wait(0.3)


## Gives a player the tile that is at [param place] in their hand.
func _add_to_hand(player: int, place: int) -> void:
	var start := _lies(STOCK_AT + Vector3.UP * 0.03, PI / 2.0)
	if player == 0:
		_mine.append(view.add(view.pieces.tile(game.hands[0][place]), start))
		_mine[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		_theirs[player - 1].append(view.add(view.pieces.hidden_tile(), start))


## Everything that is in somebody's hand slides to its place.
func _arrange() -> void:
	for i in _mine.size():
		view.move(_mine[i], _my_place(i), TableView.MOVE * pace)
	for player in range(1, seats):
		var tiles: Array = _theirs[player - 1]
		for i in tiles.size():
			view.move(tiles[i], _their_place(player, i, tiles.size()), TableView.MOVE * pace)


func _my_place(i: int) -> Transform3D:
	var count := _mine.size()
	var is_many := count > MANY
	var gap := minf(0.094 if is_many else 0.121, WIDEST / count)
	var zoom := minf(1.95, gap / (GamePieces.TILE * 1.1))
	var at := HAND_AT + Vector3((i - (count - 1) / 2.0) * gap, 0, 0)
	if i == _picked:
		at += PICKED
	return _leans(at, LEAN, 0.0, zoom)


## Their tiles stand on edge, with the dark back to the player.
func _their_place(player: int, i: int, count: int) -> Transform3D:
	var step := (i - (count - 1) / 2.0) * GamePieces.TILE * minf(GAP, 10.0 / count)
	var high := GamePieces.TILE * 0.985
	if seats == 2 or player == 2:
		return _leans(Vector3(step, high, -0.46), STANDING)
	var side := 1.0 if player == 1 else -1.0
	return _leans(Vector3(side * SIDE, high, -0.1 + step), STANDING, -side * PI / 2.0, 0.95)


func _show_stock() -> void:
	var wanted := mini(game.stock.size(), IN_STOCK)
	while _pile.size() > wanted:
		_pile.pop_back().queue_free()
	while _pile.size() < wanted:
		var i := _pile.size()
		@warning_ignore("integer_division")
		var at := STOCK_AT + Vector3((i % 2) * 0.012, i % 4 * GamePieces.THICK, i / 4 * 0.06)
		_pile.append(view.add(view.pieces.hidden_tile(), _lies(at, PI / 2.0 + (i % 3 - 1) * 0.06, 0.9)))
	noted.emit("في السوق %d" % game.stock.size() if seats == 2 else "")


func _play_mine() -> void:
	var moves := game.moves()
	while moves.is_empty():
		if game.stock.is_empty() or seats == 4:
			await _pass_on("مفيش معاك، الدور عدّى")
			return
		hinted.emit("مفيش معاك. اسحب من السوق")
		await _let_draw()
		moves = game.moves()
	_show_playable(moves)
	hinted.emit(_what_to_do())
	_choice = Domino.NONE
	_is_my_turn = true
	_set_keys([TableKey.new("رتّب إيدي", _sort)])
	if pace <= 0.0:
		_choice = DominoMind.choose(game, 0, luck)
	while _choice == Domino.NONE:
		await _ticked
	_is_my_turn = false
	_set_keys([])
	_drop_ghosts()
	_picked = -1
	for tile in _mine:
		_shade_out(tile, false)
	var tile := _mine[_choice.x]
	_mine.remove_at(_choice.x)
	await _put_down(tile, _choice)


func _what_to_do() -> String:
	if game.line.is_empty():
		return "انزل بالحتة المنوّرة" if game.must != Domino.NONE else "ابدأ إنت بأي حتة"
	if kind == AMERICAN:
		return "الأطراف %d. خلّيها 5 أو 10 أو 15 تكسب" % game.open_sum()
	var ends := game.ends()
	return "دورك. الأطراف %d و%d" % [ends[0].y, ends[1].y]


func _show_playable(moves: Array[Vector2i]) -> void:
	for i in _mine.size():
		_shade_out(_mine[i], not moves.any(func(move: Vector2i) -> bool: return move.x == i))


## Waits until the player takes one from the stock.
func _let_draw() -> void:
	var has_drawn := [pace <= 0.0]
	var draw := func() -> void: has_drawn[0] = true
	_set_keys([TableKey.new("اسحب من السوق", draw, true)])
	while not has_drawn[0]:
		await _ticked
	_set_keys([])
	await _draw_one()


func _draw_one() -> void:
	game.draw()
	_add_to_hand(game.turn, game.hands[game.turn].size() - 1)
	_arrange()
	_show_stock()
	Sounds.play("clink", -3.0)
	await _wait(0.4)


func _pass_on(words: String) -> void:
	hinted.emit(words)
	await _wait(1.1)
	game.skip()


func _sort() -> void:
	var order := range(_mine.size())
	var hand := game.hands[0]
	order.sort_custom(func(a: int, b: int) -> bool: return Domino.pips([hand[a]]) > Domino.pips([hand[b]]))
	var tiles := _mine.duplicate()
	var sorted := order.map(func(i: int) -> Vector2i: return hand[i])
	for i in order.size():
		_mine[i] = tiles[order[i]]
		hand[i] = sorted[i]
	_pick(-1)
	_arrange()


func _touch(at: Vector2) -> void:
	if not _is_my_turn:
		return
	var ghost := view.nearest(_ghosts.keys(), at, TOUCH)
	var tile := view.nearest(_mine, at, TOUCH if _mine.size() <= MANY else TOUCH_MANY)
	if ghost and tile == null:
		_choice = Vector2i(_picked, _ghosts[ghost])
		return
	var place := _mine.find(tile)
	var fitting := game.moves().filter(func(move: Vector2i) -> bool: return move.x == place)
	if fitting.is_empty():
		if tile:
			hinted.emit("دي مش راكبة على حد")
		return
	if place != _picked:
		_pick(place, fitting)
	elif fitting.size() == 1:
		_choice = fitting[0]


## Lifts a tile and shows where it could go.
func _pick(place: int, fitting := []) -> void:
	_drop_ghosts()
	_picked = place
	_arrange()
	if place < 0:
		return
	Sounds.play("tap")
	for move: Vector2i in fitting:
		var end := _end_of(move)
		var spot := _layout.find(Domino.is_double(game.hands[0][place]), end)
		var mesh := Shapes.new().box(_light, Vector3(GamePieces.TILE * 1.02, 0.006, GamePieces.TILE * 2.02), Vector3(0, 0.004, 0)).build()
		var ghost := MeshInstance3D.new()
		ghost.mesh = mesh
		ghost.transform = _on_chain(spot)
		_chain.add_child(ghost)
		_ghosts[ghost] = move.y
	hinted.emit("دوس عليها تاني تنزل" if fitting.size() == 1 else "تركب هنا وهنا. دوس على المنوّر")


func _drop_ghosts() -> void:
	for ghost: Node3D in _ghosts:
		ghost.queue_free()
	_ghosts.clear()


func _end_of(move: Vector2i) -> End:
	return End.FIRST if game.line.is_empty() else move.y as End


static func _on_chain(spot: ChainLayout.Spot) -> Transform3D:
	var at := Vector3(spot.at.x, 0, spot.at.y) * GamePieces.TILE
	return _lies(at, atan2(spot.way.x, spot.way.y))


func _play_theirs() -> void:
	var player := game.turn
	var name := Content.person_name(FOUR[player - 1])
	hinted.emit("%s بيفكّر" % name)
	while game.moves().is_empty():
		if game.stock.is_empty() or seats == 4:
			await _pass_on("%s: عدّي" % name)
			return
		await _wait(0.4)
		await _draw_one()
	var seen := game.copy()
	var worlds := _worlds()
	var move: Vector2i = await _think(func() -> Vector2i: return DominoMind.choose(seen, worlds, luck))
	var tiles: Array = _theirs[player - 1]
	var tile: MeshInstance3D = tiles.pop_at(mini(move.x, tiles.size() - 1))
	await _put_down(tile, move)


## Moves a tile from a hand to the chain, and the game with it.
func _put_down(tile: MeshInstance3D, move: Vector2i) -> void:
	var player := game.turn
	var numbers: Vector2i = game.hands[player][move.x]
	var end := _end_of(move)
	var open := _open_number(end)
	var spot := _layout.find(Domino.is_double(numbers), end)
	var is_spinner := game.spinner < 0 and Domino.is_double(numbers)
	var gain := game.play(move)
	_has_begun = true
	_layout.add(spot, end)
	if kind == AMERICAN and is_spinner:
		_layout.open_sides(spot)
	# The half that fits touches the chain.
	tile.mesh = view.pieces.tile(numbers if open < 0 or numbers.x == open else Vector2i(numbers.y, numbers.x))
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	tile.reparent(_chain)
	_arrange()
	_chain.create_tween().tween_property(_chain, "scale", Vector3.ONE * CHAIN_ZOOM * _layout.zoom(), 0.3)
	view.move(tile, _on_chain(spot))
	await _wait(TableView.MOVE)
	Sounds.play("tile")
	Settings.buzz(Feel.TAP)
	if gain:
		announced.emit("+%d" % gain)
		Sounds.play("coins")
		scored.emit(game.score[0], game.score[1])
	if seats == 2 or player % 2:
		talked.emit(TableTalk.HIS if player else TableTalk.MINE)
	await _wait(0.35 if gain == 0 else 0.9)


## The number a tile has to fit, or -1 for the first one.
func _open_number(end: End) -> int:
	for open in game.ends():
		if open.x == end:
			return open.y
	return -1


func _show_end() -> void:
	var is_mine := game.outcome.winner >= 0 and Domino.team(game.outcome.winner) == 0
	noted.emit("")
	for player in range(1, seats):
		var tiles: Array = _theirs[player - 1]
		for i in tiles.size():
			tiles[i].mesh = view.pieces.tile(game.hands[player][i])
			var place := _their_place(player, i, tiles.size())
			var at := Vector3(place.origin.x, 0, place.origin.z + 0.06)
			view.move(tiles[i], _lies(at, place.basis.get_euler().y))
	var words := "قفلة متعادلة" if game.outcome.winner < 0 else "قفلة!" if game.outcome.is_blocked else "دومينو!"
	announced.emit(words)
	Sounds.play("win" if is_mine else "clink")
	scored.emit(game.score[0], game.score[1])
	hinted.emit(_what_it_brought(is_mine))
	await _wait(1.6)


func _what_it_brought(is_mine: bool) -> String:
	if game.outcome.winner < 0 or game.outcome.points == 0:
		return "محدش خد نقط"
	var brought := "%s %s" % ["ليك" if is_mine else "عليك", ArabicCount.of(game.outcome.points, "نقطة", "نقطتين", "نقط")]
	return "اللي إيده أقل يكسب. " + brought if game.outcome.is_blocked else brought


func _clear() -> void:
	for thing: Node in _chain.get_children() + _mine + _pile + _theirs.reduce(func(all: Array, hand: Array) -> Array: return all + hand, []):
		thing.queue_free()
	_mine.clear()
	_pile.clear()
	Sounds.play("dice", -4.0)
