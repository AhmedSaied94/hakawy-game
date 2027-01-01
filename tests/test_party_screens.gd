extends TestCase
## The way through a big night: somebody asks, it is prepared, held, and paid.

const STEP := 0.05


func _enter_tree() -> void:
	Progress._file = "user://test_party_screens.json"
	for list: Dictionary in [Progress.stars, Progress.upgrades, Progress.hidden]:
		list.clear()
	Progress.street = Street.new()
	Progress.accounts = read_books()
	Progress.bookings = Bookings.new()
	Progress.money = 100
	Progress.fame = 0
	for id in Content.all.all_nights().slice(0, 6):
		Progress.stars[id] = 2
	Progress.street.evenings = 6


func _exit_tree() -> void:
	Progress.bookings = Bookings.new()


func _game() -> Game:
	# The shutter is up already.
	HomeScreen._was_opened = true
	var game: Game = load("res://game/game.tscn").instantiate()
	add_child(game)
	return game


func _plan(id: String, picks: Array = []) -> PartyPlan:
	var plan := PartyPlan.new()
	plan.id = id
	plan.price = 300
	plan.picks.assign(picks)
	plan.is_ready = true
	return plan


func _night(id: String, picks: Array = []) -> ShiftScreen:
	Progress.bookings.plan = _plan(id, picks)
	return _evening(Progress.bookings.plan)


## Without a plan it is an evening like any other.
func _evening(plan: PartyPlan = null) -> ShiftScreen:
	var screen: ShiftScreen = load("res://game/shift_screen.tscn").instantiate()
	screen.night = Content.night("cairo-06")
	screen.plan = plan
	add_child(screen)
	screen.set_process(false)
	return screen


## Lets the night go on until a part of it, or an event, is there.
func _play_until(screen: ShiftScreen, what: String) -> void:
	for i in 4000:
		if screen._shift.result or screen._shift.event == what or screen._shift.party.now.get("kind") == what:
			return
		if screen._show._moment:
			screen._show._moment._finish()
			screen._show._moment.finished.emit(1.0)
		if screen._shift.event == "quarrel":
			screen._shift.end_event(true)
		screen._process(STEP)


func test_from_the_card_to_the_big_night() -> void:
	var game := _game()
	var card: CardScreen = game._screen
	equal(card.card.key, "party/birthday")
	card._decide()
	(card._buttons.get_child(0) as Button).pressed.emit()
	(card._buttons.get_child(0) as Button).pressed.emit()
	is_true(game._screen is PrepareScreen, "then it is prepared")
	var prepare: PrepareScreen = game._screen
	equal(Progress.money, 100, "nothing is paid yet:")
	(prepare._picks.get_child(0) as PickButton).toggled.emit(true)
	var left := prepare.plan.left(Content.all.acts)
	is_true(left > 0 and left < prepare.plan.deposit(), "the puppets cost something")
	prepare.get_node("%Agree").pressed.emit()
	equal(Progress.money, 100 + left, "the rest of the deposit:")
	is_true(game._screen is ShiftScreen and (game._screen as ShiftScreen).plan != null, "and held")
	(game._screen as ShiftScreen).left.emit()
	is_true(game._screen is HomeScreen, "the player can leave")
	is_true(game._screen.get_node("%Party").visible, "and finds it at home")
	(game._screen as HomeScreen).party_opened.emit()
	is_true(game._screen is ShiftScreen, "without paying again")
	equal(Progress.money, 100 + left)


func test_what_cannot_be_paid_cannot_be_picked() -> void:
	Progress.bookings.plan = _plan("engagement")
	Progress.bookings.plan.is_ready = false
	var screen: PrepareScreen = load("res://game/party/prepare_screen.tscn").instantiate()
	screen.plan = Progress.bookings.plan
	add_child(screen)
	var picks := screen._picks.get_children()
	var badria: PickButton = picks.filter(func(pick: PickButton) -> bool: return pick.id == "badria")[0]
	var duffs: PickButton = picks.filter(func(pick: PickButton) -> bool: return pick.id == "duffs")[0]
	duffs.toggled.emit(true)
	is_true(duffs.button_pressed and not duffs.disabled, "it can be put back")
	is_true(badria.disabled, "no money left for her")
	duffs.toggled.emit(false)
	is_true(not badria.disabled and screen.plan.picks.is_empty(), "now there is")


func test_every_party_can_be_looked_at() -> void:
	for id in Content.all.parties:
		var screen := _night(id, Content.all.parties[id].picks)
		var stage := screen._cafe.stage
		equal(stage._hosts.size(), Content.all.parties[id].hosts.size(), id + ", hosts:")
		stage.throw(Content.all.acts.duffs.throws)
		stage.dance()
		screen._cafe.step(STEP)
		for table in screen._shift.floor_plan.tables:
			is_true(stage.to_local(CafeRoom.at(table)).z > 2.0, id + " looks at every table")
		screen.free()


func test_the_viewer_goes_around_to_the_door() -> void:
	var screen := _night("engagement", ["duffs"])
	var cafe := screen._cafe
	var camera := cafe._camera
	is_true(camera.position.z > 0.0 and camera.get_cull_mask_value(CafeRoom.OVER_DOOR), "first they are at the counter")
	is_true(not camera.get_cull_mask_value(CafeRoom.BEHIND_COUNTER), "and do not see the wall behind them")
	for part in 10:
		cafe._turn_around((part + 1) / 10.0)
		is_true(camera.position.y > CafeRoom.WALL_HEIGHT, "always over the walls")
	is_true(camera.position.z < CafeRoom.FRONT, "then at the door")
	is_true(not camera.get_cull_mask_value(CafeRoom.OVER_DOOR), "with no sign in the way")
	is_true(camera.get_cull_mask_value(CafeRoom.BEHIND_COUNTER), "and a wall behind the counter")
	is_true(camera.transform.is_equal_approx(cafe._door_view()), "where they come back to after a closer look")
	is_true(camera.is_position_in_frustum(cafe.stage.middle()), "the stage can be seen")
	for table in cafe._shift.floor_plan.tables:
		is_true(camera.is_position_in_frustum(CafeRoom.at(table)), "and every table")


func test_a_pause_stops_the_viewer_too() -> void:
	var screen := _night("engagement")
	screen.pause()
	is_true(not screen._cafe.can_process(), "the turn waits")
	screen._resume()
	is_true(screen._cafe.can_process(), "and goes on")


func test_only_what_is_high_is_left_out_at_the_door() -> void:
	Progress.upgrades.assign({"zeer": 1, "arch": 1})
	var screen := _night("engagement")
	var things := screen._cafe.get_children().filter(func(node: Node) -> bool: return node is CafeThing)
	equal(things.size(), 2, "both are there:")
	for thing: CafeThing in things:
		var is_hidden: bool = thing.get_child(0).layers != 1
		equal(is_hidden, thing.top() > CafeView.IN_THE_WAY, "a thing of %.1f m:" % thing.top())
	is_true(things.any(func(thing: CafeThing) -> bool: return thing.get_child(0).layers == 1), "the jar stays")


func test_whoever_is_on_the_stage_does_not_pass_by_outside() -> void:
	var screen := _night("birthday")
	var crowd := screen._cafe._crowd
	for i in 30:
		crowd._send_stroller()
	var on_stage := screen._shift.setup.on_stage
	is_true(not on_stage.is_empty() and not crowd._strollers.is_empty(), "there are people on the stage and outside")
	for person in crowd._strollers:
		for who in on_stage:
			is_true(person._model != Content.person_model(who), who + " is outside too")


func test_on_other_nights_the_viewer_stays_at_the_counter() -> void:
	var screen := _evening()
	is_true(not screen._cafe._is_away, "nobody goes anywhere")
	is_true(screen._cafe._camera.transform.is_equal_approx(screen._cafe._counter_view()), "as always")


func test_nobody_walks_in_front_of_a_closer_look() -> void:
	var screen := _night("birthday")
	var crowd := screen._cafe._crowd
	var in_aisle := crowd._add("waiter", Vector2(0, 1100))
	var at_table := crowd._add("waiter", Vector2(250, 1100))
	crowd.make_way(true)
	is_true(not in_aisle.visible and at_table.visible, "only the aisle is empty")
	crowd.make_way(false)
	is_true(in_aisle.visible, "everyone is back")


func test_a_party_whose_pack_is_gone_is_not_at_home() -> void:
	Progress.bookings.plan = _plan("nowhere")
	var home: HomeScreen = load("res://game/home/home_screen.tscn").instantiate()
	add_child(home)
	is_true(not home.get_node("%Party").visible, "nothing to open")
	is_true(Progress.bookings.plan == null, "it is forgotten")


func test_the_moment_ends_by_itself() -> void:
	var screen := _night("sebou")
	_play_until(screen, Party.MOMENT)
	var panel := screen._show._moment
	panel._time = panel.about.count * MomentPanel.BEAT_TIME
	panel._process(STEP)
	await panel.finished
	is_true(screen._show._moment == null and not screen._show.is_at_its_height(), "the evening goes on")
	is_true(screen._shift.party.now.get("kind") != Party.MOMENT, "with the next part")


func test_the_player_claps_along() -> void:
	var screen := _night("engagement", ["duffs"])
	_play_until(screen, Party.ACT)
	screen._show._process(STEP)
	var join: Button = screen._show._join
	is_true(join.visible, "the button is there")
	equal(join.text, Content.all.acts.duffs.cheer)
	var before := screen._shift.party.joy
	join.pressed.emit()
	is_true(screen._shift.party.joy > before, "they like it")
	is_true(screen._cafe.stage._thrown.get_child_count() > 0, "something flies")
	is_true(Sounds._is_performing, "the band is heard")
	_play_until(screen, Party.MOMENT)
	is_true(not Sounds._is_performing, "and stops")


func test_the_candles() -> void:
	var screen := _night("birthday")
	_play_until(screen, Party.MOMENT)
	var panel := screen._show._moment
	is_true(panel != null, "the cake is here")
	var time := screen._shift.time
	screen._process(STEP)
	equal(screen._shift.time, time, "no drinks are served meanwhile:")
	is_true(not screen._hud.visible and not screen._message.visible, "nothing is in the way")
	var moment := screen._cafe.stage.moment
	for target in moment.count():
		is_true(moment.is_lit(target), "candle %d burns" % target)
		panel.touch(screen._cafe.to_view(moment.place_of(target)))
	is_true(panel._is_done, "all of them are out")
	equal(panel._hits, moment.count())


func test_a_candle_burns_again_if_the_others_take_too_long() -> void:
	var screen := _night("birthday")
	_play_until(screen, Party.MOMENT)
	var panel := screen._show._moment
	var moment := screen._cafe.stage.moment
	panel.touch(screen._cafe.to_view(moment.place_of(0)))
	is_true(not moment.is_lit(0), "it is out")
	panel._process(panel.about.relights + STEP)
	is_true(moment.is_lit(0), "and burns again")
	panel._process(MomentPanel.TOUCH_TIME)
	is_true(panel._is_done, "time is over")


func test_hitting_on_the_beat() -> void:
	var screen := _night("sebou")
	_play_until(screen, Party.MOMENT)
	var panel := screen._show._moment
	panel.strike()
	equal(panel._hits, 0, "too early:")
	for beat in int(panel.about.count):
		panel._time = beat * MomentPanel.BEAT_TIME + 0.05
		panel.strike()
		panel.strike()
	equal(panel._hits, int(panel.about.count), "once for every beat:")
	panel._time = panel.about.count * MomentPanel.BEAT_TIME
	panel._process(STEP)
	is_true(panel._is_done, "that was all")


func test_a_quarrel_takes_some_taps() -> void:
	for pair: Array in [[[], ShiftScreen.EVENT_TAPS.quarrel], [["bouncer"], 1]]:
		var screen := _night("match", pair[0])
		_play_until(screen, "quarrel")
		screen._process(STEP)
		is_true(screen._event.visible, "there is a ring")
		var taps := 0
		while screen._shift.event == "quarrel" and taps < 20:
			screen._event.pressed.emit()
			taps += 1
		equal(taps, pair[1], "with %s:" % [pair[0]])
		is_true(not screen._cafe.stage._quarrel, "friends again")
		screen._cafe.stage.dance()
		screen._clear_event()
		equal(screen._cafe.stage._hosts[0].act, PersonMoves.Act.DANCE, "nothing to end, so they dance on:")
		screen.free()


func test_the_verses_are_alone_on_their_paper() -> void:
	var screen := _night("engagement")
	screen._process(STEP)
	is_true(screen._message.visible, "first the player reads what to do")
	screen._show._recite()
	screen._process(STEP)
	is_true(screen._show.is_reciting() and not screen._message.visible, "then the verses")
	equal(screen._show.get_node("%Verses").text, Content.all.parties.engagement.poem[1])


func test_the_result_of_a_big_night() -> void:
	var screen := _night("birthday", ["aragoz"])
	screen._shift.party.joy = 95.0
	var money := Progress.money
	screen._shift._finish()
	var panel: ResultPanel = screen._panel
	is_true(panel.get_node("%Goal").text.contains(Content.all.parties.birthday.happy[1]), "the host is happy")
	is_true(not panel.get_node("%Again").visible, "it happens once")
	is_true(Progress.money > money + 150, "and pays")
	is_true(Progress.bookings.plan == null, "it is over")
	equal(Progress.bookings.held, {"birthday": 1} as Dictionary[String, int])
	equal(Progress.stars.size(), 6, "no night was won by it:")
