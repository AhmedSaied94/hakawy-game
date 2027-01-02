class_name PhoneView
extends CloseUp
## The telephone on its table, in all that one does with it: before a call, with the number of the own
## table, while dialling, while the chair is free for anybody, and with the name on a brass plate.

## A number was dialled.
signal dialled(digit: int)

const BIG := 1.75
const THINGS := 1.3
const SEEN := 45.0
const SEEN_DIALLING := 23.5
const SEEN_ROOM := 50.0
const NEAR: Array[Vector3] = [Vector3(0, 0.72, 1.16), Vector3(0, 0.1, 0.08)]
const DIALLING: Array[Vector3] = [Vector3(0, 0.66, 0.72), Vector3(0, 0.118, 0.1)]
const SEEKING: Array[Vector3] = [Vector3(0, 0.9, 1.28), Vector3(0, 0.1, -0.1)]
const NAMING: Array[Vector3] = [Vector3(0, 0.86, 1.4), Vector3(0, 0.2, -0.45)]
const SLIP := Vector2(0.4, 0.25)
const SLIP_INK := Color("26221f")
const PLATE := Vector3(0.34, 0.07, 0.014)
const PLATE_LEAN := -0.34
const PLATE_INK := Color("2b1410")
const LYING: PackedVector3Array = [Vector3(0.052, 0.035, 0.384), Vector3(-0.03, 0.012, 0.46), Vector3(-0.2, 0.008, 0.44),
	Vector3(-0.33, 0.01, 0.26), Vector3(-0.3, 0.01, 0.05), Vector3(-0.17, 0.02, -0.03)]
## How near to a hole a finger must come, in pixels of the screen.
const FINGER := 30.0

var _paint := TablePaint.new()
var _room := TableRoom.new(_paint, true)
var _things := Node3D.new()
var _phone: CafePhone
var _can_dial := false


func _ready() -> void:
	super()
	_world.add_child(_room)
	_world.add_child(_things)
	show_phone()


func _gui_input(event: InputEvent) -> void:
	if _can_dial and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var digit := _digit_at(event.position)
		if digit >= 0:
			dialled.emit(digit)


func show_phone() -> void:
	_clear(NEAR)
	_put_phone(Vector3(0, 0, 0.05), -0.12)
	_lay(PhoneMesh.pencil(), Vector3(-0.2, 0.003, 0.36), 0.35)
	_put_tea(Vector3(0.32, 0, 0.2))


func show_number(number: String) -> void:
	_clear(NEAR)
	_put_phone(Vector3(0.06, 0, -0.1), -0.2)
	_phone.show_number(number)
	var slip := MeshInstance3D.new()
	slip.mesh = Shapes.new().box(CafePaint.cream, Vector3(SLIP.x, 0.0012, SLIP.y), Vector3(0, 0.0006, 0)) \
		.plane(_paint.of("slip"), SLIP, Vector3(0, 0.0016, 0)).build()
	BookPaint.write(slip, number, Vector2(0.34, 0.11), Vector3(-0.005, 0.0022, 0.02), SLIP_INK, Vector3(-PI / 2.0, 0.03, 0))
	_put(_things, slip, Vector3(-0.05, 0, 0.36), 0.07)
	_lay(PhoneMesh.pencil(), Vector3(0.24, 0.003, 0.36), 1.1)
	_put_tea(Vector3(-0.31, 0, 0.02))


func show_dial() -> void:
	_clear(DIALLING, SEEN_DIALLING)
	_put_phone(Vector3.ZERO, 0.0)
	_can_dial = true


## The handset lies beside the telephone: whoever wants to play may take it.
func show_free_chair() -> void:
	_clear(SEEKING, SEEN_ROOM)
	_put_phone(Vector3(-0.05, 0, -0.02), 0.15)
	_phone.take_off()
	_lay(PhoneMesh.handset(), Vector3(0.2, 0.037, 0.33), 0.35, BIG)
	_lay(PhoneMesh.cord(LYING, 44, 0.0068, 0.0028), Vector3.ZERO, 0.0, 1.0)
	_put_tea(Vector3(-0.4, 0, -0.25))


## Somebody sits at the table, and their name stands in front of them.
func show_name(name: FarName) -> void:
	_clear(NAMING, SEEN_ROOM)
	_room.seat(name.who(), true)
	var plate := MeshInstance3D.new()
	var shapes := Shapes.new().box(CafePaint.dark_wood, Vector3(PLATE.x, 0.016, 0.07), Vector3(0, 0.008, 0))
	shapes.box(CafePaint.dark_wood, PLATE, Vector3(0, 0.044, -0.004), Vector3(PLATE_LEAN, 0, 0))
	shapes.plane(_paint.of("name_plate"), Vector2(0.322, 0.062), Vector3(0, 0.047, 0.0045), Vector3(PLATE_LEAN + PI / 2.0, 0, 0))
	for side: int in [-1, 1]:
		shapes.ball(CafePaint.brass, 0.006, Vector3(side * 0.176, 0.016, 0.02))
	plate.mesh = shapes.build()
	BookPaint.write(plate, name.full(), Vector2(0.27, 0.036), Vector3(0, 0.0475, 0.006), PLATE_INK, Vector3(PLATE_LEAN, 0, 0))
	_put(_things, plate, Vector3(0, 0, 0.28), 0.0, BIG)
	_put_tea(Vector3(0.42, 0, -0.02))


func say(seconds: float) -> void:
	_room.say(seconds)


## Turns the dial to a number. Returns the seconds until it rests again.
func turn_dial(digit: int) -> float:
	return _phone.dial(digit)


func _clear(camera: Array[Vector3], seen := SEEN) -> void:
	_can_dial = false
	_phone = null
	for thing in _things.get_children():
		thing.queue_free()
	_room.leave()
	_look(camera[0], camera[1], seen)


func _put_phone(at: Vector3, turn: float) -> void:
	_phone = CafePhone.new(_paint)
	_put(_things, _phone, at, turn, BIG)


func _put_tea(at: Vector3) -> void:
	_put(_things, TeaGlass.new(), at, 0.0, THINGS)


func _lay(mesh: Mesh, at: Vector3, turn: float, zoom := THINGS) -> void:
	var thing := MeshInstance3D.new()
	thing.mesh = mesh
	_put(_things, thing, at, turn, zoom)


## The number whose hole is under a finger, or -1.
func _digit_at(at: Vector2) -> int:
	var best := -1
	var nearest := FINGER
	for digit in 10:
		var away := _camera.unproject_position(_phone.hole(digit)).distance_to(at)
		if away < nearest:
			nearest = away
			best = digit
	return best
