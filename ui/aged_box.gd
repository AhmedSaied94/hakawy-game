@tool
class_name AgedBox
extends StyleBox
## A flat coat of paint with a wear texture on top: chips, rust, grime, scratches.
##
## The texture holds only the wear, so one texture serves every colour theme:
## change [member ground] and [member edge] and nothing else.
## Do not draw it after [method CanvasItem.draw_set_transform]: it resets the transform.

## The wear textures are drawn at twice their size on screen.
const TEXTURE_SCALE := 2.0

## Colour of the paint. Leave it transparent for paper, which brings its own.
@export var ground := Color.TRANSPARENT:
	set(value):
		ground = value
		emit_changed()
## Colour of the hard edge under the box.
@export var edge := Color.TRANSPARENT:
	set(value):
		edge = value
		emit_changed()
## Height of the hard edge.
@export var edge_height := 0.0:
	set(value):
		edge_height = value
		emit_changed()
## How far the box is pushed down onto its edge, for a pressed button.
@export var push := 0.0:
	set(value):
		push = value
		emit_changed()
## Corner radii: top left, top right, bottom right, bottom left.
@export var corners := Vector4(14, 11, 15, 10):
	set(value):
		corners = value
		emit_changed()
## Nine-patch with the wear.
@export var wear: Texture2D:
	set(value):
		wear = value
		emit_changed()
## Width of the wear texture's border on screen.
@export var wear_border := 20.0:
	set(value):
		wear_border = value
		emit_changed()
## Tint of the wear texture. Darker than white for a hovered or disabled box.
@export var wear_tint := Color.WHITE:
	set(value):
		wear_tint = value
		emit_changed()


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var face := Rect2(rect.position + Vector2(0, push), rect.size)
	if edge.a > 0.0 and edge_height > push:
		_draw_paint(to_canvas_item, Rect2(rect.position + Vector2(0, edge_height), rect.size), edge)
	if ground.a > 0.0:
		_draw_paint(to_canvas_item, face, ground)
	if wear:
		_draw_wear(to_canvas_item, face)


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow_side(SIDE_BOTTOM, maxf(edge_height, push))


func _draw_paint(item: RID, rect: Rect2, color: Color) -> void:
	var paint := StyleBoxFlat.new()
	paint.bg_color = color
	paint.corner_radius_top_left = int(corners.x)
	paint.corner_radius_top_right = int(corners.y)
	paint.corner_radius_bottom_right = int(corners.z)
	paint.corner_radius_bottom_left = int(corners.w)
	paint.draw(item, rect)


func _draw_wear(item: RID, rect: Rect2) -> void:
	var margin := Vector2.ONE * wear_border * TEXTURE_SCALE
	var source := Rect2(Vector2.ZERO, wear.get_size())
	RenderingServer.canvas_item_add_set_transform(
		item, Transform2D(0.0, Vector2.ONE / TEXTURE_SCALE, 0.0, rect.position)
	)
	RenderingServer.canvas_item_add_nine_patch(
		item, Rect2(Vector2.ZERO, rect.size * TEXTURE_SCALE), source, wear.get_rid(), margin, margin,
		RenderingServer.NINE_PATCH_TILE_FIT, RenderingServer.NINE_PATCH_TILE_FIT, true, wear_tint
	)
	RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)
