class_name JoyBar
extends Control
## How much everyone enjoys a big night, and how much is needed for one, two and three stars.

const STAR := preload("res://art/icons/star.png")
const STAR_OFF := preload("res://art/icons/star_off.png")
const STAR_SIZE := 30.0
const HEIGHT := 12.0
## Every bit of joy can be seen, but it does not jump.
const PACE := 60.0

## From 0 to 100.
var joy := 0.0

var _shown := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, STAR_SIZE)
	# It fills towards the left, like everything here that is read.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	if _shown != joy:
		_shown = move_toward(_shown, joy, PACE * delta)
		queue_redraw()


func _draw() -> void:
	var well := Rect2(0, (size.y - HEIGHT) / 2.0, size.x, HEIGHT)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(HEIGHT / 2.0))
	box.bg_color = Color(get_theme_color(&"dark", &"Palette"), 0.85)
	draw_style_box(box, well)
	box.bg_color = get_theme_color(&"sun", &"Palette")
	var width := size.x * _shown / 100.0
	if width >= HEIGHT:
		draw_style_box(box, Rect2(size.x - width, well.position.y, width, HEIGHT))
	for wanted in Party.STARS:
		var middle := Vector2(size.x * (1.0 - wanted / 100.0), size.y / 2.0)
		draw_texture_rect(STAR if _shown >= wanted else STAR_OFF, Rect2(middle - Vector2.ONE * STAR_SIZE / 2.0, Vector2.ONE * STAR_SIZE), false)
