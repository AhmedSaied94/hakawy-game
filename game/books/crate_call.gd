class_name CrateCall
extends CenterContainer
## Sends the boy to the merchant in the middle of a night, when something is nearly gone.

signal told(words: String)

var _shift: Shift
var _pantry: Pantry
var _goods: Dictionary
## What the packs say about the drinks of this night.
var _drinks: Array = []
var _was_warned := false

@onready var _key: Button = %Key


func _ready() -> void:
	visible = false
	_key.pressed.connect(_send)


## Only whoever buys the goods runs out of them.
func watch(shift: Shift) -> void:
	_shift = shift
	_pantry = shift.setup.pantry
	if _pantry == null:
		return
	var content := shift.setup.content
	_goods = content.accounts.goods
	_drinks = shift.offered().map(func(drink: String) -> Dictionary: return content.drinks[drink])
	_pantry.ran_out.connect(_ran_out)
	_pantry.arrived.connect(func() -> void:
		Sounds.play("open")
		told.emit("البضاعة وصلت!"))
	_pantry.changed.connect(_refresh)
	shift.guest_paid.connect(func(_guest: Guest, _table: int, _tip: int) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	var is_coming := _pantry.way_left >= 0.0
	var missing := _pantry.nearly_out(_drinks)
	visible = is_coming or not missing.is_empty()
	_key.disabled = is_coming
	if is_coming:
		_key.text = "الواد في السكة"
	elif missing:
		var names := Array(missing).map(func(good: String) -> String: return _goods[good].label)
		var price := _pantry.price_of_hurry(_drinks)
		_key.text = "هات %s بسرعة، %d ج" % [" و".join(names), price]
		# It is paid when the night is over, out of what it brings.
		_key.disabled = _pantry.owed + price > Progress.money + _shift.money


func _send() -> void:
	_pantry.send(_drinks)
	Sounds.play("motor")


func _ran_out(good: String) -> void:
	told.emit("%s خلص!" % _goods[good].name)
	if not _was_warned:
		_was_warned = true
		BookTalk.say("ran_out")
