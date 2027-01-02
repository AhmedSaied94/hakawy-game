class_name TableScreen
extends Control
## Somebody plays with the player: the table, the score on a slate, what is said, and what to do next.

signal left
## The match is over. [param score] has the points of the player and of the others.
signal over(is_won: bool, score: PackedInt32Array, prize: TableRecords.Prize)

## The kind of cards that is only played for fun.
const SHAYEB := 1
## Nobody talks all the time: seconds between two lines, and how likely somebody says something.
const TALK_GAP := 7.0
const CHANCE: Dictionary[String, float] = {TableTalk.START: 1.0, TableTalk.IDLE: 1.0, TableTalk.MINE: 0.3, TableTalk.HIS: 0.35}
const IDLE_AFTER := 14.0
## How long words stay, for lines without a recording too.
const READ := 3.4
const LEAVING := "لو قمت في نص الدور، يتحسب عليك."
const CALL := 1.0
const CALL_TURN := -0.12
const CALL_FROM := 1.7

var game := TableRecords.DOMINO
var kind := 0
var seats := 2
var sitting: Sitting

var _score: PackedInt32Array = [0, 0]
var _prize := TableRecords.Prize.new()
var _since_talk := 0.0
var _quiet := 0.0
var _call: Tween

@onready var _view: TableView = %View


func _ready() -> void:
	%Leave.pressed.connect(_leave)
	%Stay.pressed.connect(%LeaveOver.hide)
	%StandUp.pressed.connect(_stand_up)
	%Help.pressed.connect(_show_help.bind(true))
	%Understood.pressed.connect(_show_help.bind(false))
	sitting = _sit_down()
	sitting.view = _view
	sitting.kind = kind
	sitting.seats = seats
	sitting.kept = _kept_match()
	sitting.skill = TableRecords.skill(Progress.stars.size())
	sitting.luck.randomize()
	_view.room.seat(sitting.others()[0])
	_listen()
	_name_everybody()
	%Hint.offset_top = sitting.hint_at()
	%Hint.offset_bottom = sitting.hint_at()
	add_child(sitting)
	sitting.play()
	_since_talk = TALK_GAP
	_say(TableTalk.START, sitting.others()[0])


func _sit_down() -> Sitting:
	match game:
		TableRecords.TAWLA:
			return TawlaSitting.new()
		TableRecords.CARDS:
			return ShayebSitting.new() if kind == SHAYEB else KomiSitting.new()
	return DominoSitting.new()


## The match that waits for the player, if there is one.
func _kept_match() -> Dictionary:
	return Progress.games.match_of(game, kind, seats)


func _process(delta: float) -> void:
	_since_talk += delta
	_quiet += delta
	if _quiet > IDLE_AFTER:
		_quiet = 0.0
		_say(TableTalk.IDLE, sitting.talker())


func _listen() -> void:
	_view.touched.connect(func(_at: Vector2) -> void: _quiet = 0.0)
	sitting.hinted.connect(_show_hint)
	sitting.scored.connect(_show_score)
	sitting.announced.connect(_announce)
	sitting.called.connect(func(words: String) -> void: _write(%Thrown, %ThrownText, words))
	sitting.noted.connect(func(words: String) -> void: _write(%Note, %NoteText, words))
	sitting.talked.connect(func(moment: String) -> void: _say(moment, sitting.talker()))
	sitting.keys_changed.connect(_show_keys)
	sitting.counted.connect(_show_count)
	sitting.round_ended.connect(_keep)
	sitting.decided.connect(_settle)
	# There is nothing left to ask about.
	sitting.round_ended.connect(%LeaveOver.hide)
	sitting.decided.connect(%LeaveOver.hide.unbind(1))
	sitting.finished.connect(func(is_won: bool) -> void: over.emit(is_won, _score, _prize))


## The phone may ring, or the battery may be empty: a match goes on where its last round ended.
func _keep() -> void:
	Progress.games.keep(game, sitting.state())
	Progress.save()


## Writes the match down and pays for it.
func _settle(is_won: bool) -> void:
	var records := Progress.games
	if game == TableRecords.CARDS and kind == SHAYEB:
		records.finish_for_fun(game, is_won)
	else:
		records.let_go(game, kind, seats)
		_prize = records.finish(game, is_won, Progress.street.evenings, Journey.places_so_far())
	# This saves the record too.
	Progress.earn({"money": _prize.money, "fame": _prize.fame}, WeekBook.GAMES)


func _name_everybody() -> void:
	var names := sitting.others()
	%Title.text = sitting.title()
	%Target.text = "العشرة من %d" % sitting.target()
	%Slate.visible = sitting.target() > 0
	%Theirs.text = "هم" if seats == 4 else sitting.name_of(0)
	%Mine.text = "إنتوا" if seats == 4 else "إنت"
	var has_four := names.size() == 3
	%Names.visible = has_four
	if has_four:
		var is_pair := sitting is DominoSitting
		%Across.text = sitting.name_of(0) + ("، شريكك" if is_pair else "")
		%OnRight.text = sitting.name_of(1)
		%OnLeft.text = sitting.name_of(2)


func _show_hint(words: String) -> void:
	_quiet = 0.0
	_write(%HintChip, %HintText, words)
	_tell_price()


static func _write(chip: Control, label: Label, words: String) -> void:
	chip.visible = not words.is_empty()
	label.text = words


func _show_score(mine: int, theirs: int) -> void:
	_score = [mine, theirs]
	%MySum.text = str(mine)
	%TheirSum.text = str(theirs)
	_tell_price()


## A word that is stamped over the table for a moment.
func _announce(words: String) -> void:
	%CallText.text = words
	%Call.reset_size()
	%Call.visible = true
	%Call.pivot_offset = %Call.size / 2.0
	%Call.rotation = CALL_TURN
	%Call.scale = Vector2.ONE * CALL_FROM
	%Call.modulate.a = 1.0
	if _call:
		_call.kill()
	_call = create_tween()
	_call.tween_property(%Call, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_call.tween_interval(CALL)
	_call.tween_property(%Call, "modulate:a", 0.0, 0.25)
	_call.tween_callback(%Call.hide)


func _say(moment: String, who: String) -> void:
	if _since_talk < TALK_GAP or randf() > CHANCE[moment]:
		return
	var words := TableTalk.line(who, moment)
	if words:
		_speak(words, who)


func _speak(words: String, who: String) -> void:
	_since_talk = 0.0
	var is_across := who == sitting.others()[0]
	%TalkText.text = "«%s»" % words if is_across else "%s:\n«%s»" % [Content.person_name(who), words]
	%Talk.visible = true
	var recording := Content.line(who, words)
	var length := maxf(READ, recording.get_length() if recording else 0.0)
	Sounds.speech.say(recording, who, Speech.Urgency.ANSWER)
	if is_across:
		_view.room.say(recording.get_length() if recording else READ)
	create_tween().tween_callback(func() -> void: %Talk.visible = false).set_delay(length)


func _show_keys() -> void:
	%Count.visible = %Count.visible and not sitting.keys.is_empty()
	for old in %Keys.get_children():
		%Keys.remove_child(old)
		old.queue_free()
	for key in sitting.keys:
		var button := SignButton.new()
		button.theme_type_variation = &"" if key.is_main else &"BuyButton"
		button.text = key.text
		button.disabled = not key.is_on
		button.custom_minimum_size.y = 64
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.size_flags_stretch_ratio = 2.0 if key.is_main else 1.0
		button.pressed.connect(key.act)
		%Keys.add_child(button)


## What a round brought, line by line.
func _show_count(rows: Array) -> void:
	for old in %CountRows.get_children():
		%CountRows.remove_child(old)
		old.queue_free()
	_add_row("", "إنت", sitting.name_of(0))
	for row: Array in rows:
		_add_row(row[0], str(row[1]), str(row[2]))
	%Count.visible = true


func _add_row(what: String, mine: String, theirs: String) -> void:
	for words: String in [what, mine, theirs]:
		var label := Label.new()
		label.text = words
		label.theme_type_variation = &"SlateName"
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if words == what else HORIZONTAL_ALIGNMENT_CENTER
		%CountRows.add_child(label)


func _show_help(is_shown: bool) -> void:
	%HelpOver.visible = is_shown
	if is_shown and %Rules.get_child_count() == 0:
		for line in sitting.help() + PackedStringArray([LEAVING]):
			var label := Label.new()
			label.text = "• " + line
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.add_theme_font_size_override(&"font_size", 19)
			%Rules.add_child(label)


## In the middle of a round the player is asked first: it costs something.
func _leave() -> void:
	if not sitting.is_in_a_round():
		_stand_up()
		return
	%LeaveOver.visible = true
	_tell_price()


## The others go on while the player thinks about it, which can change what it costs.
func _tell_price() -> void:
	if %LeaveOver.visible and sitting.is_in_a_round():
		%LeaveNote.text = _price_of_leaving()


func _price_of_leaving() -> String:
	var after := sitting.score_after_leaving()
	if after.is_empty():
		return "الدور لسه ماخلصش. لو قمت دلوقتي، تتحسب عليك خسارة."
	var points := after[1] - _score[1]
	var brings := " %s" % ArabicCount.of(points, "نقطة", "نقطتين", "نقط")
	var winner := "هم يكسبوا الدور" + (" وياخدوا" + brings if points else "")
	if seats == 2:
		var verbs: Array = ["تكسب", "وتاخد"] if sitting.is_woman(0) else ["يكسب", "وياخد"]
		winner = "%s %s الدور" % [sitting.name_of(0), verbs[0]] + (" " + verbs[1] + brings if points else "")
	var words := "الدور لسه ماخلصش. لو قمت دلوقتي، %s." % winner
	if after[0] < _score[0]:
		words += "\nواللي جمعته في الدور ده يروح."
	if after[1] >= sitting.target() and after[1] > after[0]:
		words += "\nوكده العشرة تخلص، وتبقى خسرتها."
	return words


func _stand_up() -> void:
	sitting.stand_up()
	left.emit()


## The back button of the phone: it closes what lies over the table first.
func go_back() -> void:
	if %HelpOver.visible or %LeaveOver.visible:
		_show_help(false)
		%LeaveOver.hide()
	else:
		_leave()
