class_name RadioView
extends CloseUp
## The old radio on its table, close enough to read the dial.

const EYE := Vector3(-0.34, 1.36, 4.6)
const LOOK_AT := Vector3(0.06, 0.84, 0)
const SEEN_WIDTH := 46.0
const GLASSES_AT := Vector3(1.62, 0.02, 0.62)

var radio := OldRadio.new()


func _ready() -> void:
	super()
	_world.add_child(_light())
	_world.add_child(_room())
	_world.add_child(radio)
	_look(EYE, LOOK_AT, SEEN_WIDTH)


func _light() -> Node3D:
	var light := StreetLight.new(false)
	light.rotation.y = -0.4
	return light


func _room() -> MeshInstance3D:
	var shapes := Shapes.new()
	shapes.box(CafePaint.teal, Vector3(12, 8, 0.1), Vector3(0, 2, -1.2))
	shapes.box(CafePaint.wood, Vector3(12, 0.1, 2.3), Vector3(0, -0.06, 0))
	shapes.box(CafePaint.cream, Vector3(3.1, 0.012, 1.25), Vector3(0, 0, 0.12))
	var room := MeshInstance3D.new()
	room.mesh = shapes.build()
	var tray := Furniture.tray_of_tea(3)
	tray.position = GLASSES_AT
	room.add_child(tray)
	return room
