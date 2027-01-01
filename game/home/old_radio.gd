class_name OldRadio
extends Node3D
## A wooden radio with lamps inside: cloth over the speaker, a glass dial with a needle, a knob on
## each side and a green eye that shines while it plays. About 2.5 m wide, so make it smaller.

const SIZE := Vector3(2.5, 1.36, 0.8)
const DIAL := Vector2(1.98, 0.39)
const DIAL_AT := Vector3(0, 0.47, 0.418)
const NEEDLE_WAY := 0.9
const TURN_TIME := 0.7
const EYE := Color("63d08a")
const EYE_OFF := Color("2a3a2e")
const DIAL_LIT := Color("f4dca0")
const DIAL_DARK := Color("8a7448")
const INK := Color("5a1b12")
const NAME_WIDTH := 0.36
const NAME_SIZE := 0.0016
const KNOB_X := 1.12
const KNOB_TURNS := 2.4

## Where the needle stands, from 0 to 1.
var tuned := 0.5:
	set(value):
		tuned = value
		_turn_to(value)
var is_on := false:
	set(value):
		is_on = value
		_eye.albedo_color = EYE if value else EYE_OFF
		_glass.albedo_color = DIAL_LIT if value else DIAL_DARK

var _needle := MeshInstance3D.new()
var _knobs: Array[Node3D] = []
var _eye := StandardMaterial3D.new()
var _glass := StandardMaterial3D.new()
var _motion: Tween


func _init() -> void:
	for paint: StandardMaterial3D in [_eye, _glass]:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shapes := Shapes.new()
	_add_box(shapes)
	_add_face(shapes)
	var body := MeshInstance3D.new()
	body.mesh = shapes.build()
	add_child(body)
	var line := BoxMesh.new()
	line.size = Vector3(0.018, 0.36, 0.012)
	line.material = CafePaint.bulb(Color("c93a26"))
	_needle.mesh = line
	_needle.position = DIAL_AT + Vector3(0, 0, 0.012)
	add_child(_needle)
	for side: float in [-1.0, 1.0]:
		var knob := _knob()
		knob.position = Vector3(KNOB_X * side, DIAL_AT.y, 0.45)
		add_child(knob)
		_knobs.append(knob)
	is_on = false


## Writes names on the dial, each where the needle will stand for it: name to a part from 0 to 1.
func write(names: Dictionary[String, float]) -> void:
	var is_high := true
	for text in names:
		var label := SignLetters.new(text, NAME_WIDTH, INK, INK)
		label.outline_size = 0
		label.pixel_size = minf(label.pixel_size, NAME_SIZE)
		label.position = DIAL_AT + Vector3((names[text] - 0.5) * 2.0 * NEEDLE_WAY, 0.06 if is_high else -0.06, 0.008)
		is_high = not is_high
		add_child(label)


func _turn_to(part: float) -> void:
	var x := (part - 0.5) * 2.0 * NEEDLE_WAY
	if not is_inside_tree():
		_needle.position.x = x
		return
	if _motion:
		_motion.kill()
	_motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_motion.tween_property(_needle, "position:x", x, TURN_TIME)
	_motion.tween_property(_knobs[1], "rotation:z", -part * KNOB_TURNS, TURN_TIME)


func _add_box(shapes: Shapes) -> void:
	shapes.box(CafePaint.walnut, SIZE, Vector3(0, 0.76, 0))
	shapes.cylinder(CafePaint.walnut, SIZE.z / 2.0, SIZE.z / 2.0, SIZE.x, Vector3(0, 1.44, 0), Vector3(0, 0, PI / 2.0), 28)
	shapes.box(CafePaint.wood, Vector3(2.62, 0.1, 0.9), Vector3(0, 0.08, 0))
	for side: float in [-1.0, 1.0]:
		shapes.ball(CafePaint.coal, 0.08, Vector3(1.1 * side, 0.03, 0.3), Vector3.ONE, 8)


func _add_face(shapes: Shapes) -> void:
	for y: float in [1.44, 0.74]:
		shapes.box(CafePaint.gilt, Vector3(2.3, 0.03, 0.04), Vector3(0, y, 0.405))
	shapes.box(CafePaint.sack, Vector3(2.24, 0.62, 0.03), Vector3(0, 1.08, 0.4))
	for i in 13:
		shapes.box(CafePaint.wood, Vector3(0.035, 0.64, 0.04), Vector3(-1.02 + i * 0.17, 1.08, 0.41))
	shapes.box(CafePaint.gilt, Vector3(DIAL.x + 0.08, DIAL.y + 0.07, 0.02), Vector3(0, DIAL_AT.y, 0.4))
	shapes.box(_glass, Vector3(DIAL.x, DIAL.y, 0.01), DIAL_AT)
	var lines := CafePaint.bulb(INK)
	for y: float in [0.13, -0.13]:
		shapes.box(lines, Vector3(DIAL.x - 0.12, 0.006, 0.002), DIAL_AT + Vector3(0, y, 0.006))
		for i in 41:
			var high := 0.02 if i % 5 else 0.045
			shapes.box(lines, Vector3(0.005, high, 0.002), DIAL_AT + Vector3((i / 40.0 - 0.5) * 1.84, y + signf(y) * high / 2.0, 0.006))
	shapes.cylinder(CafePaint.gilt, 0.09, 0.09, 0.025, Vector3(0, 1.575, 0.376), Vector3(PI / 2.0 - 0.35, 0, 0), 20)
	shapes.cylinder(_eye, 0.07, 0.07, 0.03, Vector3(0, 1.58, 0.385), Vector3(PI / 2.0 - 0.35, 0, 0), 20)


static func _knob() -> MeshInstance3D:
	var shapes := Shapes.new()
	shapes.cylinder(CafePaint.shell, 0.13, 0.15, 0.1, Vector3.ZERO, Vector3(PI / 2.0, 0, 0), 22)
	shapes.box(CafePaint.walnut, Vector3(0.025, 0.1, 0.02), Vector3(0, 0.05, 0.05))
	var knob := MeshInstance3D.new()
	knob.mesh = shapes.build()
	return knob
