class_name PartyShow
extends Control
## What is different about a big night for the player: the bar with the joy of the guests, the
## button to clap and sing along, and the moment that everybody waits for.

## Something to write over the café for a while.
signal told(words: String)

const MOMENT := preload("res://game/party/moment_panel.tscn")
const CHEER_TIME := 2.5
## The guests go on clapping for the rest of the night.
const DANCE_TIME := 60.0
const PRESSED := Vector2(1.07, 1.07)
const PRESS_TIME := 0.12
## Before the owner speaks his verses: long enough to read that everybody dances now.
const BEFORE_POEM := 1.7
## As long as the longest recording.
const POEM_TIME := 7.5
const WORDS: Dictionary[String, String] = {Party.ATTACK: "هجمة! شجّعوا معانا!", Party.DANCE: "كله يقوم يرقص!"}
const JOIN_WORDS: Dictionary[String, String] = {Party.ATTACK: "شجّع!", Party.DANCE: "ارقص معاهم"}

const OUR_GOAL := "جوووون لينا!"
const THEIR_GOAL := "يا خسارة! جون علينا"

var _party: Party
var _cafe: CafeView
var _sounds: PartySounds
var _moment: MomentPanel
var _is_over := false

@onready var _bar: JoyBar = %Joy
@onready var _join: Button = %Join


func _ready() -> void:
	_join.pressed.connect(_take_part)
	# It has a sound of its own.
	_join.set_meta(&"is_heard", true)
	_join.visible = false


func open(shift: Shift, cafe: CafeView, sounds: PartySounds) -> void:
	_party = shift.party
	_cafe = cafe
	_sounds = sounds
	visible = true
	_party.part_started.connect(_start)
	_party.part_ended.connect(_end)
	_party.goal_scored.connect(_show_goal)
	shift.finished.connect(_close)


## Does everybody look at the stage now, so that no drinks are served?
func is_at_its_height() -> bool:
	return _moment != null


## The verses are where the messages are otherwise.
func is_reciting() -> bool:
	return %Poem.visible


func _process(_delta: float) -> void:
	if _party:
		_bar.joy = _party.joy
		_bar.visible = not is_at_its_height()
		_join.visible = _party.can_join() and not _is_over


func _take_part() -> void:
	var part: Dictionary = _party.now
	if not _party.join():
		return
	Sounds.play("clap")
	Settings.buzz(ShiftSounds.TOUCH)
	_cafe.cheer(CHEER_TIME)
	if part.kind == Party.ACT:
		_cafe.stage.throw(_party.acts[part.id].throws, part.id)
	elif _party.about.moment.has("throws"):
		_cafe.stage.throw(_party.about.moment.throws)
	_join.pivot_offset = _join.size / 2.0
	_join.scale = PRESSED
	create_tween().tween_property(_join, "scale", Vector2.ONE, PRESS_TIME)


func _start(part: Dictionary) -> void:
	match part.kind:
		Party.MOMENT:
			_open_moment()
			return
		Party.ACT:
			_cafe.stage.start_act(part.id)
			_join.text = _party.acts[part.id].cheer
			told.emit("دلوقتي.. %s!" % _party.acts[part.id].name)
		Party.DANCE:
			_cafe.stage.dance()
			_cafe.cheer(DANCE_TIME)
			_dance_to_poem()
	if WORDS.has(part.kind):
		_join.text = JOIN_WORDS[part.kind]
		told.emit(WORDS[part.kind])


func _end(part: Dictionary) -> void:
	if part.kind == Party.ACT:
		_cafe.stage.end_act(part.id)
		_cafe.cheer(CHEER_TIME)


func _open_moment() -> void:
	_moment = MOMENT.instantiate()
	_moment.about = _party.about.moment
	add_child(_moment)
	_moment.open(_cafe)
	_moment.hit.connect(_celebrate)
	_moment.finished.connect(func(score: float) -> void:
		_moment.queue_free()
		_moment = null
		_party.finish_moment(score))


func _celebrate() -> void:
	_cafe.cheer(CHEER_TIME)
	if _party.about.moment.has("throws"):
		_cafe.stage.throw(_party.about.moment.throws)


func _dance_to_poem() -> void:
	if _party.about.has("poem"):
		create_tween().tween_callback(_recite).set_delay(BEFORE_POEM)


func _recite() -> void:
	if not _is_over:
		_sounds.recite()
		%Verses.text = _party.about.poem[1]
		%Poem.visible = true
		create_tween().tween_callback(%Poem.hide).set_delay(POEM_TIME)


func _show_goal(is_ours: bool) -> void:
	_cafe.stage.cheer_goal(is_ours, _party.goals)
	_cafe.cheer(CHEER_TIME * 2.0)
	var about: Dictionary = _party.about.match
	told.emit("%s\n%s %d، %s %d" % [OUR_GOAL if is_ours else THEIR_GOAL, about.ours, _party.goals.x, about.theirs, _party.goals.y])


func _close(_result: ShiftResult) -> void:
	_is_over = true
	%Poem.visible = false
