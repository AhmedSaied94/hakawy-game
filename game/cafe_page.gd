class_name CafePage
extends VBoxContainer
## The shelf where the whole café is rebuilt: a look into every stage, and the next one for sale.

signal bought

var _id := ""
## The stage in the window, counted from 0.
var _shown := -1

@onready var _preview: CafePreview = %Preview
@onready var _steps: HBoxContainer = %Steps
@onready var _buy: Button = %Buy
@onready var _name: LineEdit = %Name


func _ready() -> void:
	_buy.pressed.connect(bought.emit)
	_name.max_length = Progress.LONGEST_NAME
	_name.placeholder_text = SignLetters.NAME
	_name.text = Progress.cafe_name
	_name.text_submitted.connect(func(_text: String) -> void: _name.release_focus())
	_name.focus_exited.connect(_paint_sign)
	Progress.changed.connect(_refresh)


## Shows the next stage, or the last one when there is none left.
func show_upgrade(id: String) -> void:
	_id = id
	if _steps.get_child_count() == 0:
		_add_steps()
	look_at_stage(mini(_mine() + 1, Content.all.stages.size() - 1))


func look_at_stage(level: int) -> void:
	if level != _shown:
		_shown = level
		_show_cafe()
	_refresh()


func _show_cafe() -> void:
	_preview.show_stage(_shown, Content.place_picture(Content.all.places_in_order()[0], "night"))


## What the player wrote goes on the sign. Without anything the old name comes back.
func _paint_sign() -> void:
	if _name.text == Progress.cafe_name:
		return
	Progress.name_cafe(_name.text)
	_name.text = Progress.cafe_name
	if _shown >= 0:
		_show_cafe()


func _mine() -> int:
	return Progress.upgrades.get(_id, 0)


func _add_steps() -> void:
	var group := ButtonGroup.new()
	for level in Content.all.stages.size():
		var step := Button.new()
		step.name = str(level + 1)
		step.text = step.name
		step.tooltip_text = Content.stage(level).name
		step.toggle_mode = true
		step.button_group = group
		step.custom_minimum_size.y = 52
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		step.pressed.connect(look_at_stage.bind(level))
		_steps.add_child(step)


func _refresh() -> void:
	if _id.is_empty():
		return
	var mine := _mine()
	for level in _steps.get_child_count():
		var step: Button = _steps.get_child(level)
		step.set_pressed_no_signal(level == _shown)
		step.theme_type_variation = &"StepDone" if level <= mine else &"StepAhead"
	var stage := Content.stage(_shown)
	%Title.text = stage.name
	%Note.text = stage.note
	%Gain.text = Content.all.upgrades[_id].note if _shown > mine else ""
	%Tag.text = _tag(mine)
	_buy.text = _offer(mine)
	_buy.disabled = _shown != mine + 1 or not Progress.can_buy(_id, Content.all)


func _tag(mine: int) -> String:
	if _shown == mine:
		return "قهوتك دلوقتي"
	if _shown < mine:
		return "كانت كده"
	return "الجاية" if _shown == mine + 1 else "لسه بدري"


## What stands on the button: the price, or why there is none.
func _offer(mine: int) -> String:
	if _shown == mine:
		return "إنت قاعد فيها"
	if _shown < mine:
		return "قهوتك بقت أحسن منها"
	var upgrade := Content.all.upgrades[_id]
	var nights := (int(upgrade.nights[_shown - 1]) if upgrade.has("nights") else 0) - Progress.stars.size()
	if nights > 0:
		return "بعد %s" % ArabicCount.of(nights, "ليلة", "ليلتين", "ليالي")
	return "جدّد القهوة بـ %d ج" % upgrade.prices[_shown - 1] if _shown == mine + 1 else "جدّد اللي قبلها الأول"
