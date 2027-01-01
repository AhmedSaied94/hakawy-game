extends TestCase
## Big nights: what they cost, and how the joy grows.

const STEP := 0.01

var _content := Content.all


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
	var plan := party_plan("engagement")
	equal(plan.deposit(), 200)
	is_true(plan.can_add("duffs", _content.acts), "the band can be had")
	plan.picks.append("duffs")
	equal(plan.left(_content.acts), 200 - plan.cost_of(_content.acts.duffs))
	is_true(not plan.can_add("duffs", _content.acts), "but only once")
	is_true(not plan.can_add("badria", _content.acts), "the singer is too dear now")


func test_there_is_time_for_two_acts_only() -> void:
	var plan := party_plan("birthday", ["aragoz"])
	is_true(plan.can_add("cassette", _content.acts), "a second one")
	plan.picks.append("cassette")
	equal(plan.performers(_content.acts).size(), PartyPlan.MOST_ACTS)
	var cheap: Dictionary = _content.acts.duplicate()
	cheap.singer = _content.acts.singer.merged({"part": 0.01}, true)
	cheap.decor = _content.acts.decor.merged({"part": 0.01}, true)
	is_true(not plan.can_add("singer", cheap), "no third one, however cheap")
	is_true(plan.can_add("decor", cheap), "the decoration is not an act")


func test_the_rest_depends_on_the_night() -> void:
	var plan := party_plan("sebou")
	is_true(plan.rest(0) < 0, "a bad night costs something")
	equal(plan.rest(1), 200)
	equal(plan.rest(2), 200)
	is_true(plan.rest(3) > 200, "a night nobody forgets is worth more")


func test_a_plan_survives_being_saved() -> void:
	var plan := party_plan("match", ["drummers"])
	plan.is_ready = true
	var again := PartyPlan.from_json(JSON.parse_string(JSON.stringify(plan.to_json())))
	equal(again.to_json(), plan.to_json())
	for broken: Variant in [null, 3.0, {}, {"id": 4.0, "price": 10.0}, {"id": "match", "price": "x"}, {"id": "match", "price": -5.0}]:
		is_true(PartyPlan.from_json(broken) == null, "nothing to make of %s" % [broken])


func test_the_acts_come_one_after_the_other() -> void:
	var party := Party.new(party_plan("engagement", ["duffs", "decor", "cassette"]), _content)
	equal(_play(party), PackedStringArray(["act duffs", "act cassette", "moment", "dance"]))
	equal(Array(_play(Party.new(party_plan("engagement"), _content))), ["moment", "dance"], "without any:")
	equal(Array(_play(Party.new(party_plan("match"), _content))), ["attack first", "attack second", "moment", "dance"], "a match:")


func test_nothing_goes_on_before_the_moment_is_over() -> void:
	var party := Party.new(party_plan("sebou"), _content)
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
	var party := Party.new(party_plan("birthday", ["aragoz"]), _content)
	party.step(0.3)
	var joined := 0
	while party.join():
		joined += 1
	equal(joined, Party.MOST_JOINS)
	is_true(party.joy > Party.JOY_AT_FIRST, "they like it")


func test_what_they_hoped_for_is_worth_more() -> void:
	var loved := Party.new(party_plan("birthday", ["aragoz"]), _content)
	var other := Party.new(party_plan("graduation", ["aragoz"]), _content)
	equal(_content.parties.birthday.loves, "aragoz")
	_play(loved, 0.0)
	_play(other, 0.0)
	is_true(loved.joy > other.joy + 2.0, "%.1f and %.1f" % [loved.joy, other.joy])


func test_goals_come_from_cheering_and_the_penalty() -> void:
	var loud := Party.new(party_plan("match"), _content)
	_play(loud, 1.0, 1)
	equal(loud.goals, Vector2i(3, 0), "everybody shouts:")
	var quiet := Party.new(party_plan("match"), _content)
	_play(quiet, 0.1)
	equal(quiet.goals, Vector2i(0, 3), "nobody does:")
	is_true(loud.joy > quiet.joy, "a victory is more fun")


func test_guests_make_or_spoil_it() -> void:
	var party := Party.new(party_plan("mother", ["cake"]), _content)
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


func test_the_shift_of_a_party() -> void:
	var plan := party_plan("match", ["bouncer"])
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
		var setup := ShiftSetup.from_party(party_plan(id), Content.night("cairo-12"), _content, {} as Dictionary[String, int])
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
	var plan := party_plan("birthday", ["one", "two"])
	is_true(not plan.can_add("guard", acts), "both sides of the stage are taken")
	is_true(plan.can_add("flags", acts), "flags hang anywhere")


func test_the_waiter_goes_around_the_stage() -> void:
	var plan := CafeFloor.new(6, true)
	equal(plan.depth, CafeFloor.new(6).depth + CafeFloor.STAGE_DEPTH)
	is_true(plan.is_blocked(CafeFloor.STAGE_MIDDLE), "nobody walks over the stage")
	for table in plan.tables.size():
		var way := plan.walk(plan.counter_spot(), plan.table_spot(table))
		is_true(way.size() > 0 and way[-1].distance_to(plan.table_spot(table)) < 30.0, "table %d can be reached" % table)
