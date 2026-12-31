@tool
class_name WallSwitch
extends CheckButton
## A 1980s wall light switch for one on/off setting.
##
## Put the setting's name in [member Button.text] and use the baladi theme.
## The whole row can be tapped, and the state is also written as a word.

const ON_TEXT := "شغّال"
const OFF_TEXT := "مطفي"
const PLATE_WIDTH := 60.0
const WORD_WIDTH := 56.0

var _word := Label.new()


func _ready() -> void:
	_word.name = "Word"
	_word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Godot mirrors these offsets by itself in a right-to-left layout.
	_word.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_word.offset_left = -PLATE_WIDTH - WORD_WIDTH
	_word.offset_right = -PLATE_WIDTH
	add_child(_word, false, Node.INTERNAL_MODE_FRONT)
	toggled.connect(_show_state)
	_show_state(button_pressed)


func _show_state(is_on: bool) -> void:
	_word.text = ON_TEXT if is_on else OFF_TEXT
	_word.theme_type_variation = &"SwitchWordOn" if is_on else &"SwitchWordOff"
