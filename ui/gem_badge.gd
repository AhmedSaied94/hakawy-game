@tool
class_name GemBadge
extends Control
## An eight-sided enamel badge for a power or a reward. It is not a button.

const SIDE := 48.0
const ICON_SIDE := 31.0
const CUT := 0.24
const CHIPS := preload("res://art/ui/old/chips.webp")
const CHIP_TILE := 200.0

@export var icon: Texture2D:
	set(value):
		icon = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2.ONE * SIDE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var red := get_theme_color(&"red", &"Palette")
	var shape := PackedVector2Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	for corner: Vector2 in [Vector2(CUT, 0), Vector2(1 - CUT, 0), Vector2(1, CUT), Vector2(1, 1 - CUT),
			Vector2(1 - CUT, 1), Vector2(CUT, 1), Vector2(0, 1 - CUT), Vector2(0, CUT)]:
		shape.append(corner * SIDE)
		colors.append(red.lightened(0.14).lerp(red.darkened(0.16), corner.y))
		uvs.append(corner * SIDE / CHIP_TILE)
	draw_polygon(shape, colors)
	draw_colored_polygon(shape, Color(0.17, 0.08, 0.06, 0.6), uvs, CHIPS)
	if icon:
		draw_texture_rect(icon, Rect2(Vector2.ONE * (SIDE - ICON_SIDE) / 2.0, Vector2.ONE * ICON_SIDE), false)
