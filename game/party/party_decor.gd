class_name PartyDecor
extends Node3D
## Paper, cloth and balloons for a big night, in its own colours. The café gets a banner and a
## string of flags from its owner. The rest is for whoever paid for the decoration.
##
## Everything is measured from the middle of the [PartyStage], with the guests at +z.

const CLOTH_SIZE := Vector2(3.5, 0.6)
## Over whoever is on the stage, on a cord from wall to wall.
const CLOTH_PLACE := Vector3(0, 2.86, -1.3)
const CLOTH_LETTERS := 3.05
const CLOTH_EDGE := 0.045
const FLAG_HEIGHT := 0.26
const FLAG_WIDTH := 0.12
const FLAGS_EVERY := 0.42
const STRING_HEIGHT := 3.25
const SAG := 0.42
const STRING_STEPS := 12
## Where the strings of flags hang: behind the banner, and over the guests where they hide nobody
## on the stage. The first one is always there.
const STRINGS: Array[float] = [-1.5, 6.4, 9.1]
const BUNCH: PackedVector3Array = [
	Vector3(-0.34, 0.62, 0), Vector3(-0.17, 0.84, 0.06), Vector3(0.05, 0.66, 0.16), Vector3(0.14, 0.92, -0.05), Vector3(0.34, 0.66, 0),
]
const BALLOON := 0.15

var _colors: Array[Color] = []


## [param is_full] is for everything that was paid for.
func _init(party: Dictionary, is_full: bool) -> void:
	for color: String in party.colors:
		_colors.append(Color.html(color))
	var shapes := Shapes.new()
	_hang_cloth(shapes, party.banner)
	for i in STRINGS.size() if is_full else 1:
		_hang_flags(shapes, STRINGS[i], i)
	if is_full:
		for side: float in [-1.0, 1.0]:
			_tie_balloons(shapes, Vector3(2.45 * side, 2.55, CLOTH_PLACE.z), 1.0, 0)
			_tie_balloons(shapes, Vector3(4.2 * side, 1.5, 1.7), 1.25, 1)
			_tie_balloons(shapes, Vector3(4.2 * side, 1.5, 4.8), 1.15, 2)
			_tie_balloons(shapes, Vector3(4.2 * side, 1.5, 7.9), 1.15, 3)
	var all := MeshInstance3D.new()
	all.mesh = shapes.build()
	add_child(all)


func _hang_cloth(shapes: Shapes, words: String) -> void:
	var middle := CLOTH_PLACE
	var half := CafeRoom.WIDTH / 2.0
	shapes.pipe(CafePaint.iron, [Vector3(-half, 0.38, 0), Vector3(0, 0.28, 0), Vector3(half, 0.38, 0)], 0.01, middle, Vector3.ZERO, 3)
	shapes.box(CafePaint.cream, Vector3(CLOTH_SIZE.x, CLOTH_SIZE.y, 0.02), middle)
	for side: float in [-1.0, 1.0]:
		shapes.box(CafePaint.red, Vector3(CLOTH_SIZE.x, CLOTH_EDGE, 0.03), middle + Vector3(0, (CLOTH_SIZE.y - CLOTH_EDGE) / 2.0 * side, 0))
		shapes.ball(CafePaint.brass, 0.05, middle + Vector3(CLOTH_SIZE.x / 2.0 * side, CLOTH_SIZE.y / 2.0, 0))
	var letters := SignLetters.new(words, CLOTH_LETTERS, Color("93302f"), Color("f2e4c8"))
	letters.position = middle + Vector3(0, 0.01, 0.03)
	add_child(letters)


## From wall to wall. Every flag is a flat paper cone in the next colour.
func _hang_flags(shapes: Shapes, z: float, first: int) -> void:
	var half := CafeRoom.WIDTH / 2.0
	var line: PackedVector3Array = []
	for i in STRING_STEPS + 1:
		line.append(_on_string(float(i) / STRING_STEPS, half, z))
	shapes.pipe(CafePaint.iron, line, 0.008, Vector3.ZERO, Vector3.ZERO, 3)
	var count := int(half * 2.0 / FLAGS_EVERY)
	for i in count:
		var at := _on_string((i + 0.5) / count, half, z) - Vector3(0, FLAG_HEIGHT / 2.0, 0)
		shapes.cylinder(CafePaint.plain(_colors[(i + first) % _colors.size()]), FLAG_WIDTH, 0.004, FLAG_HEIGHT, at, Vector3(0, 0.5 + i, 0), 4)


func _on_string(part: float, half: float, z: float) -> Vector3:
	return Vector3(lerpf(-half, half, part), STRING_HEIGHT - sin(PI * part) * SAG, z)


func _tie_balloons(shapes: Shapes, at: Vector3, zoom: float, first: int) -> void:
	for i in BUNCH.size():
		var paint := CafePaint.plain(_colors[(i + first) % _colors.size()])
		var top := BUNCH[i] * zoom
		shapes.ball(paint, BALLOON * zoom, at + top, Vector3(1, 1.2, 1), 12)
		shapes.cylinder(paint, 0.004, 0.022 * zoom, 0.03 * zoom, at + top - Vector3(0, 0.19 * zoom, 0), Vector3.ZERO, 5)
		var string: PackedVector3Array = [at + top - Vector3(0, 0.2 * zoom, 0), at + Vector3(top.x / 2.0, top.y * 0.4, 0.02), at]
		shapes.pipe(CafePaint.cream, string, 0.005, Vector3.ZERO, Vector3.ZERO, 3)
