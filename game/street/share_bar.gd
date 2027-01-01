class_name ShareBar
extends Control
## How the guests of the street are divided: the player's part on the right, the rival's on the
## left.

const EDGE := 3.0
const MARK := 4.0
const SECONDS := 0.9

## The rival's part, from 0 to 100.
var share := 50.0:
	set(value):
		share = value
		queue_redraw()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 24)


func _draw() -> void:
	var inside := Rect2(Vector2.ZERO, size).grow(-EDGE)
	var middle := inside.position.x + inside.size.x * share / 100.0
	draw_rect(Rect2(Vector2.ZERO, size), get_theme_color(&"ink", &"Palette"))
	draw_rect(inside, get_theme_color(&"badge", &"Palette"))
	draw_rect(Rect2(middle, inside.position.y, inside.end.x - middle, inside.size.y), get_theme_color(&"red", &"Palette"))
	if share > 0.0 and share < 100.0:
		draw_rect(Rect2(middle - MARK / 2.0, 0, MARK, size.y), get_theme_color(&"sun", &"Palette"))


## Moves there slowly enough to be seen.
func move_to(value: int) -> void:
	create_tween().tween_property(self, "share", float(value), SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
