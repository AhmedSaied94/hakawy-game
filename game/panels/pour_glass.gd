class_name PourGlass
extends Control
## The tea glass that fills up, with the golden line to stop at.

const TEA := Color("b5441f")

## How full it is, and where to stop, from 0 to 1.
var level := 0.0:
	set(value):
		level = value
		queue_redraw()
var target := 0.6

## The narrow waist of a small tea glass: half its width at each height from the bottom.
const SHAPE := {0.0: 0.27, 0.12: 0.33, 0.35: 0.36, 0.6: 0.29, 0.8: 0.31, 1.0: 0.4}


func _draw() -> void:
	draw_colored_polygon(_outline(1.0), Color(get_theme_color(&"cream", &"Palette"), 0.25))
	if level > 0.01:
		draw_colored_polygon(_outline(level), TEA)
	var edge := _outline(1.0)
	edge.append(edge[0])
	draw_polyline(edge, get_theme_color(&"cream", &"Palette"), 4.0, true)
	var line := size.y * (1.0 - target)
	draw_dashed_line(Vector2(size.x * 0.04, line), Vector2(size.x * 0.96, line), get_theme_color(&"sun", &"Palette"), 5.0, 11.0)


## The glass up to a height.
func _outline(height: float) -> PackedVector2Array:
	var left: PackedVector2Array = []
	var right: PackedVector2Array = []
	for i in 25:
		var at := height * i / 24.0
		var half := _half_width(at) * size.x
		left.append(Vector2(size.x / 2.0 - half, size.y * (1.0 - at)))
		right.append(Vector2(size.x / 2.0 + half, size.y * (1.0 - at)))
	right.reverse()
	return left + right


func _half_width(at: float) -> float:
	var heights := SHAPE.keys()
	for i in range(1, heights.size()):
		if at <= heights[i]:
			var part := inverse_lerp(heights[i - 1], heights[i], at)
			return lerpf(SHAPE[heights[i - 1]], SHAPE[heights[i]], smoothstep(0.0, 1.0, part))
	return SHAPE[1.0]
