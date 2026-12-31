@tool
class_name PickCard
extends Button
## A paper card in a grid of choices. The picked one turns golden and gets a grease-pencil ring.
##
## Put the cards of one grid in the same [ButtonGroup].

const RING_WIDTH := 3.0
const RING_POINTS := 56


func _init() -> void:
	theme_type_variation = &"PickCard"
	toggle_mode = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	if button_pressed:
		draw_polyline(_ring(), get_theme_color(&"selected", &"Palette"), RING_WIDTH, true)


## A rounded box drawn by hand: it wobbles, and its ends pass each other.
func _ring() -> PackedVector2Array:
	var points := PackedVector2Array()
	var center := size / 2.0
	for i in RING_POINTS + 4:
		var angle := TAU * i / RING_POINTS - 1.9
		var reach := center - Vector2.ONE * (4.0 + 1.6 * sin(angle * 3.0) + i * 0.04)
		var direction := Vector2(cos(angle), sin(angle))
		points.append(center + _square(direction) * reach)
	return points


## Pushes a circle out toward a square with round corners.
func _square(direction: Vector2) -> Vector2:
	return direction.sign() * Vector2(pow(absf(direction.x), 0.42), pow(absf(direction.y), 0.42))
