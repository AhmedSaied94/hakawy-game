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
## How near and how far a single piece is looked at, and how much space stays around it.
const PIECE_DISTANCE := Vector2(1.5, 7.0)
const PIECE_SPACE := 1.25
## How far over or under a piece the viewer is, for every metre from it.
const HIGH_VIEW := 0.42
const LOW_VIEW := -0.18
## How fast the viewer goes over to another piece.
const PACE := 4.0

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _room: CafeRoom
var _decor: Node3D
## Every piece of the decoration: "look rug" or "thing oud" to its node.
var _pieces: Dictionary[String, Node3D] = {}
var _level := 0
var _sign := ""
var _time := 0.0
## What the viewer looks at, and where they stand from there. Then where both are going.
var _middle := MIDDLE
var _step_back := Vector3(0, HEIGHT, DISTANCE)
var _next_middle := _middle
var _next_step_back := _step_back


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
		var way := 1.0 - exp(-PACE * delta)
		_middle = _middle.lerp(_next_middle, way)
		_step_back = _step_back.lerp(_next_step_back, way)
		_walk()


func show_stage(level: int, street: Texture2D) -> void:
	if _room and _level == level and _sign == Progress.cafe_name:
		return
	_level = level
	_sign = Progress.cafe_name
	if _room:
		_room.queue_free()
	_room = CafeRoom.new(CafeFloor.new(TABLES), Content.stage(level), street, true)
	_view.add_child(_room)


## Puts in everything that was bought.
func show_decor(setup: ShiftSetup) -> void:
	if _decor:
		_decor.free()
	_decor = Node3D.new()
	_pieces.clear()
	var cafe_floor := CafeFloor.new(TABLES)
	for look in setup.looks:
		var only: Dictionary[String, int] = {look: setup.looks[look]}
		var piece := Node3D.new()
		piece.add_child(BoughtThings.new(cafe_floor, only, Content.stage(_level)))
		piece.add_child(DecorThings.new(cafe_floor, only))
		_pieces["look " + look] = piece
	for thing in setup.things:
		_pieces["thing " + thing] = CafeThing.new(Content.all.things[thing], 0.0)
	for key in _pieces:
		_decor.add_child(_pieces[key])
	_view.add_child(_decor)


## Goes over to what an upgrade brings. [param is_there] is false for an empty place.
func look_at_piece(upgrade: Dictionary, is_there := true) -> void:
	var piece: Node3D = _pieces.get("thing " + upgrade.thing if upgrade.has("thing") else "look " + upgrade.get("look", ""))
	if piece == null:
		return
	var box := _bounds(piece, Transform3D.IDENTITY)
	piece.visible = is_there
	if box.size == Vector3.ZERO:
		return
	_next_middle = box.get_center()
	_next_step_back = _view_of(box)


## From inside the room, and rather from the counter than from the door, as in the game.
func _view_of(box: AABB) -> Vector3:
	var at := box.get_center()
	var out := Vector3(-pow(at.x / (CafeRoom.WIDTH / 2.0), 3), 0, 0.25 + pow(maxf(0.0, at.z / CafeRoom.FRONT), 3)).normalized()
	var width := absf(out.z) * box.size.x + absf(out.x) * box.size.z
	var half := tan(deg_to_rad(SEEN_WIDTH / 2.0))
	var shape := size.y / size.x if size.x > 0.0 and size.y > 0.0 else 0.5
	var far := maxf(width, box.size.y / shape) / 2.0 / half * PIECE_SPACE
	far = clampf(far + (absf(out.x) * box.size.x + absf(out.z) * box.size.z) / 2.0, PIECE_DISTANCE.x, PIECE_DISTANCE.y)
	# What stands low is seen from above, what hangs high from below the lamps.
	return out * far + Vector3.UP * far * clampf(HIGH_VIEW - at.y * 0.26, LOW_VIEW, HIGH_VIEW)


func _bounds(node: Node3D, place: Transform3D) -> AABB:
	var here := place * node.transform
	var all := AABB()
	if node is MeshInstance3D and node.mesh:
		all = here * (node as MeshInstance3D).mesh.get_aabb()
	for child in node.get_children():
		if child is not Node3D:
			continue
		var more := _bounds(child, here)
		if more.size != Vector3.ZERO:
			all = more if all.size == Vector3.ZERO else all.merge(more)
	return all


func _walk() -> void:
	var angle := sin(_time * TAU / ROUND_TRIP) * SWING
	_camera.look_at_from_position(_middle + _step_back.rotated(Vector3.UP, angle), _middle)
