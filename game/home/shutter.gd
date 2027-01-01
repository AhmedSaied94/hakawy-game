class_name Shutter
extends Node3D
## The iron shutter in front of the café, with the name of the game on it. It rolls up when the
## game starts. The picture that is shown while the game loads looks the same: see
## tools/splash_picture.gd.

const SIZE := Vector2(4.3, 2.72)
const SLAT := 0.085
const SLAT_DEEP := 0.022
const POINTS_PER_SLAT := 4
const BAR := 0.12
const SHADER := preload("res://game/home/shutter.gdshader")
const PAINT := preload("res://art/room/shutter.webp")
const LETTERS := preload("res://art/room/shutter_name.webp")

## How far it is rolled up, from 0 to 1.
var lifted := 0.0:
	set(value):
		lifted = value
		_sheet.position.y = value * SIZE.y
		visible = value < 1.0

var _sheet := Node3D.new()


func _init() -> void:
	var iron := MeshInstance3D.new()
	iron.mesh = _slats()
	iron.material_override = _paint()
	_sheet.add_child(iron)
	var bar := MeshInstance3D.new()
	bar.mesh = _lower_bar()
	_sheet.add_child(bar)
	add_child(_sheet)
	var shapes := Shapes.new()
	for side: float in [-1.0, 1.0]:
		shapes.box(CafePaint.wood, Vector3(0.14, SIZE.y, 0.16), Vector3((SIZE.x / 2.0 + 0.05) * side, SIZE.y / 2.0, 0))
	shapes.box(CafePaint.dark_wood, Vector3(SIZE.x + 0.3, 0.16, 0.24), Vector3(0, SIZE.y + 0.07, 0.02))
	var frame := MeshInstance3D.new()
	frame.mesh = shapes.build()
	add_child(frame)


static func _paint() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter("paint", PAINT)
	paint.set_shader_parameter("letters", LETTERS)
	paint.set_shader_parameter("roller", SIZE.y)
	return paint


## Round slats, one over the other.
static func _slats() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := ceili((SIZE.y - BAR) / SLAT) * POINTS_PER_SLAT
	for row in rows + 1:
		var part := fmod(float(row) / POINTS_PER_SLAT, 1.0)
		# Each slat starts and ends deep, with a sharp line between two of them.
		var depth := sin(part * PI) * SLAT_DEEP
		var slope := cos(part * PI) * SLAT_DEEP * PI / SLAT
		for side: float in [-0.5, 0.5]:
			tool.set_normal(Vector3(0, -slope, 1).normalized())
			tool.add_vertex(Vector3(side * SIZE.x, BAR + row * SLAT / POINTS_PER_SLAT, depth))
	for row in rows:
		var first := row * 2
		for index: int in [first, first + 2, first + 1, first + 1, first + 2, first + 3]:
			tool.add_index(index)
	return tool.commit()


static func _lower_bar() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.box(CafePaint.tin, Vector3(SIZE.x, BAR, 0.06), Vector3(0, BAR / 2.0, 0))
	WayStop.add_padlock(shapes, Vector3(0, 0.22, 0.1))
	for x: float in [-0.5, 0.5]:
		shapes.box(CafePaint.iron, Vector3(0.18, 0.035, 0.07), Vector3(x, 0.19, 0.05))
	return shapes.build()
