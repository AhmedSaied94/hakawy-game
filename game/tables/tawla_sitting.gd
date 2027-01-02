class_name TawlaSitting
extends Sitting
## A match of tawla against the old man at the coals. The player has the white pieces and goes home to
## the near right corner.

const WHO: PackedStringArray = ["coal"]
const KINDS: PackedStringArray = ["طاولة عادة", "محبوسة", "طاولة 31"]
## What the dice are called, the higher one first.
const NAMES: Dictionary[Vector2i, String] = {
	Vector2i(6, 6): "دُش", Vector2i(5, 5): "دبش", Vector2i(4, 4): "دورجي", Vector2i(3, 3): "دوسة", Vector2i(2, 2): "دوبارة",
	Vector2i(1, 1): "هبّ يك", Vector2i(6, 5): "شيش بيش", Vector2i(6, 4): "شيش جهار", Vector2i(6, 3): "شيش سيه", Vector2i(6, 2): "شيش دو",
	Vector2i(6, 1): "شيش يك", Vector2i(5, 4): "بنج جهار", Vector2i(5, 3): "بنج سيه", Vector2i(5, 2): "بنج دو", Vector2i(5, 1): "بنج يك",
	Vector2i(4, 3): "جهار سيه", Vector2i(4, 2): "جهار دو", Vector2i(4, 1): "جهار يك", Vector2i(3, 2): "سيه دو", Vector2i(3, 1): "سيه يك",
	Vector2i(2, 1): "دو يك",
}
const BOARD_AT := Vector3(0, 0, 0.06)
## Pieces that are done stand in front of the board, on the side of their home. Those of the other one
## stand behind it.
const OFF_AT := Vector3(0.42, 0, 0.485)
const OFF_STEP := 0.088
const STACK := 5
const LANDING: PackedVector2Array = [Vector2(0.15, -0.03), Vector2(0.27, 0.05)]
const DIE_ZOOM := 1.15
const THROWN_FROM := Vector3(0.1, 0.28, 0.5)
const ROLL := 0.55
const ROLL_TURNS := 9.0
const LIFTED := Vector3(0, 0.035, 0)
## Whoever has not played for long makes this much of a difference to what they think is best.
const SLIPS := 16.0
## From this skill on the other one thinks of what may come back.
const CAREFUL := 0.2

var game: Tawla

## For both players the pieces on every point, as the player in question counts them.
var _pieces: Array[Array] = []
var _dice: Array[MeshInstance3D] = []
var _thrown := Vector2i.ZERO
var _before: Array[Tawla] = []
var _glows: Array[MeshInstance3D] = []
var _picked := Tawla.OFF
var _is_my_turn := false
var _is_done := false


func others() -> PackedStringArray:
	return WHO


func hint_at() -> float:
	return 362.0


func title() -> String:
	return KINDS[kind]


func target() -> int:
	return Tawla.TARGET_OF_31 if kind == Tawla.Kind.THIRTY_ONE else Tawla.TARGET


func help() -> PackedStringArray:
	var first := "إنت الأبيض. بتلف بالقشاط لحد خانتك، اللي على يمينك تحت، وبعدها تطلّعه برّه."
	var last := "اللي يطلّع قشاطه كله الأول يكسب. ولو التاني ماطلّعش ولا واحدة، يبقى مارس بنقطتين. العشرة من 3."
	match kind:
		Tawla.Kind.LOCKED:
			return [first, "القشاطة اللي لوحدها بتتحبس: تقف فوقها وماتتحركش غير لما تقوم من عليها.",
				"لو حبست آخر قشاطة في بيت الخصم، وبيتك إنت فضي، تكسب على طول. دي اسمها الأم.", last]
		Tawla.Kind.THIRTY_ONE:
			return [first, "الخانة بتتقفل بقشاطة واحدة. مفيش ضرب ولا حبس.", "لازم أول قشاطة تعدّي نص الطاولة قبل ما تحرّك غيرها.",
				"اللي يطلّع قشاطه الأول ياخد نقطة على كل قشاطة فاضلة للتاني. العشرة من 31."]
	return [first, "قشاطتين على خانة يقفلوها. والقشاطة اللي لوحدها بتتضرب، وترجع من الأول.",
		"الدوبل بيتلعب أربع مرات. ولازم تلعب الزهرين لو تقدر.", last]


func table_game() -> RefCounted:
	return game


func state() -> Dictionary:
	return {"kind": kind, "seats": seats, "mine": game.score[0], "theirs": game.score[1],
		"starter": maxi(0, game.outcome.winner) if game.outcome else 0, "carried": 0}


func play() -> void:
	view.touched.connect(_touch)
	view.add(view.pieces.board(), _lies(BOARD_AT))
	for i in 2:
		_dice.append(view.add(view.pieces.die(), _lies(THROWN_FROM)))
		_dice[i].visible = false
	var score: PackedInt32Array = [kept.get("mine", 0), kept.get("theirs", 0)]
	var starter: int = posmod(kept.starter, 2) if kept else luck.randi_range(0, 1)
	while true:
		game = Tawla.set_up(kind as Tawla.Kind, score, starter)
		scored.emit(score[0], score[1])
		_set_out()
		await _wait(0.6)
		while game.outcome == null:
			if game.turn == 0:
				await _play_mine()
			else:
				await _play_theirs()
			if game.outcome == null:
				game.end_turn()
		_tell_outcome(game.match_winner())
		await _show_end()
		if game.match_winner() >= 0:
			finished.emit(game.match_winner() == 0)
			return
		score = game.score
		starter = maxi(0, game.outcome.winner)
		await _ask_for_next("الدور اللي بعده")


## Puts all pieces where the game begins. Those of the last round are used again.
func _set_out() -> void:
	if _pieces.is_empty():
		for player in 2:
			var points: Array[Array] = []
			for point in Tawla.BAR + 1:
				points.append([])
			for i in Tawla.PIECES:
				points[Tawla.OFF].append(view.add(view.pieces.piece(player == 0), _lies(_off(player, i))))
			_pieces.append(points)
	_follow()
	Sounds.play("dice", -6.0)


## Brings every piece to where the game says it is.
func _follow() -> void:
	for player in 2:
		var spare := []
		for point in Tawla.BAR + 1:
			while _pieces[player][point].size() > game.pieces[player][point]:
				spare.append(_pieces[player][point].pop_back())
		for point in Tawla.BAR + 1:
			while _pieces[player][point].size() < game.pieces[player][point]:
				_pieces[player][point].append(spare.pop_back())
			for i in _pieces[player][point].size():
				var to := _lies(_place(player, point, i), i * 0.7)
				var piece: MeshInstance3D = _pieces[player][point][i]
				if not piece.transform.is_equal_approx(to):
					view.move(piece, to, TableView.MOVE * pace)


func _place(player: int, point: int, i: int) -> Vector3:
	if point == Tawla.OFF:
		return _off(player, i)
	if point == Tawla.BAR:
		return BOARD_AT + Vector3(0, GamePieces.RIM_HIGH, (1 if player == 0 else -1) * (0.09 + i * 0.08))
	# A piece that is held down lies below the one that holds it.
	if game.held[1 - player][Tawla.across(point)]:
		i += 1
	return BOARD_AT + GamePieces.point(_on_board(player, point), i)


static func _on_board(player: int, point: int) -> int:
	return point if player == 0 else Tawla.across(point)


static func _off(player: int, i: int) -> Vector3:
	@warning_ignore("integer_division")
	var stack := i / STACK
	return BOARD_AT + Vector3(OFF_AT.x - stack * OFF_STEP, i % STACK * GamePieces.PIECE_HIGH, OFF_AT.z if player == 0 else -OFF_AT.z)


func _play_mine() -> void:
	_before.clear()
	_is_done = pace <= 0.0
	hinted.emit("دورك. ارمي الزهر")
	_set_keys([TableKey.new("ارمي الزهر", _finish_turn, true), TableKey.new("رجّع النقلة", _undo, false, false)])
	while not _is_done:
		await get_tree().process_frame
	_set_keys([])
	await _throw()
	if game.moves().is_empty():
		hinted.emit("مفيش نقلة. الدور عدّى")
		await _wait(1.3)
		return
	if pace <= 0.0:
		for move in TawlaMind.choose(game, false, luck):
			await _move(move)
		return
	_is_my_turn = true
	_is_done = false
	_show_choices()
	# The last move is only final when the player says so.
	while not _is_done and game.outcome == null:
		await get_tree().process_frame
	_is_my_turn = false
	_pick(Tawla.OFF)
	_set_keys([])


func _finish_turn() -> void:
	_is_done = true


func _undo() -> void:
	if _before:
		game = _before.pop_back()
		_pick(Tawla.OFF)
		_follow()
		_shade_used()
		_show_choices()


## Tells the player what is left to do, and which buttons work.
func _show_choices() -> void:
	var moves := game.moves() if game.outcome == null else [] as Array[Vector2i]
	_set_keys([TableKey.new("خلصت", _finish_turn, true, moves.is_empty()), TableKey.new("رجّع النقلة", _undo, false, not _before.is_empty())])
	if moves.is_empty():
		hinted.emit("خلصت نقلك")
	elif moves[0].x == Tawla.BAR:
		hinted.emit("دخّل القشاطة المضروبة الأول")
		_pick(Tawla.BAR)
	else:
		hinted.emit("اختار قشاطة")


func _touch(at: Vector2) -> void:
	if not _is_my_turn or game.outcome:
		return
	var point := _point_at(view.on_table(at))
	var moves := game.moves()
	for move in moves:
		if move.x == _picked and Tawla.goal(move) == point and _picked != Tawla.OFF:
			_choose(move)
			return
	if moves.any(func(move: Vector2i) -> bool: return move.x == point):
		_pick(point)
	elif point > Tawla.OFF and game.pieces[0][point] and moves:
		hinted.emit("دي مالهاش نقلة بالزهر ده")


func _choose(move: Vector2i) -> void:
	_before.append(game.copy())
	_pick(Tawla.OFF)
	_is_my_turn = false
	await _move(move)
	_is_my_turn = true
	if game.outcome == null:
		_show_choices()


## The point at a place on the table, as the player counts. [constant Tawla.OFF] is in front of the board
## and beside it.
func _point_at(at: Vector3) -> int:
	var x := at.x
	if at.z > BOARD_AT.z + GamePieces.HALF.y / 2.0 + GamePieces.RIM:
		return Tawla.OFF
	if absf(x) <= GamePieces.RIM:
		return Tawla.BAR
	var inside := absf(x) - GamePieces.RIM
	if inside > GamePieces.HALF.x + GamePieces.RIM * 0.5:
		return Tawla.OFF
	var column := clampi(floori(inside / GamePieces.HALF.x * GamePieces.COLUMNS), 0, GamePieces.COLUMNS - 1)
	var from_left := GamePieces.COLUMNS + column if x > 0.0 else GamePieces.COLUMNS - 1 - column
	return 13 + from_left if at.z < BOARD_AT.z else 12 - from_left


## Lifts a piece and lights up where it can go.
func _pick(point: int) -> void:
	for glow in _glows:
		glow.queue_free()
	_glows.clear()
	if _picked != Tawla.OFF and _picked != point:
		_follow()
	_picked = point
	if point == Tawla.OFF:
		return
	Sounds.play("tap")
	var last: int = _pieces[0][point].size() - 1
	view.move(_pieces[0][point][last], _lies(_place(0, point, last) + LIFTED, last * 0.7), 0.12)
	var goals: PackedInt32Array = []
	for move in game.moves():
		if move.x == point and Tawla.goal(move) not in goals:
			goals.append(Tawla.goal(move))
	for goal in goals:
		var at := _place(0, goal, game.pieces[0][goal])
		var disc := Shapes.new().cylinder(_light, GamePieces.PIECE * 1.12, GamePieces.PIECE * 1.12, 0.006, Vector3(0, 0.004, 0)).build()
		_glows.append(view.add(disc, _lies(at)))
	hinted.emit("دوس على المكان المنوّر" if goals.size() else "اختار قشاطة")


func _play_theirs() -> void:
	hinted.emit("%s بيرمي" % Content.person_name(WHO[0]))
	await _wait(0.5)
	await _throw()
	var seen := game.copy()
	var is_careful := skill >= CAREFUL
	var slips := (1.0 - skill) * SLIPS
	var moves: Array[Vector2i] = await _think(func() -> Array[Vector2i]: return TawlaMind.choose(seen, is_careful, luck, slips))
	if moves.is_empty():
		hinted.emit("%s مالوش نقلة" % Content.person_name(WHO[0]))
		await _wait(1.0)
	for move in moves:
		await _move(move)
		await _wait(0.25)


func _move(move: Vector2i) -> void:
	var player := game.turn
	var has_met := game.play(move)
	_follow()
	_shade_used()
	await _wait(TableView.MOVE)
	Sounds.play("clink")
	Settings.buzz(Feel.TAP)
	if has_met:
		announced.emit("ضربة!" if kind == Tawla.Kind.ORDINARY else "اتحبست!")
		talked.emit(TableTalk.HIS if player else TableTalk.MINE)
	scored.emit(game.score[0], game.score[1])


## Two dice roll onto the half of whoever threw them.
func _throw() -> void:
	_thrown = game.throw_dice(luck)
	_has_begun = true
	var side := 1 if game.turn == 0 else -1
	Sounds.play("dice")
	for i in 2:
		var die := _dice[i]
		die.visible = true
		_shade_out(die, false)
		var spot := LANDING[i] * side
		var to := BOARD_AT + Vector3(spot.x, GamePieces.FLOOR + GamePieces.DIE * DIE_ZOOM / 2.0, spot.y)
		var lies := Basis(Vector3.UP, luck.randf_range(-0.6, 0.6)) * GamePieces.die_showing(_thrown[i])
		var axis := Vector3(luck.randf() + 0.2, luck.randf() - 0.5, luck.randf() - 0.5).normalized()
		var from := Vector3(THROWN_FROM.x + i * 0.08, THROWN_FROM.y, THROWN_FROM.z * side)
		var roll := func(part: float) -> void:
			var basis := Basis(axis, (1.0 - part) * ROLL_TURNS) * lies
			die.transform = Transform3D(basis.scaled(Vector3.ONE * DIE_ZOOM), from.lerp(to, part))
			die.position.y = lerpf(from.y, to.y, part * part) + absf(sin(part * PI * 2.0)) * 0.05 * (1.0 - part)
		die.create_tween().tween_method(roll, 0.0, 1.0, ROLL * maxf(pace, 0.01)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await _wait(ROLL)
	called.emit(NAMES[Vector2i(maxi(_thrown.x, _thrown.y), mini(_thrown.x, _thrown.y))] + "!")
	await _wait(0.45)


## A die that was used grows dark. Of a double each one is good for two moves.
func _shade_used() -> void:
	if _thrown.x == _thrown.y:
		_shade_out(_dice[0], game.dice.size() <= 2)
		_shade_out(_dice[1], game.dice.is_empty())
	else:
		for i in 2:
			_shade_out(_dice[i], _thrown[i] not in game.dice)


func _show_end() -> void:
	var is_mine := game.outcome.winner == 0
	var words := "الأم!" if game.outcome.is_by_mother else "مارس!" if game.outcome.is_mars else "خلص الدور!"
	announced.emit(words)
	scored.emit(game.score[0], game.score[1])
	Sounds.play("win" if is_mine else "clink")
	if game.outcome.winner < 0:
		hinted.emit("الاتنين محبوسين. محدش كسب")
	else:
		hinted.emit("%s %s" % ["ليك" if is_mine else "عليك", ArabicCount.of(game.outcome.points, "نقطة", "نقطتين", "نقط")])
	await _wait(1.6)
