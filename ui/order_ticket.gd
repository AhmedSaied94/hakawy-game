@tool
class_name OrderTicket
extends Control
## The slip on the rail that shows what the kitchen is making.

const SLIP := preload("res://art/ui/old/ticket.webp")
const SLIP_SIZE := Vector2(34, 38)
const ICON_SIZE := 27.0
const TILT := 1.5
## The fill moves in this many steps, so the slip is not redrawn every frame.
const STEPS := 100.0
const FILL := Color(0.85, 0.54, 0.21, 0.6)

## Key of the drink in [constant CafeArt.DRINKS].
@export var drink := "tea":
	set(value):
		drink = value
		_icon = CafeArt.drink_icon(drink) if CafeArt.DRINKS.has(drink) else null
		queue_redraw()
## How many. The number shows from two up.
@export_range(1, 9) var count := 1:
	set(value):
		count = value
		queue_redraw()
## Being made now: the slip gets a gold ring and fills up with [member progress].
@export var is_brewing := false:
	set(value):
		is_brewing = value
		queue_redraw()
@export_range(0.0, 1.0) var progress := 0.0:
	set(value):
		var shown := roundi(progress * STEPS)
		progress = clampf(value, 0.0, 1.0)
		if roundi(progress * STEPS) != shown:
			queue_redraw()
@export_range(1.0, 3.0) var zoom := 1.5:
	set(value):
		zoom = value
		custom_minimum_size = SLIP_SIZE * zoom
		queue_redraw()

var _icon: Texture2D = CafeArt.drink_icon("tea")


func _init() -> void:
	custom_minimum_size = SLIP_SIZE * zoom
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# The slip leans by its place on the rail, and that changes when another one leaves.
	item_rect_changed.connect(queue_redraw)


func _draw() -> void:
	# Neighbours lean to opposite sides, like slips on a real rail.
	var lean := TILT if get_index() % 2 else -TILT
	draw_set_transform(size / 2.0, deg_to_rad(lean), Vector2.ONE * zoom)
	var slip := Rect2(-SLIP_SIZE / 2.0, SLIP_SIZE)
	draw_texture_rect(SLIP, slip, false)
	if is_brewing:
		var height := (SLIP_SIZE.y - 3.0) * progress
		draw_rect(Rect2(slip.position.x + 1.5, slip.end.y - 1.5 - height, SLIP_SIZE.x - 3.0, height), FILL)
		draw_rect(slip.grow(0.5), get_theme_color(&"gold_light", &"Palette"), false, 2.0)
	if _icon:
		draw_texture_rect(_icon, Rect2(Vector2(-ICON_SIZE / 2.0, -ICON_SIZE / 2.0 + 2.5), Vector2.ONE * ICON_SIZE), false)
	if count > 1:
		_draw_count(slip.end)


func _draw_count(corner: Vector2) -> void:
	var center := corner - Vector2(7, 7)
	draw_circle(center, 7.0, get_theme_color(&"badge", &"Palette"), true, -1.0, true)
	var font := get_theme_font(&"font", &"Badge")
	draw_string(font, center + Vector2(-7, 4.5), str(count), HORIZONTAL_ALIGNMENT_CENTER, 14, 12, Color.WHITE)
