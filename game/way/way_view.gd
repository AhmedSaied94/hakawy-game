class_name WayView
extends OpenAirView
## The way through one place, seen from above. It follows the finger, and tells which stop was
## tapped and when the finger goes sideways to another place.

signal tapped(index: int)
signal swiped(by: int)

const SEEN_WIDTH := 34.0
const EYE := Vector3(0, 7.3, 9.0)
const LOOK_AT := Vector3(0, 0.2, -1.0)
## With water on the left the viewer stands a little nearer to it.
const TO_WATER := -0.45
## Stops per screen height that the finger moves.
const DRAG := 4.6
const SLOWING := 4.0
const GLIDE := 5.0
## A finger that moved less than this has tapped, and one that moved this far sideways has swiped.
const TAP_MOVE := 14.0
const SWIPE_MOVE := 110.0
const TAP_REACH := 78.0
const SHOP_HEIGHT := 1.2
const WAITER := "waiter"
## Where the waiter stands beside the stop, and how large.
const WAITER_ASIDE := 1.25
const WAITER_ZOOM := 0.9
const WAITER_PACE := 2.2

var _count := 0
## The stop in the middle of the view, and where the view is going, or NAN.
var _at := 0.0
var _goal := NAN
var _speed := 0.0
var _pressed_at := Vector2.INF
var _is_dragged := false
var _land: WayLand
var _waiter: Person3D
var _waiter_stop := -1
var _waiter_from := -1
var _view_aside := 0.0


func _ready() -> void:
	super()
	# New packs make the game forget the bodies it has read.
	Content.changed.connect(_prepare_waiter)
	_prepare_waiter()


func _prepare_waiter() -> void:
	Content.prepare_people([WAITER])


func _process(delta: float) -> void:
	if not is_nan(_goal):
		_at = lerpf(_at, _goal, 1.0 - exp(-delta * GLIDE))
		if absf(_at - _goal) < 0.01:
			_at = _goal
			_goal = NAN
	elif _pressed_at == Vector2.INF:
		_at += _speed * delta
		_speed *= exp(-delta * SLOWING)
	_at = clampf(_at, 0.0, maxf(0.0, _count - 1.0))
	_place_camera()
	if _waiter_stop >= 0 and _waiter == null and Content.is_person_ready(WAITER):
		_call_waiter()
	if _waiter:
		_waiter.step(delta)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed_at = event.position
			_is_dragged = false
			_speed = 0.0
			_goal = NAN
		else:
			_let_go(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_speed += 3.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -3.0
	elif event is InputEventMouseMotion and _pressed_at != Vector2.INF:
		_is_dragged = _is_dragged or event.position.distance_to(_pressed_at) > TAP_MOVE
		if _is_dragged:
			_at += event.relative.y / size.y * DRAG
			_speed = event.velocity.y / size.y * DRAG


## Shows a place. [param place] is its id, and [param nights] are its nights.
func show_way(place: String, nights: PackedStringArray) -> void:
	if _land:
		_land.queue_free()
	_send_waiter_away()
	_count = nights.size()
	var kinds: Array[WayStop.Kind] = []
	var shops: PackedStringArray = []
	var stars: PackedInt32Array = []
	for id in nights:
		kinds.append(kind_of(id))
		shops.append(Content.night(id).get("shop", ""))
		stars.append(Progress.stars.get(id, 0))
	var land: Dictionary = Content.all.lands.get(place, {})
	_land = WayLand.new(land, shops, kinds, stars)
	_view_aside = TO_WATER if land.get("water", false) else 0.0
	add_child(_land)


static func kind_of(night_id: String) -> WayStop.Kind:
	if Progress.stars.has(night_id):
		return WayStop.Kind.WON
	return WayStop.Kind.NOW if Progress.is_open(night_id, Content.all) else WayStop.Kind.SHUT


## Brings a stop into the middle, at once or smoothly.
func go_to(index: int, is_at_once := false) -> void:
	_speed = 0.0
	_goal = NAN if is_at_once else float(index)
	if is_at_once:
		_at = index
		_place_camera()


## The waiter waits beside this stop. With [param from] he first walks there from another one.
func put_waiter(index: int, from := -1) -> void:
	_waiter_stop = index
	_waiter_from = from


## Where a stop is on the screen.
func place_of(index: int) -> Vector2:
	return _on_screen(WayRoad.stop(index) + Vector3.UP * 0.2)


func is_in_view(index: int) -> bool:
	return get_rect().grow(-20.0).has_point(place_of(index))


func _let_go(at: Vector2) -> void:
	var way := at - _pressed_at
	_pressed_at = Vector2.INF
	if not _is_dragged:
		_tap(at)
	elif absf(way.x) > SWIPE_MOVE and absf(way.x) > absf(way.y) * 1.5:
		# The next place comes from the left, as in an Arabic book.
		swiped.emit(1 if way.x > 0.0 else -1)


## The nearest stop or shop under the finger.
func _tap(at: Vector2) -> void:
	var best := -1
	var least := TAP_REACH
	for i in _count:
		var stop := WayRoad.stop(i)
		var shop := Vector3(-signf(stop.x) * WayLand.SHOP_AWAY, SHOP_HEIGHT, stop.z)
		var away := minf(_on_screen(stop).distance_to(at), _on_screen(shop).distance_to(at))
		if away < least:
			least = away
			best = i
	if best >= 0:
		tapped.emit(best)


func _place_camera() -> void:
	_camera.fov = _tall(SEEN_WIDTH)
	var here := Vector3(_view_aside, 0, -_at * WayRoad.GAP)
	_camera.look_at_from_position(here + EYE, here + LOOK_AT)


func _call_waiter() -> void:
	_waiter = Person3D.new(Content.person_model(WAITER))
	_waiter.scale *= WAITER_ZOOM
	_waiter.walking_speed = WAITER_PACE
	_waiter.carried = Furniture.tray_of_tea()
	_waiter.position = _beside(_waiter_from if _waiter_from >= 0 else _waiter_stop)
	_waiter.facing = 0.0
	if _waiter_from >= 0:
		var way: PackedVector3Array = []
		for i in range(1, 8):
			way.append(WayRoad.point(lerpf(_waiter_from, _waiter_stop, i / 8.0), _count))
		way.append(_beside(_waiter_stop))
		_waiter.walk(way)
		_waiter.arrived.connect(func() -> void: _waiter.facing = 0.0)
	add_child(_waiter)


## On the side of the stop that is nearer to the middle.
static func _beside(index: int) -> Vector3:
	var stop := WayRoad.stop(index)
	return stop + Vector3(-signf(stop.x) * WAITER_ASIDE, 0.03, 0.15)


func _send_waiter_away() -> void:
	_waiter_stop = -1
	_waiter_from = -1
	if _waiter:
		_waiter.queue_free()
		_waiter = null
