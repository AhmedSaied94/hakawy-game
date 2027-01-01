class_name StoryScreen
extends Control
## What is said before a night, and the player's choice.

signal left
signal finished(choice: int)

const LETTERS_PER_SECOND := 26.0

var night: Dictionary

var _line := -1
var _choice := 0
var _typing: Tween

@onready var _backdrop: TextureRect = %Backdrop
@onready var _mood: Mood = %Mood
@onready var _speaker: PersonStage = %Speaker
@onready var _who: Label = %Who
@onready var _words: Label = %Words
@onready var _buttons: VBoxContainer = %Buttons
@onready var _voice: AudioStreamPlayer = %Voice


func _ready() -> void:
	# The café opens right after the story. Read its people while the player reads the words.
	Content.prepare_people(_speakers(), true)
	Content.prepare_people(CafeCrowd.who_may_come(ShiftSetup.from_night(night, 0, Content.all, 0, Progress.upgrades)))
	_backdrop.texture = Content.place_picture(night.place, night.time)
	_mood.kind = night.get("mood", "")
	%Title.text = night.title
	%Leave.pressed.connect(left.emit)
	%Skip.pressed.connect(_ask)
	_next_line()


func _process(_delta: float) -> void:
	_speaker.is_talking = _voice.playing or (_typing != null and _typing.is_running())


func _gui_input(event: InputEvent) -> void:
	# A tap anywhere shows the whole line at once.
	if event is InputEventMouseButton and event.pressed and _typing:
		_typing.kill()
		_words.visible_ratio = 1.0


func _speakers() -> PackedStringArray:
	var names: PackedStringArray = ["boss"]
	for line: Array in night.talk + night.choices.map(func(choice: Dictionary) -> Array: return choice.reply):
		names.append(line[0])
	return names


func _next_line() -> void:
	_line += 1
	if _line >= night.talk.size():
		_ask()
		return
	_say(night.talk[_line][0], night.talk[_line][1])
	_voice.stream = Content.voice(night.id, _line)
	_voice.play()
	_offer(["وبعدين؟" if _line < night.talk.size() - 1 else "يلا بينا"], func(_i: int) -> void: _next_line())


func _ask() -> void:
	%Skip.visible = false
	_voice.stop()
	_speaker.show_person("boss")
	_who.text = "القرار ليك"
	_type(night.question)
	var answers := []
	for choice: Dictionary in night.choices:
		answers.append("%s\n%s" % [choice.text, choice.note])
	_offer(answers, _choose)


func _choose(choice: int) -> void:
	_choice = choice
	var reply: Array = night.choices[choice].reply
	_say(reply[0], reply[1])
	var setup := ShiftSetup.from_night(night, choice, Content.all, Progress.losses.get(night.id, 0), Progress.upgrades)
	%Goal.text = "هدف الليلة: %s" % setup.goal_sentence()
	%Goal.visible = true
	_offer(["افتح الباب"], func(_i: int) -> void: finished.emit(_choice))


func _say(who: String, words: String) -> void:
	_speaker.show_person(who)
	_who.text = Content.person_name(who)
	_type(words)


func _type(words: String) -> void:
	_words.text = words
	_words.visible_ratio = 0.0
	if _typing:
		_typing.kill()
	_typing = create_tween()
	_typing.tween_property(_words, "visible_ratio", 1.0, words.length() / LETTERS_PER_SECOND)


func _offer(texts: Array, on_press: Callable) -> void:
	for button in _buttons.get_children():
		button.queue_free()
	for i in texts.size():
		var button := SignButton.new()
		button.text = texts[i]
		button.theme_type_variation = &"SecondButton" if i else &""
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(on_press.bind(i))
		_buttons.add_child(button)
