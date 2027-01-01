class_name CloseUp
extends Control
## A window onto a few things on a table, in a small world of their own.

signal tapped

var _world := SubViewport.new()
var _camera := Camera3D.new()


func _ready() -> void:
	clip_contents = true
	var window := SubViewportContainer.new()
	window.stretch = true
	window.mouse_filter = MOUSE_FILTER_IGNORE
	window.set_anchors_preset(PRESET_FULL_RECT)
	add_child(window)
	_world.own_world_3d = true
	_world.msaa_3d = Viewport.MSAA_4X
	window.add_child(_world)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_world.add_child(_camera)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit()


## Where the viewer stands, what they look at, and how much of it they see, in degrees from side to side.
func _look(eye: Vector3, at: Vector3, width: float) -> void:
	_camera.fov = width
	_camera.look_at_from_position(eye, at)


## Puts something down. [param turn] is around the upright axis.
static func _put(on: Node, thing: Node3D, at: Vector3, turn := 0.0, zoom := 1.0) -> void:
	thing.position = at
	thing.rotation.y = turn
	thing.scale = Vector3.ONE * zoom
	on.add_child(thing)
