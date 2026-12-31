@tool
class_name Banknote
extends BaseButton
## A note of the café's own money, in the manner of Egyptian notes of the 1970s.
##
## Listen to [signal BaseButton.pressed] and read [member value].

const VALUES: Array[int] = [1, 5, 10, 20, 50, 100, 200]
const NOTE_SIZE := Vector2(112, 56)
const EDGE := 3.0

## Worth of the note in pounds.
@export_enum("1:1", "5:5", "10:10", "20:20", "50:50", "100:100", "200:200") var value := 5:
	set(new_value):
		if new_value not in VALUES:
			push_error("There is no %d pound note." % new_value)
			return
		value = new_value
		_show_value()

var _picture: Texture2D


func _init() -> void:
	custom_minimum_size = NOTE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	_show_value()


func _draw() -> void:
	if _picture == null:
		return
	var is_down := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	var face := Rect2(Vector2(0, EDGE if is_down else 0.0), size - Vector2(0, EDGE))
	if not is_down:
		draw_texture_rect(_picture, Rect2(Vector2(0, EDGE), face.size), false, Color(0, 0, 0, 0.4))
	draw_texture_rect(_picture, face, false, Color(1, 1, 1, 0.45) if disabled else Color.WHITE)
	# Only for the keyboard: a tap also takes focus, but hidden.
	if has_focus(true):
		draw_rect(face.grow(2), Color.WHITE, false, 3.0)


func _show_value() -> void:
	_picture = load("res://art/money/note_%d.webp" % value)
	accessibility_name = "%d جنيه" % value
	queue_redraw()
