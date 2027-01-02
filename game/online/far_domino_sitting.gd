class_name FarDominoSitting
extends DominoSitting
## A match of domino against somebody whose phone is far away. Both phones play the same round, and tell
## each other what was done: see [FarRound]. A glass of tea shows how long somebody may think.

## How much of the time for a turn is left, from 0 to 1, in seconds too, and whose turn it is.
signal timed(part: float, seconds: int, is_mine: bool)
## Nothing is heard of the other one, who has so many seconds to come back. Below 0 it is the own phone
## that has no internet.
signal line_cut(seconds: int)
signal line_mended
## The other one says something.
signal spoke(words: String)
## The player wants to say something.
signal wants_to_talk

## Who is waited for.
enum Clock { NOBODY, ME, THEM }

## The points that win a match. A game to 101 takes too long with somebody one cannot see.
const GOALS: PackedInt32Array = [51, 101]
const FOR_TURN := 45.0
const FOR_NEXT := 15.0
## The phone of the other one plays for them when their time is over. This long it may take to hear of it.
const GRACE := 12.0
const UNTIL_GONE := 60.0
const OWN_SILENCE := 9.0
## Whoever lets this many turns go by is not there anymore.
const MOST_MISSED := 2
const MINE_AT := Vector3(-0.47, 0, 0.24)
const THEIRS_AT := Vector3(-0.5, 0, -0.24)

var line: FarLine

var _round: FarRound
var _glass: TeaGlass
## Turns of the other one that were played here.
var _heard := 0
var _drawn := 0
var _said := 0
var _clock := Clock.NOBODY
var _since := 0
## When the clock was looked at last. That is long ago if the phone was asleep.
var _seen := 0
var _limit := 0.0
var _missed := 0
var _is_cut := false
var _is_settled := false
## The match did not end on the table, but because somebody is gone.
var _is_broken_off := false
## A turn is known, but it does not lie on the table yet.
var _is_placing := false
## The own line was cut for a while in this match.
var _was_away := false


func _process(delta: float) -> void:
	super(delta)
	if _glass and not _is_settled:
		_listen()
	if _glass and not _is_settled:
		_watch()


func others() -> PackedStringArray:
	return [line.other.who()]


func name_of(_other: int) -> String:
	return line.other.full()


func is_woman(_other: int) -> bool:
	return line.other.is_woman()


func talker() -> String:
	return line.other.who()


func target() -> int:
	return GOALS[kind]


func help() -> PackedStringArray:
	return super() + PackedStringArray(["كل دور ليه كوباية شاي. لو بردت قبل ما تلعب، بنلعب مكانك."])


## It counts from the moment both sit there, even if nothing is dealt yet.
func is_in_a_round() -> bool:
	return not _is_settled


## The match is lost, whatever the score is.
func score_after_leaving() -> PackedInt32Array:
	return []


func stand_up() -> void:
	if _is_settled:
		return
	_is_settled = true
	_is_broken_off = true
	line.mine.left = FarLetter.Left.STOOD_UP
	line.send()
	decided.emit(false)


## Where the glass that tells the time stands.
func glass_at() -> Vector3:
	return _glass.global_position


## Says one of the own lines: see [FarTalk].
func say(number: int) -> void:
	line.mine.said += 1
	line.mine.line = number
	line.send()


func _listen() -> void:
	if line.theirs.said != _said:
		_said = line.theirs.said
		spoke.emit(FarTalk.line(line.other.who(), line.theirs.line))
	if line.theirs.left == FarLetter.Left.NO or _has_unread():
		return
	# Only somebody who was away can have been waited for. Anybody could say that.
	if line.theirs.left == FarLetter.Left.STOOD_UP or not _was_away:
		_settle(true, "قام!" if not line.other.is_woman() else "قامت!", "%s ساب الترابيزة. العشرة ليك." % name_of(0))
	else:
		_settle(false, "الخط قطع!", "الخط كان قاطع عندك، والعشرة راحت عليك.")


## There is still something to play that the other one has told.
func _has_unread() -> bool:
	if _is_placing:
		return true
	if line.theirs.number != line.mine.number:
		return line.theirs.number > line.mine.number
	# Before the deal there are only old turns, of the last match.
	if game == null or game.is_over():
		return false
	return line.theirs.turns.size() > _heard or not line.theirs.opened.is_empty()


func _watch() -> void:
	var gap := Time.get_ticks_msec() - _seen
	_seen += gap
	if line.silence() > OWN_SILENCE:
		# Nobody can be blamed for not answering now.
		_since += gap
		_was_away = true
		_cut(-1)
		return
	if _clock == Clock.NOBODY:
		_mend()
		return
	var left := _limit - (Time.get_ticks_msec() - _since) / 1000.0
	_show_time(left)
	if _clock == Clock.ME:
		_mend()
		if left <= 0.0:
			_act_for_me()
	elif left > -GRACE:
		_mend()
	elif left > -GRACE - UNTIL_GONE:
		_cut(ceili(left + GRACE + UNTIL_GONE))
	else:
		line.mine.left = FarLetter.Left.TIRED_OF_WAITING
		line.send()
		_settle(true, "الخط قطع!", "%s مارجعش. العشرة ليك." % name_of(0))


func _show_time(left: float) -> void:
	var part := clampf(left / _limit, 0.0, 1.0)
	_glass.fill(part)
	timed.emit(part, maxi(ceili(left), 0), _clock == Clock.ME)


func _cut(seconds: int) -> void:
	_is_cut = true
	line_cut.emit(seconds)


func _mend() -> void:
	if _is_cut:
		_is_cut = false
		line_mended.emit()


func _wind(clock: Clock, limit := 0.0) -> void:
	_clock = clock
	_since = Time.get_ticks_msec()
	_limit = limit
	if clock != Clock.NOBODY:
		var at := MINE_AT if clock == Clock.ME else THEIRS_AT
		view.move(_glass, _lies(at, 0.0, TeaGlass.ZOOM), TableView.MOVE * pace)


## The tea is cold. Somebody has to go on, so the phone does.
func _act_for_me() -> void:
	if not _is_my_turn:
		if keys and keys[0].is_main:
			keys[0].act.call()
		return
	if _choice != Domino.NONE:
		return
	_missed += 1
	if _missed > MOST_MISSED:
		line.mine.left = FarLetter.Left.STOOD_UP
		line.send()
		_settle(false, "الشاي برد!", "فاتك الدور %d مرات، فقمنا مكانك." % _missed)
	else:
		_choice = DominoMind.choose(game, 0, luck)


## The match ends here and now, whatever lies on the table.
func _settle(is_won: bool, call_out: String, words: String) -> void:
	_is_settled = true
	_is_broken_off = true
	_is_my_turn = false
	_mend()
	_set_keys([])
	announced.emit(call_out)
	hinted.emit(words)
	decided.emit(is_won)
	await _wait(2.6)
	finished.emit(is_won)


## There is always something to say.
func _set_keys(list: Array[TableKey]) -> void:
	if not _is_settled:
		list.append(TableKey.new("قول حاجة", wants_to_talk.emit))
	super(list)


## Waits until something has come over the line. After the end of the match nothing does.
func _until(what: Callable) -> void:
	while _is_settled or not what.call():
		await _wait(0.05)


func _bring_tea() -> void:
	_seen = Time.get_ticks_msec()
	_said = line.theirs.said
	_glass = TeaGlass.new()
	_glass.transform = _lies(THEIRS_AT, 0.0, TeaGlass.ZOOM)
	view.table.add_child(_glass)


func _next_round(score: PackedInt32Array, starter: int) -> Domino:
	_heard = 0
	if line.is_host:
		_wind_for_them()
		await _until(func() -> bool: return line.theirs.done >= line.mine.number)
		_round = FarRound.host(kind == AMERICAN, target(), score, starter)
		line.mine.begin(line.mine.number + 1, _round.deal())
		line.send()
	else:
		_wind_for_them()
		await _until(func() -> bool: return line.theirs.number > line.mine.number)
		_round = FarRound.guest(line.theirs.deal, kind == AMERICAN, target(), score, starter)
		if _round == null:
			await _refuse()
		line.mine.begin(line.theirs.number)
	_wind(Clock.NOBODY)
	return _round.game


## They may still look at the last round.
func _wind_for_them() -> void:
	_wind(Clock.THEM, FOR_TURN)
	if game:
		hinted.emit("مستنيين %s" % name_of(0))


func _play_mine() -> void:
	_drawn = 0
	_wind(Clock.ME, FOR_TURN)
	await _until(func() -> bool: return true)
	await super()


func _touch(at: Vector2) -> void:
	super(at)
	if _choice != Domino.NONE:
		_missed = 0


func _draw_one() -> void:
	_drawn += 1
	await super()


func _pass_on(words: String) -> void:
	if game.turn == 0:
		await _tell(Domino.NONE)
	await super(words)
	_is_placing = false


func _put_down(tile: MeshInstance3D, move: Vector2i) -> void:
	if game.turn == 0:
		await _tell(move)
	await super(tile, move)
	_is_placing = false


## Tells the other phone what is done here.
func _tell(move: Vector2i) -> void:
	_is_placing = true
	_wind(Clock.NOBODY)
	var is_last := _round.is_last(move)
	line.mine.turns.append(_round.tell(_drawn, move))
	if is_last and line.is_host:
		line.mine.opened = _round.opened()
	line.send()
	if is_last and not line.is_host:
		await _open_heap()


## The guest sees what the host holds, and if everything was right.
func _open_heap() -> void:
	hinted.emit("بنعدّ اللي فاضل في الإيدين")
	_wind(Clock.THEM, FOR_TURN)
	_is_placing = false
	await _until(func() -> bool: return line.theirs.number == line.mine.number and not line.theirs.opened.is_empty())
	_is_placing = true
	_wind(Clock.NOBODY)
	if not _round.open(line.theirs.opened):
		await _refuse()


func _play_theirs() -> void:
	_drawn = 0
	hinted.emit("%s %s" % [name_of(0), "بتفكّر" if line.other.is_woman() else "بيفكّر"])
	_wind(Clock.THEM, FOR_TURN)
	await _until(func() -> bool: return line.theirs.number == line.mine.number and line.theirs.turns.size() > _heard)
	_wind(Clock.NOBODY)
	var turn := _round.hear(line.theirs.turns[_heard])
	if turn == null:
		await _refuse()
	_heard += 1
	_is_placing = true
	if _round.is_last_turn(turn):
		if line.is_host:
			line.mine.opened = _round.opened()
			line.send()
		else:
			await _open_heap()
	for i in turn.drawn:
		await _wait(0.2)
		await _draw_one()
	var move := _round.move_of(turn)
	if move == Domino.NONE:
		await _pass_on("%s: عدّي" % name_of(0))
		return
	var tiles: Array = _theirs[0]
	await _put_down(tiles.pop_at(mini(move.x, tiles.size() - 1)), move)


## What the other phone says cannot be. This one does not go on with it.
func _refuse() -> void:
	line.mine.left = FarLetter.Left.TIRED_OF_WAITING
	line.send()
	_settle(true, "استنى عندك!", "ورق %s مش مظبوط. العشرة ليك." % name_of(0))
	await _until(func() -> bool: return false)


func _tell_outcome(winner: int) -> void:
	if _is_broken_off:
		return
	if winner >= 0:
		_is_settled = true
	super(winner)


func _show_end() -> void:
	if _is_broken_off:
		# This match has ended already.
		await _until(func() -> bool: return false)
	line.mine.done = line.mine.number
	line.send()
	await super()


func _ask_for_next(words: String) -> void:
	_wind(Clock.ME, FOR_NEXT)
	await super(words)
