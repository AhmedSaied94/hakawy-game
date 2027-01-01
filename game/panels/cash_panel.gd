class_name CashPanel
extends PanelContainer
## The guest pays with a big note. The player gives the change, note by note.

## [param tip_share] is what is left of the tip after how the change was given.
signal paid(tip_share: float)

const CHANGE_NOTES: Array[int] = [1, 5, 10, 20, 50, 100]
const PAID_WITH: Array[int] = [20, 50, 100, 200]
const TIP_IF_RIGHT := 1.25
const TIP_IF_WRONG := 0.3
## How often they pay with the smallest note that will do.
const SMALL_NOTE_CHANCE := 0.7

var guest: Guest

var _given := 0
var _change := 0
var _was_wrong := false


func _ready() -> void:
	var note := _pick_note()
	var count := floori(float(guest.bill) / note) + 1
	_change = note * count - guest.bill
	%Portrait.texture = Content.person_picture(guest.who)
	%Name.text = Content.person_name(guest.who)
	%Words.text = "الحساب عليّا النهارده!" if guest.friends else "حسابي كام يا ريس؟"
	%Bill.text = "الحساب: %d ج" % guest.bill
	for i in count:
		_add_note(%Paid, note, Vector2(84, 42)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for value in CHANGE_NOTES:
		_add_note(%Notes, value, Vector2(136, 68)).pressed.connect(_give.bind(value))
	%Clear.pressed.connect(_clear)
	_show_given()


func _pick_note() -> int:
	var enough := PAID_WITH.filter(func(value: int) -> bool: return value > guest.bill)
	if enough.is_empty():
		return PAID_WITH[-1]
	return enough[0] if enough.size() == 1 or randf() < SMALL_NOTE_CHANCE else enough[1]


func _add_note(to: Control, value: int, note_size: Vector2) -> Banknote:
	var note := Banknote.new()
	note.value = value
	note.custom_minimum_size = note_size
	to.add_child(note)
	return note


func _give(value: int) -> void:
	_given += value
	if _given > _change:
		_was_wrong = true
		_given = 0
		%Hint.text = "كتير! ابدأ من الأول"
	_show_given()
	if _given == _change:
		paid.emit(TIP_IF_WRONG if _was_wrong else TIP_IF_RIGHT)


## The numbers of the lesson about change: the bill, what was paid, and what is left to give.
func sums() -> Array:
	return [guest.bill, guest.bill + _change, _change - _given]


## The middle of the biggest note that is not too much.
func next_note() -> Vector2:
	var best: Control = %Notes.get_child(0)
	for note: Banknote in %Notes.get_children():
		if note.value <= _change - _given:
			best = note
	return best.get_global_rect().get_center()


func _clear() -> void:
	_given = 0
	_show_given()


func _show_given() -> void:
	%Given.text = "الباقي في إيدك: %d ج" % _given
