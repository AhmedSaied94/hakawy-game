class_name CafeView
extends Control
## Shows a [Shift] as a room seen from above the counter, with everyone in it.
##
## The room is drawn behind the whole screen. This control lies over it: it takes the taps
## and holds the order bubbles.

signal table_tapped(table: int)

const TAP_REACH := 84.0
## How much is seen from side to side on a phone, in degrees.
const SEEN_WIDTH := 33.4
## On anything wider than this the whole length of the room stays in view instead.
const WIDEST := 9.0 / 16.0
## Where the viewer stands, and the point of the floor they look at.
const EYE := Vector3(0, 11.6, 12.6)
const LOOK_AT := Vector3(0, 0, -1.0)
## A deeper room is seen from further away.
const DEEPER := Vector3(0, 0.5, 0.75)
const BUBBLE_ZOOM := 1.15
## Where the ball and the cat go, in the units of [CafeFloor].
const INTRUDER_WAYS: Dictionary[String, Array] = {
	"ball": [Vector2(-300, 110), Vector2(0, 150), Vector2(70, 620), Vector2(-90, 1050), Vector2(80, 1250), Vector2(0, 900)],
	"cat": [Vector2(300, 110), Vector2(0, 150), Vector2(-60, 700), Vector2(40, 1000), Vector2(-60, 1300)],
	"goat": [Vector2(-340, 110), Vector2(0, 150), Vector2(60, 600), Vector2(-50, 1000), Vector2(-100, 1380)],
	"inspector": [Vector2(420, 110), Vector2(0, 150), Vector2(20, 700), Vector2(0, 980)],
	"hawi": [Vector2(-420, 110), Vector2(0, 150), Vector2(0, 760)],
}

var is_dark := false:
	set(value):
		is_dark = value
		if _light:
			_light.is_dark = value

## The fire under the waterpipes went out.
var is_coal_out := false:
	set(value):
		is_coal_out = value
		if _ashes:
			_ashes.visible = value

var _shift: Shift
var _camera := Camera3D.new()
var _light: CafeLight
var _crowd: CafeCrowd
var _bubbles: Array[OrderBubble] = []
var _intruder: Intruder
var _bus: StreetBus
var _ashes: Node3D


## Builds the room. [param street] is the picture of what is outside, [param photos] those of
## the places where the player finished every night.
func open(shift: Shift, street: Texture2D, is_night: bool, photos: Array[Texture2D] = []) -> void:
	_shift = shift
	var depth := shift.floor_plan.depth / 100.0
	_light = CafeLight.new(is_night, depth)
	_crowd = CafeCrowd.new(shift)
	add_child(_light)
	var stage := Content.stage(shift.setup.looks.get("stage", 0))
	add_child(CafeRoom.new(shift.floor_plan, stage, street, is_night, photos))
	add_child(BoughtThings.new(shift.floor_plan, shift.setup.looks, stage))
	add_child(DecorThings.new(shift.floor_plan, shift.setup.looks))
	for thing in shift.setup.things:
		add_child(CafeThing.new(Content.all.things[thing], depth))
	_ashes = _make_ashes()
	add_child(_ashes)
	add_child(_crowd)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.near = 0.5
	_camera.far = 60.0
	_camera.look_at_from_position(EYE + DEEPER * depth, LOOK_AT + Vector3(0, 0, DEEPER.z * depth))
	add_child(_camera)
	_camera.make_current()
	resized.connect(_fit)
	_fit()
	_add_bubbles()


## Moves everyone on. Slower or not at all while the player is busy with something else.
func step(delta: float) -> void:
	_crowd.step(delta)
	if _intruder:
		_intruder.step(delta)
	if _bus:
		_bus.step(delta)
	_show_bubbles()


## Everyone claps for a while.
func cheer(seconds: float) -> void:
	_crowd.cheer(seconds)


## Lets in the "ball", the "cat" or another intruder. An empty text sends it away.
func let_in(kind: String, seconds := 1.0) -> void:
	if _intruder:
		_intruder.queue_free()
		_intruder = null
	if _bus:
		_bus.queue_free()
		_bus = null
	if kind == "bus":
		_bus = StreetBus.new(seconds)
		add_child(_bus)
	if not INTRUDER_WAYS.has(kind):
		return
	var way: PackedVector3Array = []
	for point: Vector2 in INTRUDER_WAYS[kind]:
		way.append(CafeRoom.at(point))
	_intruder = Intruder.new(kind, way, seconds)
	add_child(_intruder)


func has_intruder() -> bool:
	return _intruder != null


## The middle of the ball or the cat.
func intruder_at() -> Vector2:
	return to_view(_intruder.middle())


## Where to touch for an event that is not an intruder.
func event_at(kind: String) -> Vector2:
	match kind:
		"coal":
			return to_view(_ashes.position + Vector3.UP * 0.5)
		"wind":
			return to_view(Vector3(0, 1.6, CafeRoom.FRONT))
	return size / 2.0


## Cold coal and black smoke over the brazier.
func _make_ashes() -> Node3D:
	var shapes := Shapes.new()
	shapes.ball(CafePaint.coal, 0.31, Vector3(0, 0.4, 0), Vector3(1, 0.5, 1))
	var heap := MeshInstance3D.new()
	heap.mesh = shapes.build()
	var smoke := Furniture.steam(0.75, 0.9)
	(smoke.mesh as QuadMesh).material = CafePaint.smoke
	smoke.position.y = 0.6
	heap.add_child(smoke)
	heap.position = Vector3(2.3, 0, 5.2 + _shift.floor_plan.depth / 100.0)
	heap.visible = false
	return heap


## Where a point of the room is on this control.
func to_view(point: Vector3) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * _camera.unproject_position(point)


## The spot to touch for a table: the edge towards whoever orders.
func table_at(table: int) -> Vector2:
	return to_view(CafeRoom.at(_shift.floor_plan.tables[table] - Vector2(0, 45), 1.0))


func _gui_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var nearest := -1
	var best := TAP_REACH
	for table in _shift.guests.size():
		var distance: float = event.position.distance_to(table_at(table))
		if distance < best:
			best = distance
			nearest = table
	if nearest >= 0:
		table_tapped.emit(nearest)


func _fit() -> void:
	var half := tan(deg_to_rad(SEEN_WIDTH + _shift.floor_plan.depth / 100.0 * 1.2) / 2.0)
	var width := maxf(1.0, size.x / maxf(size.y, 1.0) / WIDEST)
	_camera.fov = rad_to_deg(2.0 * atan(half * width))


func _add_bubbles() -> void:
	for i in _shift.guests.size():
		var bubble := OrderBubble.new()
		bubble.zoom = BUBBLE_ZOOM
		bubble.visible = false
		# The room does not turn around in a right-to-left layout.
		bubble.layout_direction = Control.LAYOUT_DIRECTION_LTR
		add_child(bubble)
		_bubbles.append(bubble)


func _show_bubbles() -> void:
	for table in _bubbles.size():
		var bubble := _bubbles[table]
		var party := _shift.guests[table]
		bubble.visible = party != null and (party.is_waiting() or party.state == Guest.State.PAYING)
		if not bubble.visible:
			continue
		if bubble.drinks != party.drinks:
			bubble.drinks = party.drinks
		var state := OrderBubble.State.PAYING
		if party.is_waiting():
			state = OrderBubble.State.WAITING if party.state == Guest.State.WAITING else OrderBubble.State.TAKEN
		if bubble.state != state:
			bubble.state = state
		bubble.patience = party.mood()
		bubble.size = bubble.custom_minimum_size
		bubble.position = to_view(_crowd.head_of(table)) - Vector2(bubble.size.x / 2.0, bubble.size.y)
