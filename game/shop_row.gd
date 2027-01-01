class_name ShopRow
extends PanelContainer
## Something the shop sells: its picture, what it is good for, its level and its price.

signal bought

const DIMMED := Color(0.32, 0.3, 0.3)

var _id := ""

@onready var _picture: TextureRect = %Picture
@onready var _title: Label = %Title
@onready var _note: Label = %Note
@onready var _level: LevelPips = %Level
@onready var _buy: Button = %Buy


func _ready() -> void:
	_buy.pressed.connect(bought.emit)
	Progress.changed.connect(_refresh)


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
	theme_type_variation = &"LockedRow" if is_waiting else &"BoardRow"
	_picture.self_modulate = DIMMED if is_waiting else Color.WHITE


## Why it cannot be bought yet, however rich the player is.
func _reason() -> String:
	var nights := Progress.nights_until(_id, Content.all)
	if nights > 0:
		return "ينزل الدكان بعد %s" % ArabicCount.of(nights, "ليلة", "ليلتين", "ليالي")
	var missing := Progress.missing_for(_id, Content.all)
	var other: String = Content.all.upgrades[missing[0]].name
	return "محتاج %s الأول" % other if missing[1] == 1 else "محتاج %s درجة %d" % [other, missing[1]]
