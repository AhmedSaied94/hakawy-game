@tool
class_name OrderBubble
extends Control
## The bubble over a table that says what the customer wants.

## WAITING: nobody took the order. TAKEN: it is on the rail. PAYING: they want the bill.
enum State { WAITING, TAKEN, PAYING }

const COIN := preload("res://art/icons/coin.png")
const MAX_ITEMS := 4
## Below this the ring and the bar turn to the alarm colour.
const HOT := 0.25
## The bar moves in this many steps, so the bubble is not redrawn every frame.
const STEPS := 100.0
## Icon size for one, two, and three or four items.
const ICON_SIZES: Array[float] = [29.0, 26.0, 23.0, 23.0]
const STAIN := Color(0.48, 0.26, 0.07, 0.35)

## Keys of the drinks in [constant CafeArt.DRINKS], four at most.
@export var drinks: PackedStringArray = ["tea"]:
	set(value):
		drinks = value.slice(0, MAX_ITEMS)
		_load_icons()
@export var state := State.WAITING:
	set(value):
		state = value
		_refresh()
## Patience left, from 1 (calm) to 0 (leaving).
@export_range(0.0, 1.0) var patience := 1.0:
	set(value):
		var shown := roundi(patience * STEPS)
		var was_hot := _is_hot()
		patience = clampf(value, 0.0, 1.0)
		if roundi(patience * STEPS) != shown or _is_hot() != was_hot:
			queue_redraw()
@export_range(1.0, 3.0) var zoom := 1.5:
	set(value):
		zoom = value
		_refresh()

var _icons: Array[Texture2D] = []
var _paper := StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_paper.set_corner_radius_all(12)
	_paper.shadow_color = Color(0.12, 0.02, 0.05, 0.4)
	_paper.shadow_size = 3
	_paper.shadow_offset = Vector2(0, 2)
	_load_icons()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * zoom)
	var box := Rect2(Vector2.ZERO, _box_size()).grow(-3)
	if state == State.PAYING:
		_draw_coin(box)
		return
	_draw_paper(box)
	_draw_drinks(box)
	if state == State.TAKEN:
		_draw_tick(box)
	else:
		_draw_patience(box)


func _box_size() -> Vector2:
	if state == State.PAYING or _icons.size() < 2:
		return Vector2(42, 42)
	return Vector2(66, 42) if _icons.size() == 2 else Vector2(66, 62)


func _load_icons() -> void:
	_icons.clear()
	for key in drinks:
		if CafeArt.DRINKS.has(key):
			_icons.append(CafeArt.drink_icon(key))
	_refresh()


func _refresh() -> void:
	custom_minimum_size = _box_size() * zoom
	queue_redraw()


func _is_hot() -> bool:
	return state == State.WAITING and patience < HOT


func _draw_paper(box: Rect2) -> void:
	var ring := &"bubble_ring"
	if state == State.TAKEN:
		ring = &"good"
	elif _is_hot():
		ring = &"alert"
	_paper.bg_color = get_theme_color(&"bubble", &"Palette")
	_paper.border_color = get_theme_color(ring, &"Palette")
	_paper.set_border_width_all(3 if _is_hot() else 2)
	draw_style_box(_paper, box)
	draw_arc(box.end - Vector2(11, 12), 7.0, 0.4, 5.6, 20, STAIN, 1.6, true)


func _draw_drinks(box: Rect2) -> void:
	var count := _icons.size()
	if count == 0:
		return
	var side := ICON_SIZES[count - 1]
	var columns := mini(count, 2)
	var rows := ceili(count / 2.0)
	for i in count:
		var row := i / 2
		var in_row := mini(columns, count - row * 2)
		var x := box.get_center().x + ((i % 2) - in_row / 2.0) * side
		var y := box.get_center().y - 2.0 + (row - rows / 2.0) * side
		draw_texture_rect(_icons[i], Rect2(x, y, side, side), false)


func _draw_patience(box: Rect2) -> void:
	var color := get_theme_color(&"alert" if _is_hot() else &"patience", &"Palette")
	var length := (box.size.x - 10.0) * patience
	# It empties toward the start of the line: the right.
	draw_rect(Rect2(box.end.x - 5.0 - length, box.end.y - 6.5, length, 3.0), color)


func _draw_tick(box: Rect2) -> void:
	var center := Vector2(box.position.x + 4.0, box.position.y + 4.0)
	draw_circle(center, 7.0, get_theme_color(&"good", &"Palette"), true, -1.0, true)
	var tick := PackedVector2Array([center + Vector2(-3, 0), center + Vector2(-0.8, 2.6), center + Vector2(3.4, -2.6)])
	draw_polyline(tick, Color.WHITE, 2.0, true)


func _draw_coin(box: Rect2) -> void:
	var center := box.get_center()
	draw_circle(center + Vector2(0, 2), 19.0, Color(0.12, 0.02, 0.05, 0.4), true, -1.0, true)
	draw_circle(center, 18.5, get_theme_color(&"cream", &"Palette"), true, -1.0, true)
	draw_circle(center, 16.0, get_theme_color(&"sun", &"Palette"), true, -1.0, true)
	draw_texture_rect(COIN, Rect2(center - Vector2(14, 14), Vector2(28, 28)), false)
