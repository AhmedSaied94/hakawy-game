extends TestCase
## Singers and drummers who perform on an ordinary night.

const STEP := 0.05

var _shift: Shift
var _show: GuestShow
var _crowd: CafeCrowd
var _told: PackedStringArray = []


func _open(night: Dictionary) -> void:
	_shift = Shift.new(ShiftSetup.from_night(night, 0, Content.all), 5)
	_show = GuestShow.new(_shift)
	_crowd = CafeCrowd.new(_shift, _show)
	_show.set_process(false)
	_show.began.connect(func(act: String) -> void: _told.append("began " + act))
	_show.ended.connect(func(act: String) -> void: _told.append("ended " + act))
	add_child(_show)
	add_child(_crowd)


## The night goes on, with a player who serves everybody at once.
func _run(seconds: float) -> void:
	for i in ceili(seconds / STEP):
		for table in _shift.guests.size():
			if _shift.tap(table):
				_shift.pay(table)
		_shift.step(STEP)
		_crowd.step(STEP)
		_show._process(STEP)


func _run_until(what: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0 and not what.call():
		_run(STEP)
		left -= STEP
	return what.call()


func test_the_wedding_brings_its_drummers() -> void:
	_open(Content.night("cairo-06"))
	is_true(_run_until(func() -> bool: return _show.is_on, 40.0), "they came")
	equal(_show.act, "duffs")
	is_true(_shift.time < 14.0, "before the drum begins, or soon after: %.1f" % _shift.time)
	equal(_show._people.size(), 2, "drummers:")
	for person in _show._people:
		is_true(person.act == PersonMoves.Act.DRUM and not person.is_walking(), "everybody drums")
		is_true(person.position.length() < 1.0, "on the rug")
	_run(GuestShow.LENGTH + 0.5)
	equal(_told, PackedStringArray(["began duffs", "ended duffs"]))
	is_true(_show._people.is_empty(), "nobody is left on the rug")


func test_badria_sings_after_her_drink() -> void:
	_open(Content.night("cairo-05"))
	var was_seated := [false]
	_shift.guest_sat.connect(func(guest: Guest) -> void: was_seated[0] = was_seated[0] or guest.who == "guest")
	is_true(_run_until(func() -> bool: return _show.is_on, 85.0), "she sings")
	is_true(was_seated[0], "first she had something")
	equal(_show.act, "badria")
	var singer := _show._people[0]
	is_true(singer.act == PersonMoves.Act.SING and singer.is_talking, "her mouth moves")
	is_true(_show._stand != null, "there is a microphone")
	is_true(_show.middle().distance_to(CafeRoom.at(GuestShow.PLACE, 1.0)) < 1.0, "before the counter")


func test_who_got_nothing_does_not_perform() -> void:
	_open(Content.night("cairo-05"))
	var is_here := func() -> bool: return _shift.guests.any(func(guest: Guest) -> bool:
		return guest != null and guest.who == "guest" and guest.state == Guest.State.WAITING)
	is_true(_run_until(is_here, 80.0), "she came")
	for guest in _shift.guests:
		if guest and guest.who == "guest":
			guest.patience = 0.0
	_run(10.0)
	equal(_told, PackedStringArray(), "told:")


func test_nobody_sits_at_a_table_and_performs() -> void:
	var setup := ShiftSetup.from_night(Content.night("cairo-08"), 0, Content.all)
	is_true(setup.on_stage.has("dj") and not setup.people.has("dj"), "he works tonight")
	is_true(Content.night("cairo-08").shift.people.has("dj"), "the night itself stays as it is")


func test_a_guest_who_performs_comes_once() -> void:
	var night := Content.night("cairo-01").duplicate(true)
	night.shift.people = ["dj", "n1"]
	night.shift.groups = 0.0
	_open(night)
	var visits := [0]
	_shift.guest_sat.connect(func(guest: Guest) -> void: visits[0] += int(guest.who == "dj"))
	_run(60.0)
	equal(visits[0], 1, "visits:")
	equal(_told.count("began cassette"), 1, "performances:")


func test_the_night_ends_for_them_too() -> void:
	_open(Content.night("cairo-06"))
	_run_until(func() -> bool: return _show.is_on, 40.0)
	_shift._close()
	_run(STEP)
	is_true(not _show.is_on and _show.act.is_empty(), "they stop")
	_run(3.0)
	is_true(_show.act.is_empty(), "and nobody else begins")


func test_who_is_still_on_the_way_turns_around_at_the_end() -> void:
	_open(Content.night("cairo-06"))
	is_true(_run_until(func() -> bool: return _show.act == "duffs", 40.0) and not _show.is_on, "they come in")
	_shift._close()
	_run(8.0)
	equal(_told, PackedStringArray(), "nobody begins behind the result:")
	is_true(_show.act.is_empty() and _show._people.is_empty(), "they went home")


func test_the_whole_act_stays_from_the_tables() -> void:
	var night := Content.night("cairo-01").duplicate(true)
	night.shift.people = ["singer", "tabla", "n1", "n2"]
	night.shift.groups = 0.0
	_open(night)
	_shift._seat(0)
	while _shift.guests[0].who != "singer":
		_shift._seat(0)
	for i in 40:
		_shift._seat(1)
		is_true(_shift.guests[1].who in ["n1", "n2"], "%s plays later" % _shift.guests[1].who)


func test_the_special_guest_does_not_perform_by_the_clock() -> void:
	var checker := PackChecker.new()
	checker._acts = Content.all.acts
	checker._check_vip_is_free({"vip": {"who": "guest"}, "shows": [{"act": "duffs", "at": 5}]}, "test")
	equal(checker.problems.size(), 0, "somebody else does:")
	checker._check_vip_is_free({"vip": {"who": "guest"}, "shows": [{"act": "badria", "at": 5}]}, "test")
	equal(checker.problems.size(), 1, "she would be there twice:")


func test_the_corner_is_there_when_it_is_needed() -> void:
	for id: String in ["cairo-05", "cairo-06", "cairo-08", "cairo-12"]:
		is_true(GuestShow.is_expected(ShiftSetup.from_night(Content.night(id), 0, Content.all)), id)
	is_true(not GuestShow.is_expected(ShiftSetup.from_night(Content.night("cairo-01"), 0, Content.all)), "not on a quiet night")
	var party := ShiftSetup.from_party(party_plan("sebou", ["badria"]), Content.night("cairo-06"), Content.all)
	is_true(not GuestShow.is_expected(party) and party.shows.is_empty(), "a big night has a stage")


func test_what_is_wrong_with_a_show() -> void:
	var pack := {"id": "test", "act": "duffs", "at": 5}
	equal(_problems([pack.merged({})]).size(), 1, "an unknown field is a typing mistake:")
	equal(_problems([{"act": "duffs", "at": 5}]), PackedStringArray())
	for shows: Variant in ["duffs", ["duffs"], [{"act": "nobody", "at": 5}], [{"act": "duffs"}], [{"act": "duffs", "at": -1}],
		[{"act": "decor", "at": 5}], range(9)]:
		is_true(not _problems(shows).is_empty(), "%s is refused" % [shows])


func _problems(shows: Variant) -> PackedStringArray:
	var checker := PackChecker.new()
	checker._knows_names = true
	checker._acts = Content.all.acts
	checker._check_shows(shows, "test")
	equal(checker.level, EngineInfo.level_of("shift.shows"), "older games leave it alone:")
	return checker.problems
