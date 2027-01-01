extends TestCase

const NIGHT := "cairo-06"

var _screen: ShiftScreen


func _enter_tree() -> void:
	_screen = load("res://game/shift_screen.tscn").instantiate()
	_screen.night = Content.night(NIGHT)
	add_child(_screen)
	_screen.set_process(false)


## Brings a party to the point where it wants to pay.
func _somebody_pays() -> int:
	var shift := _screen._shift
	for i in 3000:
		for table in shift.guests.size():
			var guest := shift.guests[table]
			if guest and guest.state == Guest.State.PAYING:
				return table
			if guest and guest.state == Guest.State.WAITING:
				shift.tap(table)
		shift.step(0.05)
	return -1


func test_the_drummers_wait_until_the_till_is_closed() -> void:
	var table := _somebody_pays()
	_screen._open_cash(table)
	var till := _screen._panel
	_screen._shift.event = "drum"
	_screen._start_event("drum")
	_screen._process(0.01)
	is_true(_screen._panel == till, "the till stays open")
	equal(_screen._panels.get_child_count(), 1, "panels:")
	till.paid.emit(0.0)
	is_true(_screen._shift.guests[table] == null, "the right party has paid")
	_screen._process(0.01)
	is_true(_screen._panel is DrumPanel, "now the drums")


func test_an_order_whose_guest_left_is_not_poured() -> void:
	_screen._to_pour.append(DrinkOrder.new())
	_screen._process(0.01)
	is_true(_screen._panel == null, "nothing to pour")
	equal(_screen._to_pour.size(), 0, "waiting:")


func test_the_ball_and_the_cat_are_touched_where_they_are() -> void:
	for kind in ["ball", "cat"]:
		_screen._start_event(kind)
		_screen._process(0.5)
		is_true(_screen._event.texture_normal == null, "no picture lies over the " + kind)
		is_true(_screen.get_node("%Ring").visible, "a ring shows the " + kind)
		var middle := _screen._event.position + _screen._event.size / 2.0
		is_true(middle.distance_to(_screen._cafe.intruder_at()) < 1.0, "the ring is around the " + kind)
	_screen._start_event("dark")
	_screen._process(0.01)
	is_true(_screen._event.texture_normal != null and not _screen.get_node("%Ring").visible, "the fuse is a picture")


func test_some_events_take_three_taps() -> void:
	for kind in ["dark", "coal", "wind"]:
		_screen._shift.event = kind
		_screen._start_event(kind)
		for i in 2:
			_screen._event.pressed.emit()
		equal(_screen._shift.event, kind, "after two taps:")
		_screen._event.pressed.emit()
		equal(_screen._shift.event, "", "after three, %s:" % kind)
		is_true(not _screen._event.visible, "nothing left to tap")


func test_there_is_nothing_to_tap_on_a_bus() -> void:
	_screen._shift.event = "bus"
	_screen._start_event("bus")
	is_true(not _screen._event.visible, "no ring")


func test_every_event_and_goal_has_its_words() -> void:
	for feature: String in EngineInfo.FEATURES:
		if feature.begins_with("event.") and feature != "event.drum":
			is_true(ShiftScreen.EVENT_WORDS.has(feature.trim_prefix("event.")), feature)
		if feature.begins_with("goal."):
			is_true(ShiftScreen.GOAL_WORDS.has(feature.trim_prefix("goal.")), feature)


func test_a_first_win_shows_what_the_shop_got() -> void:
	Progress._file = "user://test_screen.json"
	Progress.stars.clear()
	Progress.stars["cairo-01"] = 1
	var wanted := Content.all.arrivals(2)
	is_true(not wanted.is_empty(), "the second night brings something")
	var result := ShiftResult.new()
	result.is_won = true
	_screen._show_result(result)
	var panel: ResultPanel = _screen._panel
	equal(panel.arrivals, wanted)
	equal(panel.get_node("%Things").get_child_count(), wanted.size(), "pictures:")
	_screen._show_result(result)
	equal(_screen._panel.arrivals.size(), 0, "only once:")
	Progress.stars.clear()


func test_bodies_are_ready_before_their_moment() -> void:
	var setup := ShiftSetup.from_night(Content.night("cairo-10"), 0, Content.all, 0, {"helper": 1} as Dictionary[String, int])
	var names := CafeCrowd.who_may_come(setup)
	is_true(names.has("seha") and names.has("samir"), "the inspector and the second waiter")


func test_whoever_performs_is_announced_and_heard() -> void:
	var corner := _screen._cafe.corner
	corner.act = "duffs"
	corner.is_on = true
	corner.began.emit("duffs")
	is_true(Content.all.acts.duffs.name in _screen._message.text, "the player is told who it is: " + _screen._message.text)
	is_true(Sounds._is_performing, "their song instead of the radio")
	_screen._cafe.performer_tapped.emit()
	is_true(corner._thrown.get_child_count() > 0, "the player throws something")
	corner.ended.emit("duffs")
	is_true(not Sounds._is_performing, "the radio again")


func test_a_guest_does_not_silence_whoever_performs() -> void:
	var sounds := _screen._sounds
	var song: AudioStream = Content.recording("parties/badria-song")
	sounds._play_for(song)
	sounds.start_act("duffs")
	var playing := Sounds._stage.stream
	is_true(playing != song, "the drummers are heard")
	var guest := Guest.new()
	guest.who = "regular"
	sounds._greet(guest)
	is_true(Sounds._stage.stream == playing, "and nobody else")
	sounds.end_act("duffs")


func test_a_ball_that_hits_the_tables_shakes_the_room() -> void:
	_screen._start_event("ball")
	var at_first := _screen._cafe._shaking
	is_true(at_first > 0.0, "it flies in")
	_screen._shift.event_missed.emit("ball")
	is_true(_screen._cafe._shaking > at_first, "and hits something")
