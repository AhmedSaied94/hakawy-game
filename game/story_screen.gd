class_name StoryScreen
extends TalkScreen
## What is said before a night, and the player's choice.

signal left
signal finished(choice: int)

var night: Dictionary

var _line := -1
var _choice := 0

@onready var _backdrop: TextureRect = %Backdrop
@onready var _mood: Mood = %Mood


func _ready() -> void:
	# The café opens right after the story. Read its people while the player reads the words.
	Content.prepare_people(speakers_of(night.talk, night.choices), true)
	Content.prepare_people(CafeCrowd.who_may_come(ShiftSetup.from_night(night, 0, Content.all, 0, Progress.upgrades)))
	_backdrop.texture = Content.place_picture(night.place, night.time)
	_mood.kind = night.get("mood", "")
	%Title.text = night.title
	%Leave.pressed.connect(left.emit)
	%Skip.pressed.connect(_decide)
	_next_line()


func _next_line() -> void:
	_line += 1
	if _line >= night.talk.size():
		_decide()
		return
	_say(night.talk[_line][0], night.talk[_line][1])
	_voice.stream = Content.voice(night.id, _line)
	_voice.play()
	_offer(["وبعدين؟" if _line < night.talk.size() - 1 else "يلا بينا"], func(_i: int) -> void: _next_line())


func _decide() -> void:
	%Skip.visible = false
	_voice.stop()
	_ask(night.question, night.choices, _choose)


func _choose(choice: int) -> void:
	_choice = choice
	var reply: Array = night.choices[choice].reply
	_say(reply[0], reply[1])
	var setup := ShiftSetup.from_night(night, choice, Content.all, Progress.losses.get(night.id, 0), Progress.upgrades)
	%Goal.text = "هدف الليلة: %s" % setup.goal_sentence()
	%Goal.visible = true
	_offer(["افتح الباب"], func(_i: int) -> void: finished.emit(_choice))
