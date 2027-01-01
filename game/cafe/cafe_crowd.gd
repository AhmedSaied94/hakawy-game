class_name CafeCrowd
extends Node3D
## Everyone in the café: the guests of a [Shift], the waiter, the owner, the coal man, and
## people who pass by in the street. The shift decides what happens; here it is acted out.

const Act := PersonMoves.Act
const GUEST_SPEED := CafeFloor.GUEST_SPEED / 100.0
const CROSS_SPEED := 3.4
## Below this part of their patience they wave for the waiter.
const IMPATIENT := 0.35
## Seconds each of them talks before it is the next one's turn.
const TALK_TURN := 2.3
const STROLL_SPEED := 1.5
const STROLL_Z := -8.0
const STROLL_FROM := 6.5
## The cups stand between the middle of the table and the people.
const CUP_REACH := 0.36
const PIPE_REACH := Vector2(0.62, 0.58)
const MOST_ON_TRAY := 6
## The way down the middle of the café, and how near to the stage nobody is in front of it.
const AISLE := 1.5
const BEFORE_STAGE := 1.6

var _shift: Shift
var _people: Dictionary[String, Dictionary]
## Guest id to the people of that party.
var _parties: Dictionary[int, Array] = {}
var _leaving: Array[Patron] = []
var _strollers: Array[Person3D] = []
var _waiter: Person3D
var _staff: Array[Person3D] = []
var _tray := Node3D.new()
var _tray_shows := ""
## The drinks on each table.
var _served: Array[Node3D] = []
var _time := 0.0
var _until_stroller := 1.0
var _cheer_left := 0.0
## Nobody in the aisle is shown while the viewer looks at the stage from close.
var _is_aisle_clear := false
## Guests who left angry walk faster.
var _angry: Dictionary[int, bool] = {}
var _show: GuestShow


## [param show] is where guests can perform, if any of them does.
func _init(shift: Shift, show: GuestShow = null) -> void:
	_shift = shift
	_show = show
	_people = shift.setup.content.people
	_served.resize(shift.guests.size())
	Content.prepare_people(who_may_come(shift.setup))
	var depth := shift.floor_plan.depth
	_waiter = _add("waiter", shift.waiter.position)
	_hire("boss", Vector2(-385, 1355 + depth), 0.9, Act.HIP)
	_hire("coal", Vector2(300, 1375 + depth), -0.95, Act.FAN)
	if _waiter:
		var plate := MeshInstance3D.new()
		plate.mesh = Furniture.tray()
		_tray.add_child(plate)
		_tray.visible = false
		_waiter.carried = _tray
	shift.guest_left.connect(func(guest: Guest, _table: int) -> void: _angry[guest.id] = true)


## Everyone who works in the café or may visit it in a night.
static func who_may_come(setup: ShiftSetup) -> PackedStringArray:
	var names := PackedStringArray(["waiter", "boss", "coal"]) + setup.people
	if setup.vip:
		names.append(setup.vip.who)
	for party in setup.content.groups:
		if setup.people.has(party[0]):
			names.append_array(PackedStringArray(party))
	if setup.plan:
		names.append_array(PartyStage.who_comes(setup.plan, setup.content))
	else:
		names.append_array(GuestShow.who_comes(setup))
	for event: Dictionary in setup.events:
		if Intruder.PEOPLE.has(event.kind):
			names.append(Intruder.PEOPLE[event.kind][0])
	for look in setup.looks:
		if DecorThings.STAFF.has(look):
			names.append(DecorThings.STAFF[look][0])
	return names


func step(delta: float) -> void:
	_time += delta
	_cheer_left = maxf(0.0, _cheer_left - delta)
	for table in _shift.guests.size():
		var guest := _shift.guests[table]
		if guest and not _parties.has(guest.id):
			_let_in(guest, table)
	for id: int in _parties.keys():
		var table := _shift.table_of(id)
		if table < 0:
			_send_home(id)
		else:
			_act_out(_shift.guests[table], _parties[id])
	for party: Array in _parties.values():
		for patron: Patron in party:
			patron.step(delta)
	_step_leaving(delta)
	_step_waiter(delta)
	for person in _staff:
		person.step(delta)
	_step_strollers(delta)
	_lay_tables()
	_clear_aisle()


## Everyone claps along.
func cheer(seconds: float) -> void:
	_cheer_left = seconds


## Where the head of whoever orders at a table is, seated.
func head_of(table: int) -> Vector3:
	var chair := _shift.floor_plan.seats(table, 1)[0]
	return CafeRoom.at(_shift.floor_plan.chair_spot(table, chair), 1.75)


func _let_in(guest: Guest, table: int) -> void:
	var plan := _shift.floor_plan
	var names := PackedStringArray([guest.who]) + guest.friends
	var chairs := plan.seats(table, names.size())
	var side := 1.0 if guest.id % 2 else -1.0
	var party: Array[Patron] = []
	for i in mini(names.size(), chairs.size()):
		var way: PackedVector3Array = []
		for point in plan.way_in(table, chairs[i], side):
			way.append(CafeRoom.at(point))
		var person := _add(names[i], CafeFloor.STREET)
		if person == null:
			continue
		person.walking_speed = GUEST_SPEED
		var chair := CafeRoom.at(plan.chair_spot(table, chairs[i]))
		var patron := Patron.new(person, way, chair, CafeRoom.at(plan.tables[table]), i * CafeFloor.FILE_GAP / 100.0)
		patron.who = names[i]
		party.append(patron)
	_parties[guest.id] = party


func _send_home(id: int) -> void:
	for patron: Patron in _parties[id]:
		patron.leave(CROSS_SPEED if _angry.has(id) else GUEST_SPEED)
		patron.is_cross = _angry.has(id)
		_leaving.append(patron)
	_parties.erase(id)
	_angry.erase(id)


func _step_leaving(delta: float) -> void:
	for patron in _leaving:
		var was_rising := patron.stage == Patron.Stage.RISING
		patron.step(delta)
		if was_rising and patron.stage == Patron.Stage.LEAVING and not patron.is_cross and _show and _show.wants(patron.who):
			_show.invite(patron.who, patron.person.position)
			patron.stage = Patron.Stage.GONE
		if patron.stage == Patron.Stage.GONE:
			patron.person.queue_free()
	_leaving = _leaving.filter(func(patron: Patron) -> bool: return patron.stage != Patron.Stage.GONE)


## What they do on their chairs says what they want.
func _act_out(guest: Guest, party: Array) -> void:
	# Nobody talks while somebody sings. Whoever waits for nothing claps.
	var is_show := _show != null and _show.is_on
	var speaker := floori(_time / TALK_TURN + guest.id) % party.size() if party and not is_show else -1
	for i in party.size():
		var patron: Patron = party[i]
		if not patron.is_seated():
			continue
		var is_talking := party.size() > 1 and i == speaker and guest.state != Guest.State.PAYING
		var act := Act.CHAT if is_talking or party.size() == 1 else Act.NONE
		if guest.state == Guest.State.DRINKING and not is_talking:
			act = Act.DRINK
		elif _cheer_left > 0.0 or (is_show and i > 0):
			act = Act.CLAP
		elif i == 0:
			match guest.state:
				Guest.State.WAITING:
					act = Act.CALL if guest.mood() < IMPATIENT else Act.WAIT
				Guest.State.ORDERED when guest.mood() < IMPATIENT:
					act = Act.CALL
				Guest.State.PAYING:
					act = Act.CALL
		patron.person.act = act
		patron.person.is_talking = is_talking
		patron.person.look = _show.middle() if is_show else null
		if _waiter and i == 0 and guest.is_waiting():
			patron.person.look = _waiter.position + Vector3.UP * 1.6


func _step_waiter(delta: float) -> void:
	if _waiter == null:
		return
	var zika := _shift.waiter
	var place := CafeRoom.at(zika.position)
	var way := place - _waiter.position
	_waiter.position = place
	if way.length() > 0.001:
		_waiter.facing = atan2(way.x, way.z)
	var table := _shift.table_of(zika.with_guest())
	_waiter.act = Act.NONE
	if zika.doing() >= 0 and table >= 0:
		var to := CafeRoom.at(_shift.floor_plan.tables[table]) - place
		_waiter.facing = atan2(to.x, to.z)
		_waiter.act = Act.WRITE if zika.doing() == Waiter.Job.TAKE else Act.GIVE
	_fill_tray(zika)
	_waiter.move(way.length() / maxf(delta, 0.0001), delta)


func _fill_tray(zika: Waiter) -> void:
	var drinks: PackedStringArray = []
	for order in zika.tray:
		drinks.append_array(order.drinks)
	var shown := ",".join(drinks)
	if shown == _tray_shows:
		return
	_tray_shows = shown
	_tray.visible = not drinks.is_empty()
	while _tray.get_child_count() > 1:
		var old := _tray.get_child(1)
		_tray.remove_child(old)
		old.free()
	var count := mini(drinks.size(), MOST_ON_TRAY)
	for i in count:
		var cup := _cup(drinks[i])
		cup.position = Vector3(0, 0.02, 0)
		if count > 1:
			cup.position += Vector3(0.17, 0, 0).rotated(Vector3.UP, TAU * i / count)
		cup.scale = Vector3.ONE * (0.5 if _is_pipe(drinks[i]) else 0.95)
		_tray.add_child(cup)


func _lay_tables() -> void:
	for table in _served.size():
		var guest := _shift.guests[table]
		var is_laid := guest != null and guest.state == Guest.State.DRINKING
		if is_laid == (_served[table] != null):
			continue
		if is_laid:
			_served[table] = _lay(guest, table)
			add_child(_served[table])
		else:
			_served[table].queue_free()
			_served[table] = null


func _lay(guest: Guest, table: int) -> Node3D:
	var cloth := Node3D.new()
	cloth.position = CafeRoom.at(_shift.floor_plan.tables[table])
	var chairs := _shift.floor_plan.seats(table, guest.drinks.size())
	for i in mini(guest.drinks.size(), chairs.size()):
		var to := CafeFloor.CHAIRS[chairs[i]] / 100.0
		var cup := _cup(guest.drinks[i])
		cup.position = Vector3(to.x * CUP_REACH, Furniture.TABLE_HEIGHT, to.y * CUP_REACH)
		if _is_pipe(guest.drinks[i]):
			# On the floor, beside the one who smokes it.
			cup.position = Vector3(to.x * 0.7 + to.y * PIPE_REACH.x, 0, to.y * 0.7 + to.x * PIPE_REACH.y)
		cloth.add_child(cup)
		var kind: String = _drink(guest.drinks[i]).get("cup", Furniture.USUAL_CUP)
		if kind in Furniture.HOT_CUPS or kind == "shisha":
			var steam := Furniture.steam(0.45 if kind == "shisha" else 0.2)
			steam.position = cup.position + Vector3.UP * (1.1 if kind == "shisha" else 0.2)
			cloth.add_child(steam)
	return cloth


func _step_strollers(delta: float) -> void:
	_until_stroller -= delta
	if _until_stroller <= 0.0 and _strollers.size() < 2:
		_until_stroller = randf_range(3.0, 8.0)
		_send_stroller()
	for person: Person3D in _strollers.duplicate():
		person.step(delta)
		if not person.is_walking():
			_strollers.erase(person)
			person.queue_free()


func _send_stroller() -> void:
	var here := PackedStringArray(["waiter", "boss", "coal", "bride", "groom"]) + _shift.setup.on_stage + GuestShow.who_comes(_shift.setup)
	for role: Array in Intruder.PEOPLE.values() + DecorThings.STAFF.values():
		here.append(role[0])
	for guest in _shift.guests:
		if guest:
			here.append(guest.who)
			here.append_array(guest.friends)
	# Only people whose body is here already: reading one now would make the game stutter.
	var others := _people.keys().filter(func(name: String) -> bool:
		return not here.has(name) and Content.is_person_ready(name))
	if others.is_empty():
		return
	var side: float = [-1.0, 1.0].pick_random()
	var person := _add(others.pick_random(), Vector2.ZERO)
	if person == null:
		return
	person.position = Vector3(STROLL_FROM * side, 0, STROLL_Z - randf() * 0.8)
	person.walking_speed = STROLL_SPEED * randf_range(0.85, 1.2)
	person.walk([Vector3(-STROLL_FROM * side, 0, person.position.z)])
	_strollers.append(person)


## Lets the viewer see the stage from close, or everyone again.
func make_way(is_clear: bool) -> void:
	_is_aisle_clear = is_clear
	_clear_aisle()


func _clear_aisle() -> void:
	var end := CafeRoom.at(CafeFloor.STAGE_MIDDLE).z - BEFORE_STAGE
	for person in get_children():
		if person is Person3D:
			person.visible = not _is_aisle_clear or absf(person.position.x) > AISLE or person.position.z > end


func _hire(name: String, place: Vector2, facing: float, act: Act) -> void:
	var person := _add(name, place)
	if person:
		# On a big night the viewer is at the door.
		person.facing = PI - facing if _shift.floor_plan.has_stage else facing
		person.rotation.y = person.facing
		person.act = act
		_staff.append(person)


func _add(name: String, place: Vector2) -> Person3D:
	var model := Content.person_model(name)
	if model == null:
		return null
	var person := Person3D.new(model)
	person.position = CafeRoom.at(place)
	add_child(person)
	return person


func _cup(drink: String) -> MeshInstance3D:
	var about := _drink(drink)
	var cup := MeshInstance3D.new()
	cup.mesh = Furniture.drink(about.get("cup", Furniture.USUAL_CUP), Color.html(about.get("color", "a8380e")))
	return cup


func _is_pipe(drink: String) -> bool:
	return _drink(drink).get("cup", "") == "shisha"


func _drink(key: String) -> Dictionary:
	return _shift.setup.content.drinks.get(key, {})
