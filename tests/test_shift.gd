# gdlint: disable=max-public-methods
extends TestCase

const STEP := 0.05

var _content: PackContent


func _init() -> void:
	_content = PackContent.new()
	_content.add(PackFiles.open("res://packs/cairo"))


func _setup(night := "cairo-02", choice := 1, losses := 0) -> ShiftSetup:
	return ShiftSetup.from_night(_content.nights[night], choice, _content, losses)


func _run(shift: Shift, seconds: float) -> void:
	for i in ceili(seconds / STEP):
		shift.step(STEP)


## Runs until a party is in that state, and returns its table.
func _wait_for(shift: Shift, state: Guest.State, longest := 60.0) -> int:
	for i in ceili(longest / STEP):
		for table in shift.guests.size():
			if shift.guests[table] and shift.guests[table].state == state:
				return table
		shift.step(STEP)
	return -1


func test_an_order_goes_all_the_way_to_the_till() -> void:
	var shift := Shift.new(_setup(), 1)
	var table := _wait_for(shift, Guest.State.WAITING)
	var party := shift.guests[table]
	party.more_rounds = 0
	party.will_change_mind = false
	is_true(not shift.tap(table), "nothing to pay yet")
	equal(_wait_for(shift, Guest.State.PAYING), table)
	var price := 0
	for drink in party.drinks:
		price += int(_content.drinks[drink].price)
	equal(party.bill, price)
	is_true(shift.tap(table), "wants to pay")
	shift.pay(table)
	is_true(shift.guests[table] == null, "table is free again")
	is_true(shift.money >= price, "money is in the till")
	equal(shift.served, party.drinks.size())


func test_the_clock_waits_for_the_first_guest() -> void:
	var shift := Shift.new(_setup(), 1)
	_run(shift, 2.0)
	equal(shift.time, 0.0)
	_run(shift, 5.0)
	is_true(shift.time > 0.0, "clock runs")


func test_guests_nobody_serves_walk_out() -> void:
	var shift := Shift.new(_setup(), 1)
	_run(shift, 200.0)
	is_true(shift.lost > 0, "someone left")
	equal(shift.money, 0)
	is_true(shift.result != null and not shift.result.is_won, "the night is lost")
	equal(shift.result.stars(), 0)


func test_the_player_choice_changes_the_night() -> void:
	var night := _content.nights["cairo-03"]
	equal(_setup("cairo-03", 0).tables, int(night.shift.tables) + 1, "chairs outside")
	is_true(is_equal_approx(_setup("cairo-03", 1).patience, night.shift.patience * 1.15), "tea for all")
	equal(_setup("cairo-02", 1).goal_count, roundi(night_goal("cairo-02") * 0.87), "smaller goal")


func night_goal(id: String) -> int:
	return int(_content.nights[id].goal.count)


func test_losing_makes_the_night_easier_but_not_forever() -> void:
	is_true(_setup("cairo-09", 0, 2).goal_count < _setup("cairo-09", 0, 0).goal_count, "fewer orders")
	is_true(_setup("cairo-05", 0, 2).goal_count > _setup("cairo-05", 0, 0).goal_count, "more time for the singer")
	equal(_setup("cairo-09", 0, 50).goal_count, _setup("cairo-09", 0, 4).goal_count, "stops at four")


func test_every_loss_helps_when_the_goal_needs_a_steady_hand() -> void:
	equal(_goals_after_losses("perfect", 5), [5, 4, 3, 2, 2])
	equal(_goals_after_losses("perfect", 1), [1, 1, 1, 1, 1], "one drink stays one:")
	equal(_goals_after_losses("drum", 10), [10, 8, 6, 4, 2])


func _goals_after_losses(kind: String, count: int) -> Array:
	return range(ShiftSetup.MAX_HELP + 1).map(func(losses: int) -> int:
		var setup := ShiftSetup.new()
		setup.goal_kind = kind
		setup.goal_count = count
		setup._help(losses)
		return setup.goal_count)


func test_goal_sentence_counts_the_arabic_way() -> void:
	equal(ArabicCount.of(1, "طلب", "طلبين", "طلبات"), "طلب واحد")
	equal(ArabicCount.of(2, "طلب", "طلبين", "طلبات"), "طلبين")
	equal(ArabicCount.of(9, "طلب", "طلبين", "طلبات"), "9 طلبات")
	equal(ArabicCount.of(19, "طلب", "طلبين", "طلبات"), "19 طلب")
	equal(ArabicCount.of(1, "ترابيزة", "ترابيزتين", "ترابيزات"), "ترابيزة واحدة")
	equal(_setup("cairo-04").goal_sentence(), "صبّ مشروبين مظبوطين بإيدك")
	for id in _content.nights:
		for choice in 2:
			is_true(not _setup(id, choice).goal_sentence().contains("{"), "%s has an unfilled goal" % id)


func test_the_cat_costs_an_order_and_the_ball_costs_patience() -> void:
	var shift := Shift.new(_setup(), 1)
	var table := _wait_for(shift, Guest.State.WAITING)
	var order := DrinkOrder.new()
	order.guest_id = shift.guests[table].id
	order.drinks = ["tea"]
	shift.waiter.tray.append(order)
	shift.event = "cat"
	shift.end_event(false)
	equal(shift.waiter.tray.size(), 0)
	equal(shift.queue.size(), 1, "made again:")
	var before := shift.guests[table].patience
	shift.event = "ball"
	shift.end_event(false)
	is_true(shift.guests[table].patience < before, "the ball annoys them")


func test_powers_come_from_a_long_run() -> void:
	var shift := Shift.new(_setup(), 1)
	shift.use_power(Shift.Power.FAST)
	equal(shift.powers, 0)
	var usual := shift.waiter_speed()
	shift.powers = 1
	shift.use_power(Shift.Power.FAST)
	is_true(shift.waiter_speed() > usual, "faster")
	equal(shift.powers, 0)
	_run(shift, Shift.FAST_TIME + 1.0)
	is_true(is_equal_approx(shift.waiter_speed(), usual), "back to normal")


func test_tables_stand_apart_and_inside_the_room() -> void:
	for count in range(2, CafeFloor.MAX_TABLES + 1):
		var tables := CafeFloor.new(count).tables
		for i in count:
			is_true(absf(tables[i].x) < 460.0 and tables[i].y > 400.0 and tables[i].y < 1400.0, "%d tables: table %d is inside" % [count, i])
			for j in i:
				is_true(tables[i].distance_to(tables[j]) > 230.0, "%d tables: %d and %d stand apart" % [count, i, j])


func test_the_waiter_never_walks_through_furniture() -> void:
	for count in range(2, CafeFloor.MAX_TABLES + 1):
		var room := CafeFloor.new(count)
		equal(room.tables.size(), count)
		var from := room.counter_spot()
		for table in count:
			var path := room.walk(from, room.table_spot(table))
			is_true(path[-1].is_equal_approx(room.table_spot(table)), "%d tables: reaches table %d" % [count, table])
			var at := from
			for corner in path:
				for i in 20:
					var point := at.lerp(corner, i / 20.0)
					for other in room.tables:
						is_true(point.distance_to(other) > 58.0, "%d tables: walks over a table" % count)
				at = corner


func test_the_same_seed_gives_the_same_night() -> void:
	var first := Shift.new(_setup("cairo-09"), 7)
	var second := Shift.new(_setup("cairo-09"), 7)
	_run(first, 40.0)
	_run(second, 40.0)
	equal(first.lost, second.lost)
	equal(first.guests.map(func(at: Guest) -> String: return at.who if at else ""),
		second.guests.map(func(at: Guest) -> String: return at.who if at else ""))


func test_only_orders_that_are_still_here_can_be_poured() -> void:
	var shift := Shift.new(_setup(), 1)
	var table := _wait_for(shift, Guest.State.WAITING)
	shift.tap(table)
	for i in 2000:
		if shift.counter:
			break
		shift.step(STEP)
	var order: DrinkOrder = shift.counter[0]
	is_true(shift.can_pour(order), "it stands on the counter")
	shift.counter.clear()
	shift.pour(order, true)
	is_true(not shift.can_pour(order) and not order.is_perfect, "its guest has left")


func test_what_was_bought_changes_the_night() -> void:
	var night := _content.nights["cairo-02"]
	var plain := ShiftSetup.from_night(night, 1, _content)
	var owned: Dictionary[String, int] = {"tray": 2, "slip": 1, "stove": 1, "table": 2, "fan": 1, "grind": 2, "till": 1,
		"tv": 1, "cush": 1, "lantern": 1}
	var rich := ShiftSetup.from_night(night, 1, _content, 0, owned)
	equal(rich.tray, plain.tray + 2)
	equal(rich.stoves, plain.stoves + 1)
	equal(rich.tables, plain.tables + 2)
	for more in ["speed", "patience", "tips", "rounds"]:
		is_true(rich.get(more) > plain.get(more), "more " + more)
	for less in ["gap", "brewing"]:
		is_true(rich.get(less) < plain.get(less), "less " + less)
	is_true(rich.torch, "light without electricity")
	equal(rich.goal_count, plain.goal_count, "the goal stays:")
	equal(rich.looks.get("fan"), 1, "the fan can be seen:")


func test_things_from_a_pack_that_is_gone_do_nothing() -> void:
	var owned: Dictionary[String, int] = {"jukebox": 3, "lantern": 9}
	var setup := ShiftSetup.from_night(_content.nights["cairo-02"], 1, _content, 0, owned)
	equal(setup.looks, {"lanterns": 1} as Dictionary[String, int], "looks:")


func test_a_glass_the_cat_took_counts_only_once() -> void:
	var shift := Shift.new(_setup(), 1)
	shift.tap(_wait_for(shift, Guest.State.WAITING))
	for i in 2000:
		if shift.waiter.tray:
			break
		shift.step(STEP)
	var order := shift.waiter.tray[-1]
	shift.pour(order, true)
	equal(shift.perfect, 1)
	shift.event = "cat"
	shift.end_event(false)
	equal(shift.perfect, 0, "it has to be poured again:")
	is_true(not shift.queue[-1].is_perfect, "a new glass")


func _with(change: Dictionary, goal := {}) -> ShiftSetup:
	var night := _content.nights["cairo-02"].duplicate(true)
	night.goal.merge(goal, true)
	night.shift.events = []
	var setup := ShiftSetup.from_night(night, 1, _content)
	for key: String in change:
		setup.set(key, change[key])
	return setup


func test_the_newer_goals_count_what_they_say() -> void:
	for goal: Dictionary in [{"kind": "run", "count": 3}, {"kind": "tips", "count": 10}, {"kind": "sell", "count": 2, "drink": "tea"}]:
		var shift := Shift.new(_with({}, goal.merged({"text": "x"})), 3)
		is_true(not shift.goal()[2], goal.kind + " is not reached at the start")
		shift.best_run = 3
		shift.tips = 10
		shift.sold["tea"] = 2
		shift.sold["coffee"] = 9
		equal(shift.goal(), [goal.count, shift.setup.goal_count, true], goal.kind)


func test_serving_counts_what_was_sold() -> void:
	var shift := Shift.new(_with({}), 1)
	var party := shift.guests[_wait_for(shift, Guest.State.WAITING)]
	shift.tap(shift.table_of(party.id))
	_wait_for(shift, Guest.State.DRINKING)
	equal(shift.sold.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0), shift.served)


func test_learned_recipes_are_ordered() -> void:
	var owned: Dictionary[String, int] = {"make_helba": 1}
	var setup := ShiftSetup.from_night(_content.nights["cairo-01"], 1, _content, 0, owned)
	equal(setup.recipes, PackedStringArray(["helba"]))
	is_true(not setup.menu.has("helba"), "it is not on the menu of the night")
	var shift := Shift.new(setup, 1)
	var orders := range(200).map(func(_i: int) -> String: return shift._pick_drink())
	is_true(absi(orders.count("helba") - 90) <= 1, "but asked for: %d of 200" % orders.count("helba"))


func test_the_second_waiter_and_the_cashier_help() -> void:
	var alone := Shift.new(_with({"patience": 9.0}), 1)
	_run(alone, 50.0)
	equal(alone.served, 0, "nobody taps, nobody is served:")
	var helped := Shift.new(_with({"patience": 9.0, "helper": 3, "cashier": 3}), 1)
	_run(helped, 50.0)
	is_true(helped.served > 0, "the helper takes orders")
	is_true(helped.money > 0, "the cashier takes money")


func test_the_cashier_leaves_the_player_alone() -> void:
	var shift := Shift.new(_with({"cashier": 3, "patience": 9.0, "helper": 3, "rounds": 0.0}), 1)
	var table := _wait_for(shift, Guest.State.PAYING)
	shift.table_at_till = table
	_run(shift, 10.0)
	is_true(shift.guests[table] != null, "the player is counting the change")
	shift.pay(table)
	equal(shift.table_at_till, -1)


func test_what_the_newer_events_do() -> void:
	var shift := Shift.new(_with({}), 1)
	var table := _wait_for(shift, Guest.State.WAITING)
	for case: Array in [["inspector", true, Shift.INSPECTOR_PRIZE], ["inspector", false, 0]]:
		shift.money = 0
		shift.event = case[0]
		shift.end_event(case[1])
		equal(shift.money, case[2], "%s %s:" % [case[0], case[1]])
	shift.guests[table].patience = 5.0
	shift.event = "hawi"
	shift.end_event(true)
	is_true(shift.guests[table].patience > 5.0, "the conjurer cheers them up")
	var order := DrinkOrder.new()
	order.guest_id = shift.guests[table].id
	order.drinks = ["tea"]
	shift.counter.append(order)
	shift.event = "goat"
	shift.end_event(false)
	equal([shift.counter.size(), shift.queue.size()], [0, 1], "the goat ate it:")
	shift.event = "coal"
	shift._event_left = INF
	_run(shift, 1.0)
	equal(shift.stove.size(), 0, "nothing cooks without coal:")
	is_true(shift._anger() == 1.0, "and nobody minds")
	shift.event = "wind"
	is_true(shift._anger() > 1.0, "but they mind the dust")


func test_a_bus_brings_guests_quickly() -> void:
	var counts := ["", "bus"].map(func(kind: String) -> int:
		var shift := Shift.new(_with({"tables": 8, "gap": 6.0}), 2)
		_wait_for(shift, Guest.State.WAITING)
		shift.event = kind
		shift._event_left = Shift.BUS_TIME
		_run(shift, Shift.BUS_TIME)
		return shift._came)
	is_true(counts[1] > counts[0] + 1, "%d with a bus, %d without" % [counts[1], counts[0]])


func test_a_smaller_goal_is_always_easier() -> void:
	for kind in ["vip", "lost"]:
		var setup := ShiftSetup.new()
		setup.goal_kind = kind
		setup.goal_count = 10
		setup._apply({"goal": 0.8})
		equal(setup.goal_count, 13, kind + " may take more:")


func test_every_event_comes_to_an_end() -> void:
	for kind: String in Shift.EVENT_TIMES:
		var shift := Shift.new(_with({"events": [{"kind": kind, "at": 1.0}]}), 1)
		var missed: Array[String] = []
		shift.event_missed.connect(missed.append)
		_wait_for(shift, Guest.State.WAITING)
		_run(shift, 2.0)
		equal(shift.event, kind)
		_run(shift, Shift.EVENT_TIMES[kind] + 0.5)
		equal(shift.event, "", kind + " is over:")
		equal(missed, [kind] as Array[String], "said once:")


func test_drinks_come_round_evenly() -> void:
	var shift := Shift.new(_with({"menu": PackedStringArray(["tea", "tea", "coffee", "lemon"])}), 1)
	var orders := range(40).map(func(_i: int) -> String: return shift._pick_drink())
	equal([orders.count("tea"), orders.count("coffee"), orders.count("lemon")], [20, 10, 10])
