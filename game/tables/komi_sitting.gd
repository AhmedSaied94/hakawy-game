class_name KomiSitting
extends CardSitting
## A match of el-komi against the lady who always wins with a smile.

const WHO: PackedStringArray = ["regular"]
const STOCK_AT := Vector3(0.5, 0, -0.3)
const STOCK_ZOOM := 1.1
## This many cards make one that can be seen in the stock or on a pile.
const PER_SHEET := 6
const PILES: Array[Vector3] = [Vector3(-0.5, 0, 0.3), Vector3(-0.5, 0, -0.3)]
const TEA_AT := Vector3(0.53, 0, 0.02)
const MIDDLE := Vector3(0, 0, -0.1)
const COLUMNS := 4
const MANY_ON_TABLE := 12
const STEP := Vector2(0.158, 0.2)
const ON_TABLE_ZOOM := 1.32
const GLOW := Vector3(0.114, 0.001, 0.156)

var game: Komi

## The cards as they lie, in the same order as in the game.
var _mine: Array[MeshInstance3D] = []
var _theirs: Array[MeshInstance3D] = []
var _lying: Array[MeshInstance3D] = []
var _stock: Array[MeshInstance3D] = []
var _piles: Array[Array] = [[], []]
var _glows: Array[MeshInstance3D] = []
var _picked := -1
var _choice := -1
var _is_my_turn := false


func others() -> PackedStringArray:
	return WHO


func title() -> String:
	return "الكومي"


func target() -> int:
	return Komi.TARGET


func help() -> PackedStringArray:
	return ["4 ورقات ليك، و4 على الأرض. كل ما تخلصوا، يتوزع 4 غيرهم.",
		"الورقة تاكل زيها، أو تاكل ورق مجموعه يساويها. البنت للبنت والشايب للشايب.", "الولد يقش الأرض كلها، ومايتحسبش بصرة.",
		"7 ديناري هو الكومي: يقش كله، ويبقى بصرة لو اللي على الأرض أرقام مجموعها 10 أو أقل.", "البصرة إنك تنضّف الأرض بورقتك، بـ 10 نقط.",
		"أكتر ورق 30، الولد 1، الآس 1، 2 سباتي 2، 10 ديناري 3. والعشرة من 101."]


func table_game() -> RefCounted:
	return game


func state() -> Dictionary:
	return {"kind": kind, "seats": seats, "mine": game.score[0], "theirs": game.score[1],
		"starter": 1 - game.starter if game.is_over() else game.starter, "carried": game.carried}


func play() -> void:
	view.touched.connect(_touch)
	view.add(GamePieces.tea(), _lies(TEA_AT, 0.0, 1.15))
	var score: PackedInt32Array = [kept.get("mine", 0), kept.get("theirs", 0)]
	var starter: int = posmod(kept.starter, 2) if kept else luck.randi_range(0, 1)
	var carried: int = kept.get("carried", 0)
	while true:
		game = Komi.deal(luck, score, starter, carried)
		scored.emit(score[0], score[1])
		for i in game.table.size():
			_lying.append(_new_card(game.table[i], _face_down(STOCK_AT, 0.08, STOCK_ZOOM)))
		_spread()
		await _hand_out()
		while not game.is_over():
			if game.turn == 0:
				await _play_mine()
			else:
				await _play_theirs()
			if game.hands[0].size() == Komi.IN_HAND and _mine.is_empty():
				await _hand_out()
		_tell_outcome(game.match_winner())
		await _show_end()
		if game.match_winner() >= 0:
			finished.emit(game.match_winner() == 0)
			return
		score = game.score
		starter = 1 - starter
		carried = game.carried
		await _ask_for_next("وزّع تاني")
		_clear()


## Four new cards for both.
func _hand_out() -> void:
	_show_stock()
	for i in Komi.IN_HAND:
		_mine.append(_new_card(game.hands[0][i], _face_down(STOCK_AT, 0.08, STOCK_ZOOM)))
		_theirs.append(_new_card(Komi.IN_HAND, _face_down(STOCK_AT, 0.08, STOCK_ZOOM)))
		_arrange()
		Sounds.play("paper")
		await _wait(0.12)
	await _wait(0.3)


func _arrange() -> void:
	for i in _mine.size():
		_fly(_mine[i], _my_place(i, _mine.size(), i == _picked))
	for i in _theirs.size():
		_fly(_theirs[i], _across_place(i, _theirs.size()))


## Everything on the table moves to its place.
func _spread() -> void:
	for i in _lying.size():
		_fly(_lying[i], _on_table(i, _lying.size()))


static func _on_table(i: int, count: int) -> Transform3D:
	var columns := COLUMNS if count <= MANY_ON_TABLE else COLUMNS + 2
	var rows := ceili(float(count) / columns)
	@warning_ignore("integer_division")
	var row := i / columns
	var in_row := mini(columns, count - row * columns)
	var at := MIDDLE + Vector3((i % columns - (in_row - 1) / 2.0) * STEP.x, i * SHEET, (row - (rows - 1) / 2.0) * STEP.y)
	# Nobody puts cards down straight.
	return _lies(at, ((i * 37) % 7 - 3) * 0.025, ON_TABLE_ZOOM)


func _show_stock() -> void:
	_heap(_stock, game.stock.size(), STOCK_AT, 0.08)
	noted.emit("فاضل " + ArabicCount.of(game.stock.size(), "ورقة", "ورقتين", "ورقات") if game.stock else "آخر ورق")


func _show_piles() -> void:
	for player in 2:
		_heap(_piles[player], game.piles[player].size(), PILES[player], 1.4 if player == 0 else 0.2)


## A heap of cards is only as high as it has to look.
func _heap(cards: Array, count: int, at: Vector3, turn: float) -> void:
	var wanted := ceili(float(count) / PER_SHEET)
	while cards.size() > wanted:
		cards.pop_back().queue_free()
	while cards.size() < wanted:
		var i := cards.size()
		cards.append(_new_card(GamePieces.CARD_BACK, _face_down(at + Vector3.UP * (i + 1) * SHEET * 1.5, turn + i * 0.05, STOCK_ZOOM)))


func _play_mine() -> void:
	hinted.emit("دورك. اختار ورقة")
	_choice = KomiMind.choose(game, 0, luck) if pace <= 0.0 else -1
	_is_my_turn = true
	while _choice < 0:
		await get_tree().process_frame
	_is_my_turn = false
	_drop_glows()
	_picked = -1
	var card := _mine[_choice]
	_mine.remove_at(_choice)
	await _lay_down(card, _choice)


func _touch(at: Vector2) -> void:
	if not _is_my_turn:
		return
	var card := view.nearest(_mine, at, TOUCH)
	if card == null:
		return
	var place := _mine.find(card)
	if place == _picked:
		_choice = place
	else:
		_pick(place)


## Lifts a card and lights up what it would take.
func _pick(place: int) -> void:
	_drop_glows()
	_picked = place
	_arrange()
	Sounds.play("tap")
	var caught := Komi.look(game.hands[0][place], game.table)
	for at in caught.taken:
		var glow := Shapes.new().box(_light, GLOW, Vector3.ZERO).build()
		var to := _on_table(at, _lying.size())
		to.origin.y -= SHEET * 0.5
		_glows.append(view.add(glow, to))
	if caught.is_basra:
		hinted.emit("دوس تاني.. ودي بصرة!")
	elif caught.taken:
		hinted.emit("دوس تاني وهتاكل %d من على الأرض" % caught.taken.size())
	else:
		hinted.emit("دوس تاني وتنزل على الأرض")


func _drop_glows() -> void:
	for glow in _glows:
		glow.queue_free()
	_glows.clear()


func _play_theirs() -> void:
	hinted.emit("%s بتفكّر" % Content.person_name(WHO[0]))
	var seen := game.copy()
	var worlds := _worlds()
	var place: int = await _think(func() -> int: return KomiMind.choose(seen, worlds, luck))
	var card := _theirs[place]
	_theirs.remove_at(place)
	# Until now nobody knew what it was.
	card.mesh = view.pieces.card(game.hands[1][place])
	await _lay_down(card, place)


## A card comes onto the table, and takes what it can.
func _lay_down(card: MeshInstance3D, place: int) -> void:
	var player := game.turn
	var caught := game.play(place)
	_has_begun = true
	_arrange()
	Sounds.play("paper")
	if caught.taken.is_empty():
		_lying.append(card)
		_spread()
		await _wait(FLIGHT + 0.25)
		return
	_fly(card, _lies(MIDDLE + Vector3(0.03, 0.05, 0.16), 0.06, ON_TABLE_ZOOM))
	await _wait(FLIGHT + 0.3)
	var taken: Array[MeshInstance3D] = [card]
	for at in caught.taken:
		taken.append(_lying[at])
	_lying.assign(_lying.filter(func(other: MeshInstance3D) -> bool: return other not in taken))
	if caught.is_basra:
		announced.emit("بصرة!")
		Sounds.play("coins")
		Settings.buzz(Feel.STAMP)
		await _wait(0.7)
	for i in taken.size():
		_fly(taken[i], _face_down(PILES[player] + Vector3.UP * (0.02 + i * SHEET), 1.4 if player == 0 else 0.2, STOCK_ZOOM), i * 0.03)
	Sounds.play("paper", -3.0)
	if caught.is_basra or taken.size() > 2:
		talked.emit(TableTalk.HIS if player else TableTalk.MINE)
	await _wait(FLIGHT + taken.size() * 0.03)
	for done in taken:
		done.queue_free()
	_show_piles()
	_spread()
	await _wait(0.2)


func _show_end() -> void:
	noted.emit("")
	# What was left went to whoever took something last.
	for card in _lying:
		_fly(card, _face_down(PILES[maxi(0, game.last_taker)] + Vector3.UP * 0.03, 0.4, STOCK_ZOOM))
	await _wait(FLIGHT + 0.1)
	_show_piles()
	var mine := game.counts[0]
	var theirs := game.counts[1]
	counted.emit([["أكتر ورق", mine.for_most, theirs.for_most], ["ورق بنقط", mine.for_cards, theirs.for_cards],
		["بصرة", mine.for_basra, theirs.for_basra]])
	scored.emit(game.score[0], game.score[1])
	var is_mine := mine.total() > theirs.total()
	Sounds.play("win" if is_mine else "clink")
	hinted.emit("ليك %d، وعليك %d" % [mine.total(), theirs.total()])
	await _wait(1.2)


func _clear() -> void:
	for card: Node in _lying + _piles[0] + _piles[1] + _stock:
		card.queue_free()
	_lying.clear()
	_stock.clear()
	_piles = [[], []]
