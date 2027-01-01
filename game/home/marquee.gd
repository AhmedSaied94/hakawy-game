class_name Marquee
extends Node3D
## The name of the game in big letters over the café, with bulbs around it, like a cinema of the
## fifties. The bulbs come on one after the other, and then a light runs around them.

const SIZE := Vector2(3.7, 1.72)
const FONT := SignLetters.FONT
## The two words: text, where it stands, height of the letters, and colour.
const WORDS: Array[Array] = [["حكاوي", Vector2(0.55, 0.36), 0.78, Color("f0b347")],
	["القهاوي", Vector2(-0.28, -0.34), 0.86, Color("f8e6bd")]]
const FONT_SIZE := 100
const DEEP := 0.1
const SHADE := Color("3a0d0a")
## The dark letters behind the bright ones look out on this side.
const SHADE_AT := Vector3(-0.022, -0.034, -0.06)
const BOARD := Color("7a241f")
const BULBS := Vector2i(17, 8)
const BULB := 0.062
const EDGE := 0.115
const BRIGHT := Color("ffe6a8")
const DIM := Color("c98a4a")
const OFF := Color("4a3424")
## Seconds until the last bulb is on, and bulbs per second of the light that runs around.
const COMES_ON := 1.1
const RUNS := 9.0
const EVERY := 6

var _bulbs := MultiMesh.new()
var _time := 0.0
var _is_on := false


func _init() -> void:
	var node := MeshInstance3D.new()
	node.mesh = _frame()
	add_child(node)
	for word in WORDS:
		add_child(_letters(word[0], word[1], word[2], CafePaint.bulb(SHADE), SHADE_AT))
		add_child(_letters(word[0], word[1], word[2], CafePaint.plain(word[3]), Vector3.ZERO))
	_hang_bulbs()


func _process(delta: float) -> void:
	if not _is_on:
		return
	_time += delta
	var count := _bulbs.instance_count
	var lit := int(_time / COMES_ON * count)
	var runner := int((_time - COMES_ON) * RUNS)
	for i in count:
		var is_dim := lit >= count and posmod(i - runner, EVERY) == 0
		_bulbs.set_instance_color(i, OFF if i > lit else DIM if is_dim else BRIGHT)


## With [param is_at_once] every bulb is lit already.
func turn_on(is_at_once := false) -> void:
	_is_on = true
	_time = COMES_ON if is_at_once else 0.0


static func _letters(text: String, at: Vector2, height: float, paint: Material, offset: Vector3) -> MeshInstance3D:
	var mesh := TextMesh.new()
	mesh.text = text
	mesh.font = FONT
	mesh.font_size = FONT_SIZE
	mesh.pixel_size = height / FONT_SIZE
	mesh.depth = DEEP
	mesh.material = paint
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = Vector3(at.x, at.y, 0.2) + offset
	return node


static func _frame() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.box(CafePaint.dark_wood, Vector3(SIZE.x + 0.36, SIZE.y + 0.36, 0.22), Vector3.ZERO)
	shapes.box(CafePaint.brass, Vector3(SIZE.x + 0.1, SIZE.y + 0.1, 0.06), Vector3(0, 0, 0.1))
	shapes.box(CafePaint.plain(BOARD), Vector3(SIZE.x, SIZE.y, 0.02), Vector3(0, 0, 0.13))
	for side: float in [-1.0, 1.0]:
		var lamp := Vector3((SIZE.x / 2.0 - 0.3) * side, SIZE.y / 2.0 + 0.1, 0)
		shapes.pipe(CafePaint.iron, [Vector3.ZERO, Vector3(0.05 * side, 0.4, 0.3), Vector3(0, 0.35, 0.6)], 0.025, lamp)
		shapes.cylinder(CafePaint.enamel_green, 0.05, 0.17, 0.14, lamp + Vector3(0, 0.3, 0.62), Vector3(0.5, 0, 0), 12)
	return shapes.build()


## In one round, so that the light can run from each to the next.
func _hang_bulbs() -> void:
	var half := SIZE / 2.0 + Vector2.ONE * EDGE
	var spots: PackedVector2Array = []
	var corners: PackedVector2Array = [Vector2(-half.x, half.y), half, Vector2(half.x, -half.y), -half]
	for side in 4:
		var count := BULBS.x if side % 2 == 0 else BULBS.y
		for i in count:
			spots.append(corners[side].lerp(corners[(side + 1) % 4], float(i) / count))
	var ball := SphereMesh.new()
	ball.radius = BULB
	ball.height = BULB * 2.0
	ball.radial_segments = 10
	ball.rings = 5
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	ball.material = paint
	_bulbs.transform_format = MultiMesh.TRANSFORM_3D
	_bulbs.use_colors = true
	_bulbs.mesh = ball
	_bulbs.instance_count = spots.size()
	for i in spots.size():
		_bulbs.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(spots[i].x, spots[i].y, 0.15)))
		_bulbs.set_instance_color(i, OFF)
	var node := MultiMeshInstance3D.new()
	node.multimesh = _bulbs
	add_child(node)
