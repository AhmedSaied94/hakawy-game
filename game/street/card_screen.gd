class_name CardScreen
extends TalkScreen
## Something that happens between two nights: a move of the rival, what came of an older answer,
## or somebody who wants to book the café. See [EveningCard].

signal left

## The street goes up, out from behind the words.
const LIFT := 2.1
## What is said on a card, by its key and the number of the line.
const RECORDING := "cards/%s-%d"

var card: EveningCard

var _line := -1


func _ready() -> void:
	Content.prepare_people(speakers_of(card.talk, card.choices), true)
	_show_place()
	%Title.text = card.title
	%Goal.visible = not card.about.is_empty()
	%Goal.text = "وقتها اخترت: «%s»" % card.about
	%Leave.visible = false
	%Skip.visible = card.is_question()
	%Skip.pressed.connect(_decide)
	Sounds.play("cheer" if card.key == Street.BEATEN else "paper")
	_next_line()


## What money, fame and guests an answer brings, in a few words.
static func sum_up(gain: Dictionary) -> String:
	var parts: PackedStringArray = []
	for part: Array in [["money", "%s ج", 1], ["fame", "السمعة %s", 1], ["street", "زباينك %s%%", -1]]:
		var amount := int(gain.get(part[0], 0)) * int(part[2])
		if amount:
			parts.append(part[1] % ShiftScreen.signed(amount))
	return "، ".join(parts)


func _show_place() -> void:
	var content := Content.all
	if card.is_booking() or not Progress.street.is_open(content, Progress.stars.size()):
		%Backdrop.texture = Content.place_picture(MapScreen.newest_open_place(), "night")
		return
	var street := StreetView.new()
	street.has_owners = false
	street.lift = LIFT
	street.set_anchors_preset(PRESET_FULL_RECT)
	%Backdrop.add_child(street)
	street.build(content.street, Progress.street.share, Progress.upgrades.get(Progress.CAFE, 0))


func _next_line() -> void:
	_line += 1
	if _line >= card.talk.size():
		_decide()
		return
	_say(card.talk[_line][0], card.talk[_line][1])
	_voice.stream = Content.recording(RECORDING % [card.key.replace(Street.BETWEEN, "-"), _line + 1])
	_voice.play()
	var is_last := _line == card.talk.size() - 1
	if is_last and not card.is_question():
		_offer(["تمام\n%s" % sum_up(card.gain)], func(_i: int) -> void: _close())
	else:
		_offer(["وبعدين؟"], func(_i: int) -> void: _next_line())


func _decide() -> void:
	%Skip.visible = false
	_voice.stop()
	_ask(card.question, card.choices, _choose)
	for i in card.choices.size():
		var costs := -int(card.choices[i].get("money", 0))
		(_buttons.get_child(i) as Button).disabled = costs > Progress.money


func _choose(choice: int) -> void:
	var answer: Dictionary = card.choices[choice]
	Progress.close_card(card, Content.all, choice)
	Sounds.play("coins" if answer.get("money", 0) else "tap")
	_say(answer.reply[0], answer.reply[1])
	%Goal.text = sum_up(answer)
	%Goal.visible = not %Goal.text.is_empty()
	_offer(["يلا بينا"], func(_i: int) -> void: left.emit())


func _close() -> void:
	Progress.close_card(card, Content.all)
	Sounds.play("win" if card.key == Street.BEATEN else "coins")
	left.emit()
