extends TestCase
## The room, and the people in it, follow the shift.

const STEP := 0.05

var _shift: Shift
var _crowd: CafeCrowd


func _open(night := "cairo-10") -> void:
	var setup := ShiftSetup.from_night(Content.night(night), 0, Content.all, 0)
	_shift = Shift.new(setup, 5)
	_crowd = CafeCrowd.new(_shift)
	add_child(_crowd)


func _run(seconds: float) -> void:
	for i in ceili(seconds / STEP):
		_shift.step(STEP)
		_crowd.step(STEP)


func test_every_chair_can_be_reached_from_the_street() -> void:
	for count in range(2, CafeFloor.MAX_TABLES + 1):
		var plan := CafeFloor.new(count)
		for table in count:
			for chair in CafeFloor.CHAIRS.size():
				var spot := plan.beside_chair(table, chair)
				is_true(not plan.is_blocked(spot), "%d tables: there is room beside chair %d of table %d" % [count, chair, table])
				var way := plan.way_in(table, chair, 1.0)
				equal(way[-1], spot)
				is_true(spot.distance_to(plan.chair_spot(table, chair)) < 60.0, "close enough to sit down")


func test_friends_get_a_chair_each() -> void:
	var plan := CafeFloor.new(6)
	for table in 6:
		for count in range(1, 5):
			var seats := Array(plan.seats(table, count))
			equal(seats.size(), count)
			for seat: int in seats:
				equal(seats.count(seat), 1)
			is_true(plan.arrival_time(table, count) > 1.5 and plan.arrival_time(table, count) < 9.0, "they arrive in good time")


func test_guests_walk_in_and_are_seated_when_the_shift_says_so() -> void:
	_open()
	var seated := 0
	for i in ceili(30.0 / STEP):
		_run(STEP)
		for guest in _shift.guests:
			if guest == null or guest.waited < 0.3:
				continue
			for patron: Patron in _crowd._parties[guest.id]:
				seated += 1
				is_true(patron.person.seat_part() > 0.5, "%s is on the chair when the order is taken" % guest.who)
	is_true(seated > 0, "somebody came")


func test_the_party_has_as_many_people_as_drinks() -> void:
	_open()
	_run(12.0)
	for guest in _shift.guests:
		if guest:
			equal(_crowd._parties[guest.id].size(), guest.drinks.size())


func test_those_who_leave_get_up_and_go() -> void:
	_open()
	_run(14.0)
	var table := 0
	while _shift.guests[table] == null or not _shift.guests[table].is_waiting():
		table += 1
	var leaver := _shift.guests[table]
	var patron: Patron = _crowd._parties[leaver.id][0]
	leaver.patience = 0.0
	_run(0.3)
	is_true(not _crowd._parties.has(leaver.id), "not a guest any more")
	equal(patron.stage, Patron.Stage.RISING)
	_run(1.5)
	equal(patron.stage, Patron.Stage.LEAVING)
	_run(12.0)
	equal(patron.stage, Patron.Stage.GONE)
	is_true(patron.person.is_queued_for_deletion(), "and cleaned up")


func test_nobody_is_left_behind_after_a_long_night() -> void:
	_open()
	_run(70.0)
	var inside := 0
	for guest in _shift.guests:
		if guest:
			inside += guest.drinks.size()
	await get_tree().process_frame
	var people := _crowd.get_children().filter(func(node: Node) -> bool: return node is Person3D)
	# Three who work here and up to two passing by.
	is_true(people.size() <= inside + _crowd._leaving.size() + 5, "%d people for %d guests" % [people.size(), inside])


func test_the_tray_carries_what_the_waiter_has() -> void:
	_open()
	for i in ceili(40.0 / STEP):
		for guest in _shift.guests:
			if guest and guest.state == Guest.State.WAITING:
				_shift.waiter.call_to(guest)
		_run(STEP)
		equal(_crowd._tray.visible, not _shift.waiter.tray.is_empty())
	is_true(_shift.served > 0, "somebody was served")


func test_the_room_can_be_built_for_every_number_of_tables() -> void:
	for count in range(2, CafeFloor.MAX_TABLES + 1):
		var room := CafeRoom.new(CafeFloor.new(count), Content.stage(count), null, count % 2 == 0)
		add_child(room)
		is_true(room.get_child_count() > 10, "there is a room")


func test_everything_the_shop_sells_can_be_shown() -> void:
	var known := EngineInfo.FEATURES.keys().filter(func(feature: String) -> bool: return feature.begins_with("look."))
	for feature: String in known:
		var look := feature.trim_prefix("look.")
		for tables in [2, 8]:
			var seen := 0
			var plan := CafeFloor.new(tables)
			var looks: Dictionary[String, int] = {look: 8}
			for things: Node3D in [BoughtThings.new(plan, looks, Content.stage(0)), DecorThings.new(plan, looks)]:
				seen += things.get_child_count()
				things.free()
			is_true(seen > 0 or look == "stage", "%s with %d tables" % [look, tables])


func test_the_room_shakes_and_comes_to_rest() -> void:
	var view := CafeView.new()
	add_child(view)
	view.open(Shift.new(ShiftSetup.from_night(Content.night("cairo-02"), 0, Content.all), 1), null, false)
	view.shake(1.0)
	view.shake(0.2)
	view._process(0.01)
	is_true(view._shaking > 0.9 and view._camera.h_offset != 0.0, "the hardest counts")
	for i in 30:
		view._process(0.05)
	equal(view._camera.h_offset, 0.0, "to the side:")
	equal(view._camera.v_offset, 0.0, "up:")
	Settings._on.vibration = false
	view.shake(1.0)
	equal(view._shaking, 0.0, "turned off:")
	Settings._on.vibration = true


func test_every_event_can_be_seen() -> void:
	var setup := ShiftSetup.from_night(Content.night("cairo-02"), 0, Content.all)
	var view := CafeView.new()
	add_child(view)
	view.open(Shift.new(setup, 1), null, false)
	# A quarrel needs the stage of a match. See test_party_screens.gd.
	for kind: String in Shift.EVENT_TIMES.keys().filter(func(event: String) -> bool: return event != "quarrel"):
		view.let_in(kind, Shift.EVENT_TIMES[kind])
		for i in 20:
			view.step(STEP)
		is_true(view._bus != null if kind == "bus" else view.has_intruder(), kind + " is there")
		if view.has_intruder():
			is_true(view._intruder.middle().length() > 0.5, kind + " has a place")
	view.let_in("")
	is_true(not view.has_intruder() and view._bus == null, "all gone")
