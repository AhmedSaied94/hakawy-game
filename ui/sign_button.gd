@tool
class_name SignButton
extends Button
## A button whose painted lettering is chipped, like an old enamel sign.
##
## Works with any baladi button style. The chips take the colour of the paint
## under the letters, so nothing has to be set by hand.

const CHIPS := preload("res://art/ui/old/chips.webp")
const CHIP_SCALE := 0.4
const CHIP_STRENGTH := 0.5


func _draw() -> void:
	if disabled:
		return
	var paint := get_theme_stylebox(_paint_name()) as AgedBox
	if paint == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * CHIP_SCALE)
	# Stay inside the painted line, so the chips never spill over the edge.
	var inner := Rect2(Vector2(0, paint.push), size).grow(-paint.wear_border * 0.5)
	draw_texture_rect(
		CHIPS, Rect2(inner.position / CHIP_SCALE, inner.size / CHIP_SCALE), true,
		Color(paint.ground, CHIP_STRENGTH)
	)


func _paint_name() -> StringName:
	match get_draw_mode():
		DRAW_PRESSED, DRAW_HOVER_PRESSED:
			return &"pressed"
		DRAW_HOVER:
			return &"hover"
	return &"normal"
