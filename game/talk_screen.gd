class_name TalkScreen
extends Control
## Somebody stands there and talks, letter by letter, over the buttons with the player's answers.

const LETTERS_PER_SECOND := 26.0

var _typing: Tween
## The words are only written: nobody is saying them.
var _is_told := false

@onready var _speaker: PersonStage = %Speaker
@onready var _who: Label = %Who
@onready var _words: Label = %Words
@onready var _buttons: VBoxContainer = %Buttons
@onready var _voice: AudioStreamPlayer = %Voice


func _process(_delta: float) -> void:
	_speaker.is_talking = _voice.playing or (_typing != null and _typing.is_running() and not _is_told)


func _gui_input(event: InputEvent) -> void:
	# A tap anywhere shows the whole line at once.
	if event is InputEventMouseButton and event.pressed and _typing:
		_typing.kill()
		_words.visible_ratio = 1.0


## Everybody who says something: [param talk] is [[who, words], ...], and every choice has a reply.
static func speakers_of(talk: Array, choices: Array) -> PackedStringArray:
	var names: PackedStringArray = ["boss"]
	for line: Array in talk + choices.map(func(choice: Dictionary) -> Array: return choice.reply):
		names.append(line[0])
	return names


## Somebody says this, and is heard if it was ever recorded.
func _say(who: String, words: String) -> void:
	_is_told = false
	_speaker.show_person(who)
	_who.text = Content.person_name(who)
	_type(words)
	_voice.stream = Content.line(who, words)
	_voice.play()


## Something the player has to know. Nobody says it, the owner of the café only stands there.
func _tell(title: String, words: String) -> void:
	_is_told = true
	_voice.stop()
	_speaker.show_person("boss")
	_who.text = title
	_type(words)


## Lets the player decide. The owner of the café waits for it.
func _ask(question: String, choices: Array, on_press: Callable) -> void:
	_tell("القرار ليك", question)
	_offer(choices.map(func(choice: Dictionary) -> String: return "%s\n%s" % [choice.text, choice.note]), on_press)


func _type(words: String) -> void:
	_words.text = words
	_words.visible_ratio = 0.0
	if _typing:
		_typing.kill()
	_typing = create_tween()
	_typing.tween_property(_words, "visible_ratio", 1.0, words.length() / LETTERS_PER_SECOND)


func _offer(texts: Array, on_press: Callable) -> void:
	for button in _buttons.get_children():
		_buttons.remove_child(button)
		button.queue_free()
	for i in texts.size():
		var button := SignButton.new()
		button.text = texts[i]
		button.theme_type_variation = &"SecondButton" if i else &""
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(on_press.bind(i))
		_buttons.add_child(button)
