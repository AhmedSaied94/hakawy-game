class_name TableView
extends Control
## The whole screen looks at the table while somebody plays. What lies on it is put there by the game.

## Somebody touched the screen, at this place on the control.
signal touched(at: Vector2)

const EYE := Vector3(0, 1.44, 1.02)
const LOOK_AT := Vector3(0, 0.05, -0.2)
## How much is seen from top to bottom on an ordinary phone, in degrees.
const SEEN := 66.5
const ORDINARY := 9.0 / 16.0
## Things slide and turn to where they should be in this time.
const MOVE := 0.28
const LIFT := 0.07
const MOVING := &"moving"

var pieces := GamePieces.new()
var room := TableRoom.new(pieces.paint)
## Everything that belongs to the game.
var table := Node3D.new()

var _camera := Camera3D.new()


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	add_child(room)
	add_child(table)
	_camera.near = 0.1
	_camera.far = 8.0
	add_child(_camera)
	_camera.look_at_from_position(EYE, LOOK_AT)
	_camera.make_current()
	resized.connect(_fit)
	_fit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		touched.emit(event.position)


## Puts something on the table.
func add(mesh: Mesh, place: Transform3D) -> MeshInstance3D:
	var thing := MeshInstance3D.new()
	thing.mesh = mesh
	thing.transform = place
	table.add_child(thing)
	return thing


## Moves something in a low arc. It starts after [param delay] seconds. Where the thing was going
## before does not matter anymore.
func move(thing: Node3D, to: Transform3D, seconds := MOVE, delay := 0.0) -> Tween:
	if thing.has_meta(MOVING):
		thing.get_meta(MOVING).kill()
	var from := thing.transform
	var tween := thing.create_tween()
	thing.set_meta(MOVING, tween)
	tween.tween_method(func(part: float) -> void:
		thing.transform = from.interpolate_with(to, part)
		thing.position.y += sin(part * PI) * LIFT, 0.0, 1.0, seconds) \
		.set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween


## The thing whose middle is nearest to a touch, or null if none is within [param reach].
func nearest(things: Array, at: Vector2, reach: float) -> Node3D:
	var best: Node3D = null
	for thing: Node3D in things:
		var away := on_screen(thing.global_position).distance_to(at)
		if away < reach:
			reach = away
			best = thing
	return best


func on_screen(point: Vector3) -> Vector2:
	return _camera.unproject_position(point) - global_position


## Where a touch meets the table.
func on_table(at: Vector2) -> Vector3:
	var from := _camera.project_ray_origin(at + global_position)
	var way := _camera.project_ray_normal(at + global_position)
	return from - way * (from.y / way.y)


## On a taller screen more is seen above and below, on a wider one at the sides.
func _fit() -> void:
	if size.x / maxf(size.y, 1.0) < ORDINARY:
		_camera.keep_aspect = Camera3D.KEEP_WIDTH
		_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(SEEN) / 2.0) * ORDINARY))
	else:
		_camera.keep_aspect = Camera3D.KEEP_HEIGHT
		_camera.fov = SEEN
