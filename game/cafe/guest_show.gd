class_name GuestShow
extends Node3D
## Singers and drummers on an ordinary night: they come in from the street, or get up from their
## table, perform on a rug before the counter, and go home. They are the acts of the big nights.
##
## Nobody earns or loses anything by it. It goes on while the player is busy with something else,
## because the song does too.

signal began(act: String)
signal ended(act: String)

const Act := PersonMoves.Act
## Between the last tables and the counter, where the waiter never walks. In the units of [CafeFloor].
const PLACE := Vector2(70, 1390)
## They look a little towards the tables.
const TURN := -0.3
const SPEED := 2.6
## One behind the other.
const FILE_GAP := 0.75
const RUG_LENGTH := 2.2
## Over the long rug that the player may have bought.
const RUG_HEIGHT := 0.016
## About as long as the songs. They leave at the end of the night all the same.
const LENGTH := 30.0
## From where petals and coins come: from the tables.
const GUESTS := Vector3(-1.5, 1.0, -3.2)
const FIRST_THROW := 4.0
const THROW_EVERY := 6.5
const LIGHT_FADE := 3.0
const LIGHT := 5.0
const NOTES := 7
const NOTE_LIFE := 2.4

## The act that is here now, or an empty text.
var act := ""
var is_on := false

var _shift: Shift
var _acts: Dictionary[String, Dictionary]
var _people: Array[Person3D] = []
## What each of them does, as it is written in the pack.
var _roles: Array[Dictionary] = []
var _due: Array = []
## Everybody sings once in a night, unless the night says otherwise.
var _were_here: Dictionary[String, bool] = {}
var _left := 0.0
var _until_throw := 0.0
var _stand: CafeThing
var _thrown := ThrownThings.new()
var _light := SpotLight3D.new()
var _notes: CPUParticles3D


func _init(shift: Shift) -> void:
	_shift = shift
	_acts = shift.setup.content.acts
	_due = shift.setup.shows.duplicate()
	position = CafeRoom.at(PLACE + Vector2(0, shift.floor_plan.depth))
	rotation.y = TURN
	_notes = _make_notes()
	add_child(_lay_rug())
	add_child(_thrown)
	add_child(_make_light())
	add_child(_notes)


## Is there anybody tonight who may perform?
static func is_expected(setup: ShiftSetup) -> bool:
	if setup.plan:
		return false
	var names := setup.people + PackedStringArray([setup.vip.get("who", "")])
	return not setup.shows.is_empty() or Array(names).any(func(who: String) -> bool: return setup.content.act_of(who) != "")


## Everyone who has to be read before the night.
static func who_comes(setup: ShiftSetup) -> PackedStringArray:
	var names: PackedStringArray = []
	var coming := setup.shows.map(func(show: Dictionary) -> String: return show.act)
	for who in setup.people + PackedStringArray([setup.vip.get("who", "")]):
		coming.append(setup.content.act_of(who))
	for id: String in coming:
		names.append_array(setup.content.people_of_act(id))
	return names


## Would this guest perform if they got up now?
func wants(who: String) -> bool:
	var id := _shift.setup.content.act_of(who)
	return id != "" and act.is_empty() and not _were_here.has(id) and _shift.result == null


## A guest gets up and performs. [param from] is where they stand, in the room.
func invite(who: String, from: Vector3) -> void:
	_bring(_shift.setup.content.act_of(who), from)


func _process(delta: float) -> void:
	for person in _people:
		person.step(delta)
	_thrown.step(delta)
	var is_lit := is_on and _shift.event != "dark"
	_light.light_energy = lerpf(_light.light_energy, LIGHT if is_lit else 0.0, 1.0 - exp(-delta * LIGHT_FADE))
	if act.is_empty():
		if _due and _shift.time >= _due[0].at and _shift.result == null:
			_bring(_due.pop_front().act)
	elif not is_on:
		_wait_for_all()
	else:
		_go_on(delta)


## The player throws what belongs to the act.
func throw() -> void:
	if is_on:
		_thrown.throw(_acts[act].throws, GUESTS + Vector3(randf_range(-1.0, 1.0), 0, 0), Vector3(0, RUG_HEIGHT, 0.5))


## The middle of whoever performs.
func middle() -> Vector3:
	return transform * Vector3(0, 1.1, 0.2)


func _bring(id: String, from := Vector3.INF) -> void:
	act = id
	_were_here[id] = true
	for about: Dictionary in _acts[id].get("people", []):
		var person := PartyAct.make_person(about)
		if person == null:
			continue
		var place := person.position
		var is_guest := from != Vector3.INF and _people.is_empty()
		var way := _way_from(from) if is_guest else _way_in()
		person.position = way[0] + (way[0] - way[1]).normalized() * FILE_GAP * _people.size()
		person.walking_speed = SPEED
		way[-1] = place
		person.walk(way)
		_people.append(person)
		_roles.append(about)
		add_child(person)


func _wait_for_all() -> void:
	if _shift.result:
		_send_home()
		return
	if _people.any(func(person: Person3D) -> bool: return person.is_walking()):
		return
	is_on = true
	_left = LENGTH
	_until_throw = FIRST_THROW
	_notes.emitting = true
	var about := _acts[act]
	if about.has("stand"):
		_stand = CafeThing.new(about.stand, 0.0)
		add_child(_stand)
	for i in _people.size():
		_people[i].facing = _roles[i].turn
		_people[i].act = PartyAct.pose_of(_roles[i])
		_people[i].is_talking = _people[i].act == Act.SING
	began.emit(act)


func _go_on(delta: float) -> void:
	_left -= delta
	_until_throw -= delta
	if _until_throw <= 0.0:
		_until_throw = THROW_EVERY
		throw()
	if _left <= 0.0 or _shift.result:
		_send_home()


func _send_home() -> void:
	var gone := act
	var was_on := is_on
	act = ""
	is_on = false
	_notes.emitting = false
	if _stand:
		_stand.queue_free()
		_stand = null
	for person in _people:
		_see_off(person)
	_people.clear()
	_roles.clear()
	if was_on:
		ended.emit(gone)


## They walk out by themselves, while the next act may already come in.
func _see_off(person: Person3D) -> void:
	person.act = Act.NONE
	person.is_talking = false
	var way := _way_in()
	way.reverse()
	person.walk(way)
	var walker := Walker.new(person)
	person.add_child(walker)


## From the pavement to the rug, in the space of the rug.
func _way_in() -> PackedVector3Array:
	var side: float = [-1.0, 1.0].pick_random()
	var way: PackedVector2Array = [Vector2(CafeFloor.STREET.x * side, CafeFloor.STREET.y), CafeFloor.ENTRANCE]
	way.append_array(_shift.floor_plan.walk(CafeFloor.ENTRANCE, _spot()))
	return _to_rug(way)


func _way_from(from: Vector3) -> PackedVector3Array:
	var start := CafeRoom.under(from)
	var way: PackedVector2Array = [start]
	way.append_array(_shift.floor_plan.walk(start, _spot()))
	return _to_rug(way)


func _spot() -> Vector2:
	return PLACE + Vector2(0, _shift.floor_plan.depth)


func _to_rug(way: PackedVector2Array) -> PackedVector3Array:
	var back := transform.affine_inverse()
	var points: PackedVector3Array = []
	for point in way:
		points.append(back * CafeRoom.at(point))
	return points


func _lay_rug() -> MeshInstance3D:
	var rug := MeshInstance3D.new()
	rug.mesh = DecorThings.rug(RUG_LENGTH)
	rug.position.y = RUG_HEIGHT
	rug.rotation.y = PI / 2.0
	return rug


func _make_light() -> SpotLight3D:
	_light.position = Vector3(0, 4.2, 2.4)
	_light.rotation.x = -1.05
	_light.light_color = Color("ffe2ae")
	_light.light_energy = 0.0
	_light.spot_range = 7.0
	_light.spot_angle = 24.0
	return _light


## Notes that rise while there is music.
func _make_notes() -> CPUParticles3D:
	var shapes := Shapes.new()
	shapes.ball(CafePaint.lamp, 0.055, Vector3(-0.05, 0, 0), Vector3(1.25, 0.9, 0.6))
	shapes.box(CafePaint.lamp, Vector3(0.018, 0.24, 0.018), Vector3(0.008, 0.12, 0))
	shapes.box(CafePaint.lamp, Vector3(0.09, 0.03, 0.018), Vector3(0.05, 0.225, 0), Vector3(0, 0, -0.45))
	var notes := CPUParticles3D.new()
	notes.mesh = shapes.build()
	notes.emitting = false
	notes.amount = NOTES
	notes.lifetime = NOTE_LIFE
	notes.position = Vector3(0, 1.9, 0.2)
	notes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	notes.emission_box_extents = Vector3(0.7, 0.1, 0.1)
	notes.direction = Vector3.UP
	notes.spread = 24.0
	notes.gravity = Vector3.ZERO
	notes.initial_velocity_min = 0.45
	notes.initial_velocity_max = 0.8
	var growth := Curve.new()
	growth.add_point(Vector2(0, 0))
	growth.add_point(Vector2(0.2, 1))
	growth.add_point(Vector2(0.75, 1))
	growth.add_point(Vector2(1, 0))
	notes.scale_amount_curve = growth
	return notes


## Somebody on their way home.
class Walker:
	extends Node
	var _person: Person3D

	func _init(person: Person3D) -> void:
		_person = person

	func _process(delta: float) -> void:
		_person.step(delta)
		if not _person.is_walking():
			_person.queue_free()
