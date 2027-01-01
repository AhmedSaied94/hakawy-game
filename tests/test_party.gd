extends TestCase
## Big nights: who books them, what they cost, and how the joy grows.

const STEP := 0.01

var _content := Content.all


func _plan(id: String, picks: Array = [], price := 400) -> PartyPlan:
	var plan := PartyPlan.new()
	plan.id = id
	plan.price = price
	plan.picks.assign(picks)
	return plan


## Plays one from beginning to end. [param score] is how well the moment goes, and
## [param joins] how often the player takes part each time.
func _play(party: Party, score := 1.0, joins := 0) -> PackedStringArray:
	var seen: PackedStringArray = []
	party.part_started.connect(func(part: Dictionary) -> void:
		seen.append(part.kind + (" " + part.id if part.id else "")))
	var share := 0.0
	while share <= 1.0:
		party.step(share)
		for i in joins:
			party.join()
		if party.now.get("kind") == Party.MOMENT:
			party.finish_moment(score)
		share += STEP
	return seen


func test_the_deposit_pays_for_the_acts() -> void:
	var plan := _plan("engagement")
	equal(plan.deposit(), 200)
	is_true(plan.can_add("duffs", _content.acts), "the band can be had")
	plan.picks.append("duffs")
	equal(plan.left(_content.acts), 200 - plan.cost_of(_content.acts.duffs))
	is_true(not plan.can_add("duffs", _content.acts), "but only once")
	is_true(not plan.can_add("badria", _content.acts), "the singer is too dear now")


func test_there_is_time_for_two_acts_only() -> void:
	var plan := _plan("birthday", ["aragoz"])
	is_true(plan.can_add("cassette", _content.acts), "a second one")
	plan.picks.append("cassette")
	equal(plan.performers(_content.acts).size(), PartyPlan.MOST_ACTS)
	var cheap: Dictionary = _content.acts.duplicate()
	cheap.singer = _content.acts.singer.merged({"part": 0.01}, true)
	cheap.decor = _content.acts.decor.merged({"part": 0.01}, true)
	is_true(not plan.can_add("singer", cheap), "no third one, however cheap")
	is_true(plan.can_add("decor", cheap), "the decoration is not an act")


func test_the_rest_depends_on_the_night() -> void:
	var plan := _plan("sebou")
	is_true(plan.rest(0) < 0, "a bad night costs something")
	equal(plan.rest(1), 200)
	equal(plan.rest(2), 200)
	is_true(plan.rest(3) > 200, "a night nobody forgets is worth more")


func test_a_plan_survives_being_saved() -> void:
	var plan := _plan("match", ["drummers"])
	plan.is_ready = true
	var again := PartyPlan.from_json(JSON.parse_string(JSON.stringify(plan.to_json())))
	equal(again.to_json(), plan.to_json())
	for broken: Variant in [null, 3.0, {}, {"id": 4.0, "price": 10.0}, {"id": "match", "price": "x"}, {"id": "match", "price": -5.0}]:
		is_true(PartyPlan.from_json(broken) == null, "nothing to make of %s" % [broken])


func test_the_acts_come_one_after_the_other() -> void:
	var party := Party.new(_plan("engagement", ["duffs", "decor", "cassette"]), _content)
	equal(_play(party), PackedStringArray(["act duffs", "act cassette", "moment", "dance"]))
	equal(Array(_play(Party.new(_plan("engagement"), _content))), ["moment", "dance"], "without any:")
	equal(Array(_play(Party.new(_plan("match"), _content))), ["attack first", "attack second", "moment", "dance"], "a match:")


func test_nothing_goes_on_before_the_moment_is_over() -> void:
	var party := Party.new(_plan("sebou"), _content)
	party.step(Party.MOMENT_AT)
	equal(party.now.kind, Party.MOMENT)
	party.step(0.99)
	equal(party.now.kind, Party.MOMENT, "still waiting:")
	is_true(not party.join(), "there is nothing to clap to")
	var before := party.joy
	party.finish_moment(0.5)
	is_true(is_equal_approx(party.joy, before + Party.JOY_OF_MOMENT * 0.5), "half of it, half the joy")
	party.finish_moment(1.0)
	is_true(party.joy < before + Party.JOY_OF_MOMENT, "only once")


func test_taking_part_helps_but_not_for_ever() -> void:
	var party := Party.new(_plan("birthday", ["aragoz"]), _content)
	party.step(0.3)
	var joined := 0
	while party.join():
		joined += 1
	equal(joined, Party.MOST_JOINS)
	is_true(party.joy > Party.JOY_AT_FIRST, "they like it")


func test_what_they_hoped_for_is_worth_more() -> void:
	var loved := Party.new(_plan("birthday", ["aragoz"]), _content)
	var other := Party.new(_plan("graduation", ["aragoz"]), _content)
	equal(_content.parties.birthday.loves, "aragoz")
	_play(loved, 0.0)
	_play(other, 0.0)
	is_true(loved.joy > other.joy + 2.0, "%.1f and %.1f" % [loved.joy, other.joy])


func test_goals_come_from_cheering_and_the_penalty() -> void:
	var loud := Party.new(_plan("match"), _content)
	_play(loud, 1.0, 1)
	equal(loud.goals, Vector2i(3, 0), "everybody shouts:")
	var quiet := Party.new(_plan("match"), _content)
	_play(quiet, 0.1)
	equal(quiet.goals, Vector2i(0, 3), "nobody does:")
	is_true(loud.joy > quiet.joy, "a victory is more fun")


func test_guests_make_or_spoil_it() -> void:
	var party := Party.new(_plan("mother", ["cake"]), _content)
	var before := party.joy
	party.serve(1.0)
	var happy := party.joy - before
	party.serve(0.0)
	is_true(happy > party.joy - before - happy, "a guest who waited long enjoys it less")
	party.joy = 1.0
	party.lose_guest(false)
	equal(party.joy, 0.0, "never below nothing:")
	for pair: Array in [[49.0, 0], [50.0, 1], [72.0, 2], [90.0, 3]]:
		party.joy = pair[0]
		equal(party.stars(), pair[1], "stars for %d:" % pair[0])


func test_somebody_asks_when_the_cafe_is_known() -> void:
	var bookings := Bookings.new()
	is_true(bookings.next_card(_content, 3, 10, 5) == null, "nobody knows the café yet")
	var card := bookings.next_card(_content, 4, 10, 5)
	equal(card.key, "party/birthday")
	is_true(card.is_booking() and card.is_question() and not card.is_move(), "it is a booking")
	bookings.close_card(card, Bookings.Answer.YES, 10)
	equal(bookings.plan.id, "birthday")
	is_true(bookings.plan.price > 200, "a price was agreed on")
	is_true(bookings.next_card(_content, 30, 99, 5) == null, "one at a time")


func test_no_is_an_answer() -> void:
	var bookings := Bookings.new()
	bookings.close_card(bookings.next_card(_content, 4, 10, 5), Bookings.Answer.NO, 10)
	is_true(bookings.plan == null, "nothing was booked")
	is_true(bookings.next_card(_content, 4, 11, 5) == null, "nobody asks the next evening")
	is_true(bookings.next_card(_content, 4, 10 + Bookings.REST, 5) != null, "but some evenings later")


func test_asking_for_more_is_a_risk() -> void:
	var results: Dictionary[bool, int] = {true: 0, false: 0}
	for evening in range(10, 210):
		var choice: Dictionary = Bookings.new().next_card(_content, 4, evening, 40).choices[Bookings.Answer.MORE]
		results[choice.price > 0] += 1
		is_true(choice.reply == (_content.parties.birthday.more if choice.price else _content.parties.birthday.less), "the reply fits")
	is_true(results[true] > 70 and results[true] < 130, "about half the time with this fame, not %d of 200" % results[true])
	var same := func() -> int: return Bookings.new().next_card(_content, 4, 50, 40).choices[1].price
	equal(same.call(), same.call(), "starting the game again changes nothing:")


func test_every_party_gets_its_turn() -> void:
	var bookings := Bookings.new()
	var ids: PackedStringArray = []
	for i in _content.parties.size():
		var evening := 100 + i * Bookings.REST
		bookings.close_card(bookings.next_card(_content, 40, evening, 5), Bookings.Answer.YES, evening)
		ids.append(bookings.plan.id)
		bookings.finish(2, evening)
	for id in _content.parties:
		is_true(ids.has(id), id + " was held")


func test_a_party_from_a_lost_pack_is_forgotten() -> void:
	var bookings := Bookings.new()
	bookings.plan = _plan("nowhere")
	bookings.check(_content)
	is_true(bookings.plan == null, "nobody can hold it")
	bookings.plan = _plan("sebou", ["duffs", "nobody"])
	bookings.check(_content)
	equal(Array(bookings.plan.picks), ["duffs"], "who is still there:")


func test_bookings_survive_being_saved() -> void:
	var bookings := Bookings.new()
	bookings.held = {"match": 2}
	bookings.last = 9
	bookings.plan = _plan("sebou", ["duffs"])
	equal(Bookings.from_json(JSON.parse_string(JSON.stringify(bookings.to_json()))).to_json(), bookings.to_json())
	for broken: Variant in [null, [], {"last": "x", "held": 4.0, "plan": []}, {"held": {"match": "x"}}]:
		equal(Bookings.from_json(broken).to_json(), Bookings.new().to_json(), "from %s:" % [broken])


func test_the_shift_of_a_party() -> void:
	var plan := _plan("match", ["bouncer"])
	var setup := ShiftSetup.from_party(plan, Content.night("cairo-08"), _content, {} as Dictionary[String, int])
	var on_stage := PartyStage.who_comes(plan, _content)
	for who in on_stage:
		is_true(not setup.people.has(who), who + " is not at a table too")
	equal(setup.events.map(func(event: Dictionary) -> String: return event.kind), ["quarrel", "quarrel"])
	is_true(setup.tables <= ShiftSetup.PARTY_TABLES, "there is room for the stage")
	equal(Array(setup.on_stage), Array(on_stage))
	var shift := Shift.new(setup, 3)
	var paid: Array[int] = []
	shift.guest_paid.connect(func(guest: Guest, _table: int, _tip: int) -> void: paid.append(guest.bill))
	while shift.result == null:
		for table in shift.guests.size():
			if shift.guests[table]:
				shift.tap(table)
		if shift.party.now.get("kind") == Party.MOMENT:
			shift.party.finish_moment(1.0)
		if shift.event == "quarrel":
			shift.end_event(true)
		shift.step(0.1)
	is_true(paid.size() > 3 and paid.max() == 0, "the host pays for everything: %s" % [paid])
	equal(shift.result.stars(), shift.party.stars())


func test_nobody_is_on_the_stage_and_at_a_table() -> void:
	for id: String in _content.parties:
		var setup := ShiftSetup.from_party(_plan(id), Content.night("cairo-12"), _content, {} as Dictionary[String, int])
		setup.groups = 1.0
		var shift := Shift.new(setup, 7)
		for i in 200:
			for name in shift._pick_party():
				is_true(not setup.on_stage.has(name), "%s: %s is on the stage" % [id, name])


func test_an_extra_with_people_needs_a_place_too() -> void:
	var person := [{"who": "n5"}]
	var acts: Dictionary[String, Dictionary] = {
		"one": {"part": 0.01, "people": person}, "two": {"part": 0.01, "people": person},
		"guard": {"part": 0.01, "is_extra": true, "people": person}, "flags": {"part": 0.01, "is_extra": true},
	}
	var plan := _plan("birthday", ["one", "two"])
	is_true(not plan.can_add("guard", acts), "both sides of the stage are taken")
	is_true(plan.can_add("flags", acts), "flags hang anywhere")


func test_a_newer_pack_with_other_acts() -> void:
	var bookings := Bookings.new()
	var offered: Array = _content.parties.birthday.picks
	var other: String = _content.acts.keys().filter(func(id: String) -> bool: return not offered.has(id))[0]
	bookings.plan = _plan("birthday", [offered[0], other])
	bookings.check(_content)
	equal(bookings.plan.picks, [offered[0]] as Array[String], "only what this host is offered:")
	var dearer := PackContent.new()
	dearer.parties = _content.parties
	dearer.acts = _content.acts.duplicate(true)
	dearer.acts[offered[0]].part = 0.9
	bookings.plan.is_ready = true
	bookings.check(dearer)
	equal(bookings.plan.picks.size(), 1, "what is paid for stays:")
	bookings.plan.is_ready = false
	bookings.check(dearer)
	is_true(bookings.plan.picks.is_empty() and bookings.plan.left(dearer.acts) >= 0, "the deposit is not enough any more")


func test_a_broken_date_does_not_stop_the_bookings() -> void:
	var bookings := Bookings.new()
	bookings.last = 99999
	is_true(bookings.next_card(_content, 30, 20, 0) == null, "not today")
	is_true(bookings.next_card(_content, 30, 20 + Bookings.REST, 0) != null, "but soon")


func test_the_waiter_goes_around_the_stage() -> void:
	var plan := CafeFloor.new(6, true)
	equal(plan.depth, CafeFloor.new(6).depth + CafeFloor.STAGE_DEPTH)
	is_true(plan.is_blocked(CafeFloor.STAGE_MIDDLE), "nobody walks over the stage")
	for table in plan.tables.size():
		var way := plan.walk(plan.counter_spot(), plan.table_spot(table))
		is_true(way.size() > 0 and way[-1].distance_to(plan.table_spot(table)) < 30.0, "table %d can be reached" % table)
