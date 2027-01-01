class_name CafePreview
extends SubViewportContainer
## A small empty café for the shop window. The viewer walks slowly from side to side, so that
## everything is seen to be solid.

const TABLES := 2
const MIDDLE := Vector3(0, 1.15, -1.9)
const DISTANCE := 6.6
const HEIGHT := 2.7
const SEEN_WIDTH := 57.0
## How far to each side the viewer walks, as an angle, and how many seconds there and back take.
const SWING := 0.3
const ROUND_TRIP := 16.0

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _room: CafeRoom
var _time := 0.0


func _ready() -> void:
	stretch = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	_view.add_child(CafeLight.new(true, 0.0))
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = SEEN_WIDTH
	_camera.near = 0.3
	_camera.far = 60.0
	_view.add_child(_camera)
	_walk()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		_walk()


func show_stage(level: int, street: Texture2D) -> void:
	if _room:
		_room.queue_free()
	_room = CafeRoom.new(CafeFloor.new(TABLES), Content.stage(level), street, true)
	_view.add_child(_room)


func _walk() -> void:
	var angle := sin(_time * TAU / ROUND_TRIP) * SWING
	_camera.look_at_from_position(MIDDLE + Vector3(sin(angle), 0, cos(angle)) * DISTANCE + Vector3.UP * HEIGHT, MIDDLE)
