class_name ShopRow
extends PanelContainer
## Something the shop sells: its picture, what it is good for, its level and its price.

signal bought
## Something that is already bought goes up in the café, or comes down.
signal moved
## A tap beside the button.
signal picked

## A finger that moves further than this pulls the shelf.
const TAP_SIZE := 12.0
const DIMMED := Color(0.32, 0.3, 0.3)

## The row whose piece is in the window.
var is_picked := false:
	set(value):
		is_picked = value
		_refresh()

var _id := ""
var _pressed_at := Vector2.INF

@onready var _picture: TextureRect = %Picture
@onready var _title: Label = %Title
@onready var _note: Label = %Note
@onready var _level: LevelPips = %Level
@onready var _buy: Button = %Buy


func _ready() -> void:
	_buy.pressed.connect(func() -> void: (moved if _can_move() else bought).emit())
	Progress.changed.connect(_refresh)


func _gui_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_pressed_at = event.global_position
	elif _pressed_at.distance_to(event.global_position) < TAP_SIZE:
		picked.emit()


func show_upgrade(id: String, is_new := false) -> void:
	_id = id
	_picture.texture = Content.upgrade_picture(id)
	_title.text = Content.all.upgrades[id].name
	%New.visible = is_new
	_refresh()


func _refresh() -> void:
	var upgrade := Content.all.upgrades[_id]
	var price := Progress.price_of(_id, Content.all)
	var is_waiting := price > 0 and not Progress.is_for_sale(_id, Content.all)
	_note.text = _reason() if is_waiting else upgrade.note
	_level.visible = upgrade.prices.size() > 1
	_level.levels = upgrade.prices.size()
	_level.level = Progress.upgrades.get(_id, 0)
	_buy.text = "%d ج" % price if price > 0 else "كامل"
	_buy.disabled = not Progress.can_buy(_id, Content.all)
	_buy.theme_type_variation = &"BuyButton"
	if _can_move():
		_buy.text = "حطّها" if Progress.hidden.has(_id) else "شيلها"
		_buy.disabled = false
		_buy.theme_type_variation = &"PutButton"
	theme_type_variation = &"LockedRow" if is_waiting else &"BoardRow"
	if is_picked:
		theme_type_variation = &"PickedRow"
	_picture.self_modulate = DIMMED if is_waiting else Color.WHITE


## Only what makes the café pretty can be put away, once there is no more of it to buy. What is
## away comes back first, even when a new pack has more of it.
func _can_move() -> bool:
	var is_complete := Progress.price_of(_id, Content.all) < 0
	return Content.all.upgrades[_id].get("shelf") == ShopScreen.DECOR and (is_complete or Progress.hidden.has(_id))


## Why it cannot be bought yet, however rich the player is.
func _reason() -> String:
	var nights := Progress.nights_until(_id, Content.all)
	if nights > 0:
		return "ينزل الدكان بعد %s" % ArabicCount.of(nights, "ليلة", "ليلتين", "ليالي")
	var missing := Progress.missing_for(_id, Content.all)
	var other: String = Content.all.upgrades[missing[0]].name
	return "محتاج %s الأول" % other if missing[1] == 1 else "محتاج %s درجة %d" % [other, missing[1]]
