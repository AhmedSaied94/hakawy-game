class_name DrumRing
extends Control
## The ring that closes on the drum.

const DRUM_SHARE := 0.56

## 0 far away, 1 touching the drum.
var closeness := 0.0:
	set(value):
		closeness = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var smallest := size.x * DRUM_SHARE / 2.0
	draw_circle(size / 2.0, lerpf(size.x / 2.0 - 4.0, smallest, closeness), get_theme_color(&"alert", &"Palette"), false, 6.0, true)
