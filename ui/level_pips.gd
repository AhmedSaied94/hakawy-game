@tool
class_name LevelPips
extends Control
## The level of something you can upgrade, as a row of pips.

const PIP := Vector2(20, 6)
const GAP := 4.0

@export_range(1, 8) var levels := 4:
	set(value):
		levels = value
		_refresh()
@export_range(0, 8) var level := 0:
	set(value):
		level = value
		_refresh()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh()


func _draw() -> void:
	for i in levels:
		# Right to left, like the text around it.
		var x := size.x - PIP.x - i * (PIP.x + GAP)
		var color := &"gold_light" if i < level else &"dark"
		draw_rect(Rect2(Vector2(x, 0), PIP), get_theme_color(color, &"Palette"))


func _refresh() -> void:
	custom_minimum_size = Vector2(levels * (PIP.x + GAP) - GAP, PIP.y)
	accessibility_name = "مستوى %d من %d" % [level, levels]
	queue_redraw()
