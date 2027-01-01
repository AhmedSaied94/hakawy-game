@tool
class_name StationTile
extends BaseButton
## The hand-cut card that opens a table game. The icon sticks out above it.

const TILE_SIZE := Vector2(110, 118)
const ICON_RISE := 13.0
const ICON_SIDE := 82.0
const DISABLED_TINT := Color(1, 1, 1, 0.45)
const CHIPS := preload("res://art/ui/old/chips.webp")
const CHIP_TILE := 200.0
## Face, light, shade and edge of the plain card and of the tawla card.
const CARD: Array[Color] = [Color("ecd29a"), Color("f6e4ba"), Color("d3a263"), Color("8f5428")]
const TAWLA: Array[Color] = [Color("d98a35"), Color("ebb05c"), Color("b56022"), Color("7e330e")]
const FACE: PackedVector2Array = [Vector2(20, 7), Vector2(88, 1), Vector2(108, 35), Vector2(104, 86), Vector2(72, 110),
	Vector2(34, 110), Vector2(4, 86), Vector2(2, 37)]
const LIGHT: PackedVector2Array = [Vector2(20, 7), Vector2(88, 1), Vector2(108, 35), Vector2(86, 21), Vector2(26, 26), Vector2(2, 37)]
const SHADE: PackedVector2Array = [Vector2(34, 110), Vector2(4, 86), Vector2(24, 94), Vector2(74, 95), Vector2(104, 86), Vector2(72, 110)]

## One word.
@export var title := "دومينو":
	set(value):
		title = value
		accessibility_name = value
		queue_redraw()
@export var icon: Texture2D:
	set(value):
		icon = value
		queue_redraw()
## The orange card. Keep it for tawla.
@export var is_tawla := false:
	set(value):
		is_tawla = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = TILE_SIZE + Vector2(0, ICON_RISE)
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	accessibility_name = title


func _draw() -> void:
	var colors := TAWLA if is_tawla else CARD
	var is_down := get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	var tint := DISABLED_TINT if disabled else Color.WHITE
	var origin := Vector2((size.x - TILE_SIZE.x) / 2.0, ICON_RISE)
	# A see-through card would show its own edge from below, so it goes without.
	if not disabled:
		draw_set_transform(origin + Vector2(0, 5))
		draw_colored_polygon(FACE, colors[3])
	draw_set_transform(origin + Vector2(0, 3.0 if is_down else 0.0))
	draw_colored_polygon(FACE, colors[0] * tint)
	draw_colored_polygon(LIGHT, colors[1] * tint)
	draw_colored_polygon(SHADE, colors[2] * tint)
	_draw_chips(tint)
	if icon:
		draw_texture_rect(icon, Rect2((TILE_SIZE.x - ICON_SIDE) / 2.0, -ICON_RISE, ICON_SIDE, ICON_SIDE), false, tint)
	var font := get_theme_font(&"font", &"TileLabel")
	var ink := get_theme_color(&"font_color", &"TileLabel")
	draw_string(font, Vector2(0, 96), title, HORIZONTAL_ALIGNMENT_CENTER, TILE_SIZE.x, 23, ink * tint)
	# Only for the keyboard: a tap also takes focus, but hidden.
	if has_focus(true):
		var ring := FACE.duplicate()
		ring.append(FACE[0])
		draw_polyline(ring, Color.WHITE, 3.0, true)


func _draw_chips(tint: Color) -> void:
	var uvs := PackedVector2Array()
	for point in FACE:
		uvs.append(point / CHIP_TILE)
	draw_colored_polygon(FACE, Color(0.42, 0.2, 0.06, 0.4) * tint, uvs, CHIPS)
