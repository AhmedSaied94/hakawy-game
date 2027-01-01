class_name HomeView
extends OpenAirView
## The player's café from the street, with its people in front of it. When the game starts the iron
## shutter is down. It rolls up, those who work there come out, and the viewer steps back.

## The shutter is up and the viewer stands still.
signal opened
signal radio_tapped

const Act := PersonMoves.Act
## From here the whole café is seen, this many degrees wide on a phone.
const EYE := Vector3(0, 2.5, 14.0)
const LOOK_AT := Vector3(0, 1.62, 0)
const SEEN_WIDTH := 23.2
## In front of the shutter: how far away, what is in the middle, and how much is seen in metres.
const DOOR_AWAY := 6.0
const DOOR_MIDDLE := 1.36
const DOOR_SEEN := 2.9
const SHUTTER_AT := Vector3(0, 0, 1.05)
## Seconds: a look at the closed shutter, also while the people are not ready yet, rolling it up, and
## stepping back while it still moves.
const BEFORE := 0.5
const LONGEST_BEFORE := 2.5
const ROLL := 1.5
const STEP_BACK_AFTER := 0.9
const STEP_BACK := 2.0
const SWING := 0.05
const ROUND_TRIP := 20.0

const MARQUEE_AT := Vector3(0, 4.7, 0.1)
const SIGN_AT := Vector3(0, 3.06, 0.14)
const SIGN_WIDTH := 2.7
const TABLES: PackedVector2Array = [Vector2(-1.9, 1.1), Vector2(2.0, 1.1)]
const CHAIR_ASIDE := 0.58
const RADIO_AT := Vector3(1.28, 0, 3.75)
const RADIO_TURN := -0.3
const RADIO_ZOOM := 0.34
const RADIO_TABLE := 0.475
const RADIO_REACH := 74.0
## Who stands there: in the middle and beside them. The others come from the street.
const HOSTS: PackedStringArray = ["waiter", "boss"]
const SPOTS: PackedVector2Array = [Vector2(0, 3.5), Vector2(-0.82, 3.0), Vector2(0.72, 2.7), Vector2(-1.5, 2.4), Vector2(1.45, 2.2),
	Vector2(0.34, 1.9)]
const ACTS: Array[Act] = [Act.NONE, Act.HIP, Act.CHAT, Act.CLAP, Act.NONE, Act.CHAT]
## Everybody looks a little towards the middle.
const TURN_IN := 0.2
## Before that the hosts stand behind the shutter, this far apart, and the guests are in the street.
const INSIDE := Vector2(0.3, 0.5)
const FROM_STREET := 3.4
const PACE := 1.5

var _shutter := Shutter.new()
var _marquee := Marquee.new()
var _radio := OldRadio.new()
var _names: PackedStringArray = []
var _people: Dictionary[String, Person3D] = {}
## 0 is in front of the shutter, 1 is where the whole café is seen.
var _back := 0.0
var _time := 0.0
## Do the people come in from somewhere, or do they stand there already?
var _comes_in := false
var _is_closed := false
var _opening: Tween


func _ready() -> void:
	super()
	_names = _who_comes()
	# New packs make the game forget the bodies it has read.
	Content.changed.connect(_prepare_people)
	_prepare_people()
	_build()
	_place_camera()
	resized.connect(_place_camera)


## Everybody only once, whatever the pack says.
static func _who_comes() -> PackedStringArray:
	var names := HOSTS.duplicate()
	for guest: String in Content.all.street.get("guests", []):
		if guest not in names and names.size() < SPOTS.size():
			names.append(guest)
	return names


func _prepare_people() -> void:
	Content.prepare_people(_names)


func _process(delta: float) -> void:
	_time += delta
	_place_camera()
	for person: Person3D in _people.values():
		if person:
			person.step(delta)
	_call_next()
	if _is_closed and (_time > LONGEST_BEFORE or (_time > BEFORE and _people.size() == _names.size())):
		_roll_up()


func _gui_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if is_opening():
		skip()
	elif _on_screen(_radio.global_position + Vector3.UP * 0.25).distance_to(event.position) < RADIO_REACH:
		radio_tapped.emit()


## Opens the café. Without [param is_first_time] it is open already.
func open(is_first_time: bool) -> void:
	_is_closed = is_first_time
	_comes_in = is_first_time
	if not is_first_time:
		_finish()


func is_opening() -> bool:
	return _is_closed or _opening != null


func skip() -> void:
	if _opening:
		_opening.kill()
	_comes_in = false
	for i in _people.size():
		_put_in_place(i)
	_finish()


## Does the radio play? Its eye shines then. [param tuned] is where the needle stands.
func show_radio(is_on: bool, tuned: float) -> void:
	_radio.is_on = is_on
	_radio.tuned = tuned


func _roll_up() -> void:
	_is_closed = false
	Sounds.play("open")
	_opening = create_tween().set_parallel()
	_opening.tween_property(_shutter, "lifted", 1.0, ROLL).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_opening.tween_callback(_step_back).set_delay(STEP_BACK_AFTER)
	_opening.tween_property(self, "_back", 1.0, STEP_BACK).set_delay(STEP_BACK_AFTER) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_opening.chain().tween_callback(_finish)


func _step_back() -> void:
	_marquee.turn_on()
	for i in _people.size():
		_bring_out(i)


func _finish() -> void:
	_is_closed = false
	_opening = null
	_shutter.lifted = 1.0
	_back = 1.0
	_marquee.turn_on(true)
	opened.emit()


func _build() -> void:
	var street := Content.all.street
	_add(StreetScenery.home_ground())
	_add(StreetScenery.tall_front())
	_add(Recipe.mesh(street.get("ours", [])))
	_marquee.position = MARQUEE_AT
	add_child(_marquee)
	var words: String = Progress.cafe_name if Progress.cafe_name else "فرع " + Content.all.places[Journey.newest_place()].name
	var letters := SignLetters.new(words, SIGN_WIDTH)
	letters.position = SIGN_AT
	add_child(letters)
	_shutter.position = SHUTTER_AT
	add_child(_shutter)
	_add_neighbours()
	_add_tables(Content.stage(Progress.upgrades.get(Progress.CAFE, 0)))
	_add(StreetScenery.radio_table(), Transform3D(Basis(Vector3.UP, RADIO_TURN), RADIO_AT))
	_radio.scale = Vector3.ONE * RADIO_ZOOM
	_radio.rotation.y = RADIO_TURN
	_radio.position = RADIO_AT + Vector3.UP * RADIO_TABLE
	add_child(_radio)


func _add_neighbours() -> void:
	var sights := Content.all.sights
	var around: Array[Array] = [["tall_house", Vector3(-4.1, 0, -1.6), 0.25, 1.3], ["white_house", Vector3(4.1, 0, -1.7), -0.25, 1.75],
		["mosque", Vector3(-3.4, 0, -9), 0.0, 2.1], ["lamp", Vector3(-2.6, 0, 3.4), 0.0, 1.25]]
	for sight in around:
		if sights.has(sight[0]):
			_add(Recipe.mesh(sights[sight[0]].parts), Transform3D(Basis(Vector3.UP, sight[2]).scaled(Vector3.ONE * sight[3]), sight[1]))


func _add_tables(stage: Dictionary) -> void:
	var table := Recipe.mesh(stage.table)
	var chair := Recipe.mesh(stage.chair)
	for spot in TABLES:
		var side := signf(spot.x)
		_add(table, Transform3D(Basis.IDENTITY, Vector3(spot.x, 0, spot.y)))
		_add(chair, Transform3D(Basis(Vector3.UP, -1.3 * side), Vector3(spot.x + CHAIR_ASIDE * side, 0, spot.y + 0.2)))


## One person at a time, in order, so that the picture never stands still for long.
func _call_next() -> void:
	var i := _people.size()
	if i == _names.size() or not Content.is_person_ready(_names[i]):
		return
	var model := Content.person_model(_names[i])
	# Without a body the place stays empty.
	_people[_names[i]] = null
	if model == null:
		return
	var person := Person3D.new(model)
	person.position = _first_place(i) if _comes_in else _spot(i)
	person.facing = _facing(i)
	person.rotation.y = person.facing
	person.walking_speed = PACE
	person.act = ACTS[i]
	if i == 0:
		person.carried = Furniture.tray_of_tea(4)
		# There is no room for it behind the shutter.
		person.carried.visible = not _comes_in
	add_child(person)
	_people[_names[i]] = person
	if _comes_in and _back > 0.0:
		_bring_out(i)


func _bring_out(i: int) -> void:
	var person: Person3D = _people[_names[i]]
	if person == null:
		return
	if person.carried:
		person.carried.visible = true
	person.arrived.connect(func() -> void: person.facing = _facing(i), CONNECT_ONE_SHOT)
	person.walk([_spot(i)])


func _put_in_place(i: int) -> void:
	var person: Person3D = _people[_names[i]]
	if person == null:
		return
	person.walk([])
	person.position = _spot(i)
	person.facing = _facing(i)
	person.rotation.y = person.facing
	if person.carried:
		person.carried.visible = true


static func _facing(i: int) -> float:
	return -signf(SPOTS[i].x) * TURN_IN


static func _spot(i: int) -> Vector3:
	return Vector3(SPOTS[i].x, 0.02, SPOTS[i].y)


static func _first_place(i: int) -> Vector3:
	if i < HOSTS.size():
		return Vector3(INSIDE.x * (1.0 if i == 0 else -1.0), 0.02, INSIDE.y)
	return Vector3(FROM_STREET * signf(SPOTS[i].x), 0.02, SPOTS[i].y)


func _place_camera() -> void:
	var angle := sin(_time * TAU / ROUND_TRIP) * SWING * _back
	var middle := Vector3(0, DOOR_MIDDLE, SHUTTER_AT.z).lerp(LOOK_AT, _back)
	var eye := Vector3(0, DOOR_MIDDLE, SHUTTER_AT.z + DOOR_AWAY).lerp(LOOK_AT + (EYE - LOOK_AT).rotated(Vector3.UP, angle), _back)
	_camera.fov = lerpf(_tall_at_door(), _tall(SEEN_WIDTH), _back)
	_camera.look_at_from_position(eye, middle)


## The picture that is shown while the game loads covers the screen, so this view does too.
func _tall_at_door() -> float:
	var shape := size.x / maxf(size.y, 1.0)
	var seen := DOOR_SEEN * minf(1.0, WIDEST / shape)
	return rad_to_deg(2.0 * atan(seen / 2.0 / DOOR_AWAY))
