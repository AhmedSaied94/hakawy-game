class_name Sitting
extends Node
## One match at a table: it moves the pieces, waits for the player, and lets the others think. Every
## game has a kind of its own.

## What the player can do now.
signal hinted(words: String)
## The points of the player and of the others.
signal scored(mine: int, theirs: int)
## Something everybody at the table calls out.
signal announced(words: String)
## What was thrown, which stays there to be read.
signal called(words: String)
## A moment the one across may have something to say about: see [TableTalk].
signal talked(moment: String)
## What the buttons below the table do has changed.
signal keys_changed
## A short note beside the table, such as how much is left to draw.
signal noted(words: String)
## What a round brought, line by line: [[what, the player's points, those of the others], ...].
signal counted(rows: Array)
## A round is over, and the match goes on. The score can be kept. This and the next one come before
## the end is shown: nobody should lose a win because the phone rang.
signal round_ended
signal decided(is_won: bool)
## Everything was shown.
signal finished(is_won: bool)
## Another picture is drawn. Whoever waits for this is forgotten together with the table.
signal _ticked

const SHADE := Color(0.1, 0.05, 0.02, 0.45)
const LIGHT := Color(1.0, 0.86, 0.36, 0.75)
## Everybody takes a moment, even if they know at once what to do.
const THINKING := 0.7
## A phone is slower than the computer this was tried on. Nobody wants to wait for long.
const MOST_WORLDS := 60


## A button below the table.
class TableKey:
	var text := ""
	var act: Callable
	var is_main := false
	var is_on := true

	func _init(words: String, what: Callable, main := false, on := true) -> void:
		text = words
		act = what
		is_main = main
		is_on = on


## 1 is as fast as in life. Tests do not want to wait.
static var pace := 1.0

var view: TableView
var luck := RandomNumberGenerator.new()
## How well the others play, from 0 to 1.
var skill := 0.0
var kind := 0
var seats := 2
## The score when the player sat down, and what else was kept of the match: see [TableRecords].
var kept := {}
var keys: Array[TableKey] = []

var _shade := TablePaint.veil(SHADE)
var _light := TablePaint.veil(LIGHT)
var _task := -1
## Somebody has played in this round, and how it ended was not told yet.
var _has_begun := false


func _process(_delta: float) -> void:
	_ticked.emit()


func _exit_tree() -> void:
	# The thread must not go on with things that are gone.
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Who sits at the table besides the player, the one across first.
func others() -> PackedStringArray:
	return []


## What the others are called. 0 is the one across.
func name_of(other: int) -> String:
	return Content.person_name(others()[other])


func is_woman(other: int) -> bool:
	return TableTalk.is_woman(others()[other])


## Whose lines are heard: see [TableTalk].
func talker() -> String:
	return others()[0]


## How far below the middle of the screen the hint stands.
func hint_at() -> float:
	return 196.0


## Something for the head of the slate.
func title() -> String:
	return ""


func target() -> int:
	return 0


## How it is played, line by line.
func help() -> PackedStringArray:
	return []


## Plays the match to its end.
func play() -> void:
	pass


## The rules and how the round stands.
func table_game() -> RefCounted:
	return null


## Somebody has played already, and the round is not over. Whoever stands up now has lost it.
func is_in_a_round() -> bool:
	return _has_begun and not table_game().is_over()


## The points of the player and of the others if the player stood up now, or nothing if the game has none.
func score_after_leaving() -> PackedInt32Array:
	if target() == 0:
		return []
	var what_if: RefCounted = table_game().copy()
	what_if.give_up(0)
	return what_if.score


## The player leaves the table. A round that was going on is lost. One whose last piece is still on its
## way counts as it ended.
func stand_up() -> void:
	if not _has_begun:
		return
	if not table_game().is_over():
		table_game().give_up(0)
	_tell_outcome(_match_winner())


## 0 if the player won the match, 1 if the others did, or -1 while it goes on.
func _match_winner() -> int:
	return table_game().match_winner()


## What must be known to go on another time.
func state() -> Dictionary:
	return {}


func _set_keys(list: Array[TableKey]) -> void:
	keys = list
	keys_changed.emit()


func _wait(seconds: float) -> void:
	if pace <= 0.0:
		await _ticked
		return
	await create_tween().tween_interval(seconds * pace).finished


## Lets somebody think without stopping the picture. [param thought] returns what they decided.
func _think(thought: Callable) -> Variant:
	var answer := []
	var start := Time.get_ticks_msec()
	_task = WorkerThreadPool.add_task(func() -> void: answer.append(thought.call()))
	while not WorkerThreadPool.is_task_completed(_task):
		await _ticked
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var rest := THINKING - (Time.get_ticks_msec() - start) / 1000.0
	if rest > 0.0:
		await _wait(rest)
	return answer[0]


## How often the others try a move in their heads before they make it.
func _worlds() -> int:
	return roundi(skill * MOST_WORLDS)


func _shade_out(thing: MeshInstance3D, is_out: bool) -> void:
	thing.material_overlay = _shade if is_out else null


## Tells once how a round ended. [param winner] is that of the match, or -1 if it goes on.
func _tell_outcome(winner: int) -> void:
	if not _has_begun:
		return
	_has_begun = false
	if winner < 0:
		round_ended.emit()
	else:
		decided.emit(winner == 0)


## Waits until the player wants to go on.
func _ask_for_next(words: String) -> void:
	var is_ready := [false]
	_set_keys([TableKey.new(words, func() -> void: is_ready[0] = true, true)])
	while not is_ready[0] and pace > 0.0:
		await _ticked
	_set_keys([])


static func _lies(at: Vector3, turn := 0.0, zoom := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * zoom), at)


## The same, but leaning towards the player by [param lean].
static func _leans(at: Vector3, lean: float, turn := 0.0, zoom := 1.0) -> Transform3D:
	return Transform3D((Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, lean)).scaled(Vector3.ONE * zoom), at)
