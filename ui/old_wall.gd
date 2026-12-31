@tool
class_name OldWall
extends Control
## Screen ground: the theme's wall colour under old, smoky, flaking paint.

const FLAKES := preload("res://art/ui/old/wall.webp")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func _draw() -> void:
	var wall := Rect2(Vector2.ZERO, size)
	draw_rect(wall, get_theme_color(&"mid", &"Palette"))
	draw_texture_rect(FLAKES, wall, true)
