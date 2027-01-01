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
	_offer(["وبعدين؟" if _line < night.talk.size() - 1 else "يلا بينا"], func(_i: int) -> void: _next_line())


func _decide() -> void:
	%Skip.visible = false
	_ask(night.question, night.choices, _choose)


func _choose(choice: int) -> void:
	_choice = choice
	var reply: Array = night.choices[choice].reply
	_say(reply[0], reply[1])
	var setup := ShiftSetup.from_night(night, choice, Content.all, Progress.losses.get(night.id, 0), Progress.upgrades)
	%Goal.text = "هدف الليلة: %s" % setup.goal_sentence()
	%Goal.visible = true
	_look_at_shelves(setup)


## Is there enough for the night? Zika sees to it himself, if he was asked to.
func _look_at_shelves(setup: ShiftSetup) -> void:
	var goods: Dictionary = setup.content.accounts.get("goods", {})
	var missing := StockRoom.missing_for(setup, Progress.accounts)
	if missing.is_empty() or StockRoom.zika_goes(Progress, setup):
		_offer(["افتح الباب"], func(_i: int) -> void: finished.emit(_choice))
		return
	var price := StockRoom.price_of(missing, goods)
	var names := missing.keys().map(func(good: String) -> String: return goods[good].label)
	%Goal.text += "\nناقص في المخزن: %s" % "، ".join(names)
	_offer(["كمّل الناقص، %d ج" % price, "افتح الباب من غيره"], func(answer: int) -> void:
		if answer == 0:
			StockRoom.buy(Progress, missing, goods)
			Sounds.play("coins")
		finished.emit(_choice))
	(_buttons.get_child(0) as Button).disabled = price > Progress.money
