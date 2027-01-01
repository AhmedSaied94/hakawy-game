class_name StreetBus
extends Node3D
## An old bus that stops in front of the café, lets people out and drives on.

const FROM := 13.0
const DOOR_AT := 0.6
## Part of its time it needs to drive in, and to drive away again.
const DRIVE := 0.28

var _seconds := 1.0
var _time := 0.0
var _wheels: Array[Node3D] = []


func _init(seconds: float) -> void:
	_seconds = seconds
	position = Vector3(FROM, 0, CafeRoom.FRONT - 3.6)
	var shapes := Shapes.new()
	shapes.box(CafePaint.red, Vector3(5.4, 0.95, 1.9), Vector3(0, 0.95, 0))
	shapes.box(CafePaint.cream, Vector3(5.3, 0.95, 1.85), Vector3(0, 1.85, 0))
	shapes.box(CafePaint.red, Vector3(5.35, 0.16, 1.9), Vector3(0, 2.4, 0))
	shapes.box(CafePaint.brass, Vector3(5.44, 0.05, 1.94), Vector3(0, 1.42, 0))
	for i in 6:
		shapes.box(CafePaint.teal, Vector3(0.66, 0.55, 1.9), Vector3(-2.15 + i * 0.82, 1.92, 0))
	shapes.box(CafePaint.iron, Vector3(0.7, 1.5, 1.94), Vector3(DOOR_AT, 1.35, 0))
	# Luggage on the roof.
	for i in 4:
		shapes.box([CafePaint.wood, CafePaint.maroon, CafePaint.straw, CafePaint.teal][i],
			Vector3(0.7, 0.3 + 0.1 * (i % 2), 0.9), Vector3(-1.6 + i * 0.95, 2.65, 0.1), Vector3(0, i * 0.3, 0))
	shapes.ball(CafePaint.lamp, 0.13, Vector3(-2.7, 0.95, 0.65), Vector3(0.5, 1, 1), 10)
	var body := MeshInstance3D.new()
	body.mesh = shapes.build()
	add_child(body)
	for x: float in [-1.7, 1.7]:
		var round_thing := Shapes.new()
		round_thing.cylinder(CafePaint.coal, 0.42, 0.42, 2.0, Vector3.ZERO, Vector3(PI / 2, 0, 0), 18)
		round_thing.box(CafePaint.steel, Vector3(0.4, 0.1, 2.04), Vector3.ZERO)
		var wheel := MeshInstance3D.new()
		wheel.mesh = round_thing.build()
		wheel.position = Vector3(x, 0.42, 0)
		add_child(wheel)
		_wheels.append(wheel)


func step(delta: float) -> void:
	_time = minf(_time + delta, _seconds)
	var part := _time / _seconds
	var before := position.x
	if part < DRIVE:
		position.x = FROM * pow(1.0 - part / DRIVE, 2.0)
	elif part > 1.0 - DRIVE:
		position.x = -FROM * pow((part - 1.0 + DRIVE) / DRIVE, 2.0)
	for wheel in _wheels:
		wheel.rotation.z += (before - position.x) / 0.42
