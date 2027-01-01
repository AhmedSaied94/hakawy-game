class_name CafeView
extends Control
## Shows a [Shift] as a room seen from above the counter, with everyone in it.
##
## The room is drawn behind the whole screen. This control lies over it: it takes the taps
## and holds the order bubbles.

signal table_tapped(table: int)
signal radio_tapped
signal performer_tapped

const TAP_REACH := 84.0
const RADIO_REACH := 46.0
## How much is seen from side to side on a phone, in degrees.
const SEEN_WIDTH := 33.4
## On anything wider than this the whole length of the room stays in view instead.
const WIDEST := 9.0 / 16.0
## Where the viewer stands, and the point of the floor they look at.
const EYE := Vector3(0, 11.6, 12.6)
const LOOK_AT := Vector3(0, 0, -1.0)
## A deeper room is seen from further away.
const DEEPER := Vector3(0, 0.5, 0.75)
## On a big night the viewer goes around to the door, and looks over the guests to the stage.
const DOOR_EYE := Vector3(0, 11.6, -12.4)
const DOOR_LOOK_AT := Vector3(0, 0, 1.6)
const BEFORE_TURN := 0.7
const TURN_TIME := 2.8
## Halfway around the viewer is nearer to everything, so as not to look over the walls: how much
## of the way out to the side, and how much lower.
const TURN_ASIDE := 0.34
const TURN_DIP := 0.24
## What is this near to the front and reaches this high, in metres, belongs to the door. The
## viewer looks over everything else.
const AT_DOOR := 0.8
const IN_THE_WAY := 1.5
const BUBBLE_ZOOM := 1.15
## Where the ball and the cat go, in the units of [CafeFloor].
const INTRUDER_WAYS: Dictionary[String, Array] = {
	"ball": [Vector2(-300, 110), Vector2(0, 150), Vector2(70, 620), Vector2(-90, 1050), Vector2(80, 1250), Vector2(0, 900)],
	"cat": [Vector2(300, 110), Vector2(0, 150), Vector2(-60, 700), Vector2(40, 1000), Vector2(-60, 1300)],
	"goat": [Vector2(-340, 110), Vector2(0, 150), Vector2(60, 600), Vector2(-50, 1000), Vector2(-100, 1380)],
	"inspector": [Vector2(420, 110), Vector2(0, 150), Vector2(20, 700), Vector2(0, 980)],
	"hawi": [Vector2(-420, 110), Vector2(0, 150), Vector2(0, 760)],
}

## How long the viewer takes to walk up to something and back.
const WALK_TIME := 0.8
## From where the stage is looked at closely: from the side of the guests, a little from above.
const CLOSE_VIEW := Vector3(0, 0.46, -0.89)
## How far the picture jumps when the room shakes as hard as it can, in metres, and how much calmer
## it gets every second.
const SHAKE := 0.34
const CALMING := 1.7

## The stage of a big night, or null.
var stage: PartyStage
## Where somebody performs on another night, or null.
var corner: GuestShow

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
## The bubbles are in the way when the viewer looks at something closely, or goes around.
var _is_away := false
## From 0 to 1.
var _shaking := 0.0


## Builds the room. [param street] is the picture of what is outside, [param photos] those of
## the places where the player finished every night.
func open(shift: Shift, street: Texture2D, is_night: bool, photos: Array[Texture2D] = []) -> void:
	_shift = shift
	var depth := shift.floor_plan.depth / 100.0
	_light = CafeLight.new(is_night, depth)
	_light.is_dim = shift.setup.is_dim
	if GuestShow.is_expected(shift.setup):
		corner = GuestShow.new(shift)
		add_child(corner)
	_crowd = CafeCrowd.new(shift, corner)
	add_child(_light)
	var standing := Content.stage(shift.setup.looks.get("stage", 0))
	add_child(CafeRoom.new(shift.floor_plan, standing, street, is_night, photos))
	add_child(BoughtThings.new(shift.floor_plan, shift.setup.looks, standing))
	add_child(DecorThings.new(shift.floor_plan, shift.setup.looks))
	for thing in shift.setup.things:
		var node := CafeThing.new(Content.all.things[thing], depth)
		if node.position.z < CafeRoom.FRONT + AT_DOOR and node.top() > IN_THE_WAY:
			CafeRoom.hang_over_door(node)
		add_child(node)
	if shift.party:
		stage = PartyStage.new(shift.party.plan, shift.setup.content)
		add_child(stage)
	_ashes = _make_ashes()
	add_child(_ashes)
	add_child(_crowd)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.near = 0.5
	_camera.far = 60.0
	_camera.transform = _counter_view()
	CafeRoom.look_in(_camera, false)
	add_child(_camera)
	_camera.make_current()
	if stage:
		_go_to_door()
	resized.connect(_fit)
	_fit()
	_add_bubbles()


## Moves everyone on. Slower or not at all while the player is busy with something else.
func step(delta: float) -> void:
	_crowd.step(delta)
	if stage:
		stage.step(delta)
	if _intruder:
		_intruder.step(delta)
	if _bus:
		_bus.step(delta)
	_show_bubbles()


func _process(delta: float) -> void:
	if _shaking <= 0.0:
		return
	_shaking = maxf(0.0, _shaking - delta * CALMING)
	var far := _shaking * _shaking * SHAKE
	_camera.h_offset = randf_range(-far, far)
	_camera.v_offset = randf_range(-far, far)


## The room shakes, from 0 to 1. Whoever turned off the vibration does not want this either.
func shake(strength: float) -> void:
	if Settings.is_on("vibration"):
		_shaking = maxf(_shaking, strength)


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


## Walks up to a point of the room, until [method look_back].
func look_closer(at: Vector3, distance: float) -> void:
	_is_away = true
	_show_bubbles()
	_crowd.make_way(true)
	_walk_to(Transform3D(Basis.IDENTITY, at + CLOSE_VIEW * distance).looking_at(at))


func look_back() -> void:
	_is_away = false
	_crowd.make_way(false)
	_walk_to(_door_view() if stage else _counter_view())


func _walk_to(view: Transform3D) -> void:
	var from := _camera.transform
	var walk := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	walk.tween_method(func(part: float) -> void: _camera.transform = from.interpolate_with(view, part), 0.0, 1.0, WALK_TIME)


## The evening begins as always. Then the viewer goes around the café, to where they see the
## stage from the front.
func _go_to_door() -> void:
	_is_away = true
	var turn := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turn.tween_method(_turn_around, 0.0, 1.0, TURN_TIME).set_delay(BEFORE_TURN)
	turn.tween_callback(func() -> void: _is_away = false)


## [param part] is 0 at the counter and 1 at the door.
func _turn_around(part: float) -> void:
	var depth := _shift.floor_plan.depth / 100.0
	var first := LOOK_AT + Vector3(0, 0, DEEPER.z * depth)
	var middle := first.lerp(DOOR_LOOK_AT, part)
	var away := (EYE + DEEPER * depth - first).lerp((DOOR_EYE - DOOR_LOOK_AT) * Vector3(1, 1, -1), part)
	var aside := sin(part * PI)
	var eye := middle + Vector3(aside * away.z * TURN_ASIDE, away.y * (1.0 - aside * TURN_DIP), cos(part * PI) * away.z)
	_camera.transform = Transform3D(Basis.IDENTITY, eye).looking_at(middle)
	CafeRoom.look_in(_camera, part > 0.5)


func _counter_view() -> Transform3D:
	var depth := _shift.floor_plan.depth / 100.0
	return Transform3D(Basis.IDENTITY, EYE + DEEPER * depth).looking_at(LOOK_AT + Vector3(0, 0, DEEPER.z * depth))


func _door_view() -> Transform3D:
	return Transform3D(Basis.IDENTITY, DOOR_EYE).looking_at(DOOR_LOOK_AT)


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
		"quarrel" when stage:
			return to_view(stage.middle())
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
	elif corner and corner.is_on and event.position.distance_to(to_view(corner.middle())) < TAP_REACH:
		performer_tapped.emit()
	elif event.position.distance_to(to_view(CafeRoom.RADIO_AT)) < RADIO_REACH:
		radio_tapped.emit()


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
		bubble.visible = not _is_away and party != null and (party.is_waiting() or party.state == Guest.State.PAYING)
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
