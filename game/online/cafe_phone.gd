class_name CafePhone
extends Node3D
## The telephone of the café. Its dial turns, and the handset can lie beside it.

const PIVOT := Vector3(0, 0.0705, 0.0535)
const TILT := 0.722
const ON_HOOK := Vector3(0, 0.158, -0.042)
const CARD_AT := Vector3(0, 0.0175, 0.1046)
const CARD := Vector2(0.055, 0.0175)
const CARD_INK := Color("2b1410")
const HANGING: PackedVector3Array = [Vector3(-0.092, 0.135, -0.04), Vector3(-0.125, 0.07, -0.03), Vector3(-0.15, 0.012, 0),
	Vector3(-0.145, 0.008, -0.06), Vector3(-0.1, 0.01, -0.09)]
## How far a finger takes the dial beyond the number, and how long that takes, there and back.
const BEYOND := 0.1
const THERE := 0.12
const THERE_TIME := 0.035
const BACK_TIME := 0.1

var _wheel := MeshInstance3D.new()
var _card := Node3D.new()
var _handset := MeshInstance3D.new()
var _cord := MeshInstance3D.new()
var _turning: Tween


func _init(paint: TablePaint) -> void:
	_add(PhoneMesh.body())
	var card := _add(_picture(paint.of("phone_card"), CARD))
	card.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), CARD_AT)
	_card.position = CARD_AT + Vector3.BACK * 0.0004
	add_child(_card)
	var dial := Node3D.new()
	dial.position = PIVOT
	dial.rotation.x = TILT
	add_child(dial)
	var plate := MeshInstance3D.new()
	plate.mesh = PhoneMesh.dial_plate(paint)
	dial.add_child(plate)
	_wheel.mesh = PhoneMesh.dial_wheel(paint)
	dial.add_child(_wheel)
	_handset.mesh = PhoneMesh.handset()
	_handset.position = ON_HOOK
	add_child(_handset)
	_cord.mesh = PhoneMesh.cord(HANGING, 30)
	add_child(_cord)


## Writes the number of the table on the card, or takes it away.
func show_number(number: String) -> void:
	for old in _card.get_children():
		old.queue_free()
	if number:
		BookPaint.write(_card, number, Vector2(0.046, 0.0125), Vector3.ZERO, CARD_INK)


## The handset is not here: it lies somewhere else.
func take_off() -> void:
	_cord.hide()
	_handset.hide()


## Turns the dial to a number and lets it go. Returns the seconds this takes.
func dial(digit: int) -> float:
	var far := angle_of(digit) + BEYOND
	if _turning:
		_turning.kill()
	_turning = create_tween()
	_turning.tween_property(_wheel, "rotation:y", -far, THERE + far * THERE_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_turning.tween_property(_wheel, "rotation:y", 0.0, far * BACK_TIME)
	return THERE + far * (THERE_TIME + BACK_TIME)


## Where the hole of a number is when the dial rests.
func hole(digit: int) -> Vector3:
	var angle := angle_of(digit)
	var at := Vector3(cos(angle), 0.1, -sin(angle)) * PhoneMesh.MIDDLE
	return global_transform * (PIVOT + at.rotated(Vector3.RIGHT, TILT))


## 1 stands at two o'clock, 0 at four.
static func angle_of(digit: int) -> float:
	return deg_to_rad(60.0 + ((digit + 9) % 10) * 30.0)


func _add(mesh: Mesh) -> MeshInstance3D:
	var thing := MeshInstance3D.new()
	thing.mesh = mesh
	add_child(thing)
	return thing


static func _picture(paint: Material, size: Vector2) -> ArrayMesh:
	return Shapes.new().plane(paint, size, Vector3.ZERO).build()
