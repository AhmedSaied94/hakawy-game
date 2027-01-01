class_name RadioView
extends Control
## The old radio on its table, close enough to read the dial.

signal tapped

const EYE := Vector3(-0.34, 1.36, 4.6)
const LOOK_AT := Vector3(0.06, 0.84, 0)
const SEEN_WIDTH := 46.0
const GLASSES_AT := Vector3(1.62, 0.02, 0.62)

var radio := OldRadio.new()

var _view := SubViewport.new()


func _ready() -> void:
	clip_contents = true
	var window := SubViewportContainer.new()
	window.stretch = true
	window.mouse_filter = MOUSE_FILTER_IGNORE
	window.set_anchors_preset(PRESET_FULL_RECT)
	add_child(window)
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	window.add_child(_view)
	_view.add_child(_light())
	_view.add_child(_room())
	_view.add_child(radio)
	var camera := Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = SEEN_WIDTH
	_view.add_child(camera)
	camera.look_at_from_position(EYE, LOOK_AT)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit()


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
