class_name Shift
extends RefCounted
## One night in the café, without any pictures: guests, orders, the waiter, money.
##
## Call [method step] every frame and draw what you find here. The player acts through
## [method tap], [method pour], [method use_power] and [method end_event].

signal guest_sat(guest: Guest)
signal order_taken(guest: Guest)
## They changed their mind about the drink.
signal order_changed(guest: Guest)
## If [member DrinkOrder.wants_perfect] is set, let the player pour it: see [method pour].
signal order_ready(order: DrinkOrder)
signal order_served(guest: Guest)
signal another_round(guest: Guest)
## They lost patience after an earlier round. They pay, without a tip.
signal guest_sulked(guest: Guest)
## They lost patience and left without paying.
signal guest_left(guest: Guest, table: int)
signal guest_paid(guest: Guest, table: int, tip: int)
signal event_started(kind: String)
## The player dealt with the event.
signal event_solved(kind: String)
## Nobody dealt with the event in time.
signal event_missed(kind: String)
signal rush_started
signal power_earned
## Time is up. The last guests pay by themselves.
signal closing
signal finished(result: ShiftResult)

enum Power { FAST, CALM, BIG_TRAY }

## Seconds a party stays patient, before everything that changes it.
const PATIENCE := 30.5
const DRINKING_TIME := 3.6
const SHISHA_TIME := 6.0
const SHISHA := "shisha"
## A round of orders earns a power each time the run reaches a multiple of this.
const RUN_FOR_POWER := 5
const MOST_POWERS := 3
const FAST_TIME := 12.0
const BIG_TRAY_TIME := 16.0
const BIG_TRAY := 3
const CALM_SHARE := 0.45
const PERFECT_TIP := 6.0
## Seconds the player has to deal with an event. The others last until they are dealt with.
const EVENT_TIMES: Dictionary[String, float] = {"ball": 5.5, "cat": 6.0, "goat": 7.0, "inspector": 8.0, "hawi": 8.0, "bus": BUS_TIME,
	"quarrel": 9.0}
## A bus stops outside: for this long, guests come this many times as fast.
const BUS_TIME := 9.0
const BUS_PACE := 3.5
## What the health inspector leaves, or takes when nobody looks after her.
const INSPECTOR_PRIZE := 25
const INSPECTOR_FINE := 40
## Part of their patience everyone gets back while they watch the conjurer.
const HAWI_JOY := 0.3
const WIND_ANGER := 1.6
## How often a guest orders something the player learned to make, not something from the
## menu of the night.
const RECIPE_SHARE := 0.45
## Seconds before the second waiter sends Zika to a table, and before the cashier takes the
## money, for each of their levels.
const HELPER_WAITS: Array[float] = [INF, 11.0, 7.0, 4.0]
const CASHIER_WAITS: Array[float] = [INF, 12.0, 8.0, 5.0]
const BALL_PRIZE := 10
## Who has to take something else, because nothing is left to make it, is less patient.
const SECOND_CHOICE := 0.85
## A quiet night with happy guests only counts if there were guests.
const FEWEST_SERVED := 6
## Stands for the wait of a special guest who gave up.
const NEVER_SERVED := 999.0
const BALL_ANGER := 0.16
const DRUM_TIP := 2
## How much faster patience runs out in the dark, without and with a torch.
const DARK_ANGER := 1.7
const TORCH_ANGER := 1.05

var setup: ShiftSetup
var floor_plan: CafeFloor
var waiter: Waiter
## The party at each table, or null.
var guests: Array[Guest] = []
## Orders waiting for room on the stove, on the stove, and done.
var queue: Array[DrinkOrder] = []
var stove: Array[DrinkOrder] = []
var counter: Array[DrinkOrder] = []

var time := 0.0
var money := 0
var tips := 0
var served := 0
var lost := 0
## Drink to how many were served.
var sold: Dictionary[String, int] = {}
## The table whose guest is paying the player, or -1. The cashier stays away from it.
var table_at_till := -1
var perfect := 0
var drum_hits := 0
## Orders in a row without losing anyone, and the best run so far.
var run := 0
var best_run := 0
var powers := 0
## The event going on, or an empty text.
var event := ""
## Seconds the special guest waited, or -1 before they were served.
var vip_wait := -1.0
## Set when the night is over.
var result: ShiftResult
## What goes on besides at a big night, or null.
var party: Party

var _random := RandomNumberGenerator.new()
var _next_id := 1
var _came := 0
var _vip_came := false
var _is_open := false
var _is_closing := false
var _is_rush := false
var _until_next := 0.5
var _event_left := 0.0
var _events: Array = []
var _fast_left := 0.0
var _big_tray_left := 0.0
var _menu_cards: Array[String] = []
var _recipe_cards: Array[String] = []
## Grows with every drink. At 1 it is the turn of a recipe.
var _recipes_due := 0.0
## Whoever can perform does so after the first visit, with everybody of the act. None of them comes
## to a table again. See GuestShow.
var _performers: PackedStringArray = []
var _joy_sum := 0.0
var _joy_count := 0


func _init(from: ShiftSetup, random_seed := -1) -> void:
	setup = from
	floor_plan = CafeFloor.new(from.tables, from.plan != null)
	waiter = Waiter.new(floor_plan)
	guests.resize(floor_plan.tables.size())
	_events = from.events.duplicate()
	if from.plan:
		party = Party.new(from.plan, from.content)
	if random_seed >= 0:
		_random.seed = random_seed


## Moves the night on. Do not call it while the player is busy with a small game.
func step(delta: float) -> void:
	if result:
		return
	# The clock starts when the first party sits down.
	_is_open = _is_open or guests.any(func(guest: Guest) -> bool: return guest and guest.state != Guest.State.ARRIVING)
	if _is_open:
		time += delta
	_fast_left = maxf(0.0, _fast_left - delta)
	_big_tray_left = maxf(0.0, _big_tray_left - delta)
	if time >= setup.seconds:
		_close()
		return
	_let_in(delta)
	_run_event(delta)
	if party:
		party.step(time / setup.seconds)
	for table in guests.size():
		if guests[table]:
			_run_guest(guests[table], table, delta)
	_run_stove(delta)
	waiter.step(self, delta)
	if setup.pantry:
		setup.pantry.step(delta)


## The player touched a table. Returns true if the party there wants to pay: then call [method pay].
func tap(table: int) -> bool:
	var at := guests[table]
	if at and at.state == Guest.State.WAITING:
		waiter.call_to(at)
	return at != null and at.state == Guest.State.PAYING


## Takes the money. [param tip_share] rewards or punishes how the change was given.
func pay(table: int, tip_share := 1.0) -> void:
	var paying := guests[table]
	if paying == null or paying.state != Guest.State.PAYING:
		return
	var tip := roundi(paying.tip * tip_share)
	money += paying.bill + tip
	tips += tip
	guests[table] = null
	if table == table_at_till:
		table_at_till = -1
	_until_next = minf(_until_next, 1.2)
	guest_paid.emit(paying, table, tip)


## Is an order still in the café and not served? Its guest may have left.
func can_pour(order: DrinkOrder) -> bool:
	return counter.has(order) or waiter.tray.has(order)


## The player poured an order by hand.
func pour(order: DrinkOrder, is_perfect: bool) -> void:
	if not can_pour(order):
		return
	order.is_perfect = is_perfect
	perfect += int(is_perfect)


func use_power(power: Power) -> void:
	if powers == 0 or result:
		return
	powers -= 1
	match power:
		Power.FAST:
			_fast_left = FAST_TIME
		Power.BIG_TRAY:
			_big_tray_left = BIG_TRAY_TIME
		Power.CALM:
			for guest in guests:
				if guest:
					guest.patience = minf(guest.full_patience, guest.patience + guest.full_patience * CALM_SHARE)


## The player dealt with the event, or it ran out. [param score] is the good hits of the drum.
func end_event(is_won: bool, score := 0) -> void:
	var kind := event
	match event:
		"ball" when is_won:
			money += BALL_PRIZE
		"ball":
			for guest in guests:
				if guest and guest.is_waiting():
					guest.patience -= guest.full_patience * BALL_ANGER
		"cat" when not is_won and not waiter.tray.is_empty():
			# The cat has the top glass. It must be made, and poured, again.
			var taken: DrinkOrder = waiter.tray.pop_back()
			_make_again(taken)
		"goat" when not is_won and not counter.is_empty():
			_make_again(counter.pop_back())
		"inspector":
			money = maxi(0, money + (INSPECTOR_PRIZE if is_won else -INSPECTOR_FINE))
		"hawi" when is_won:
			for guest in guests:
				if guest and guest.is_waiting():
					guest.patience = minf(guest.full_patience, guest.patience + guest.full_patience * HAWI_JOY)
		"drum":
			drum(score)
		"quarrel" when party:
			party.end_quarrel(is_won)
	event = ""
	if is_won:
		event_solved.emit(kind)


## Someone spoiled a finished order.
func _make_again(taken: DrinkOrder) -> void:
	perfect -= int(taken.is_perfect)
	queue.append(taken.copy())


## Good hits on the drum, at the wedding or any time after it.
func drum(hits: int) -> void:
	drum_hits += hits
	tips += hits * DRUM_TIP
	money += hits * DRUM_TIP


# One answer for each kind of goal.
# gdlint: disable=max-returns
## [reached, wanted, is it won so far].
func goal() -> Array:
	match setup.goal_kind:
		"money":
			return [money, setup.goal_count, money >= setup.goal_count]
		"perfect":
			return [perfect, setup.goal_count, perfect >= setup.goal_count]
		"drum":
			return [drum_hits, setup.goal_count, drum_hits >= setup.goal_count]
		"vip":
			return [maxi(0, roundi(vip_wait)), setup.goal_count, vip_wait >= 0.0 and vip_wait <= setup.goal_count]
		"run":
			return [best_run, setup.goal_count, best_run >= setup.goal_count]
		"tips":
			return [tips, setup.goal_count, tips >= setup.goal_count]
		"sell":
			var count: int = sold.get(setup.goal_drink, 0)
			return [count, setup.goal_count, count >= setup.goal_count]
		"lost":
			return [lost, setup.goal_count, lost <= setup.goal_count and served >= FEWEST_SERVED]
		"joy":
			return [joy(), setup.goal_count, joy() >= setup.goal_count and served >= FEWEST_SERVED]
		"party":
			return [floori(party.joy), setup.goal_count, party.joy >= setup.goal_count]
	return [served, setup.goal_count, served >= setup.goal_count and (setup.lost_max < 0 or lost <= setup.lost_max)]
# gdlint: enable=max-returns


## How happy everyone is so far, out of 100.
func joy() -> int:
	return roundi(100.0 * _joy_sum / _joy_count) if _joy_count else 0


func seconds_left() -> int:
	return maxi(0, ceili(setup.seconds - time))


func tray_size() -> int:
	return setup.tray + (BIG_TRAY if _big_tray_left > 0.0 else 0)


func waiter_speed() -> float:
	return (1.0 + setup.speed + 0.03 * guests.size()) * (1.7 if _fast_left > 0.0 else 1.0)


func guest(id: int) -> Guest:
	var table := table_of(id)
	return guests[table] if table >= 0 else null


func table_of(id: int) -> int:
	return guests.find_custom(func(at: Guest) -> bool: return at != null and at.id == id)


## The waiter wrote the order down.
func take_order(guest_id: int) -> void:
	var from := guest(guest_id)
	if from == null or from.state != Guest.State.WAITING:
		return
	from.state = Guest.State.ORDERED
	from.patience = minf(from.full_patience, from.patience + from.full_patience * 0.22)
	var order := DrinkOrder.new()
	order.guest_id = from.id
	order.drinks = from.drinks.duplicate()
	order.wants_perfect = from.wants_perfect
	queue.append(order)
	order_taken.emit(from)


## The waiter put the order on the table.
func serve(order: DrinkOrder) -> void:
	var to := guest(order.guest_id)
	if to == null or to.state != Guest.State.ORDERED:
		return
	var count := to.drinks.size()
	var price := 0
	for drink in to.drinks:
		price += int(setup.content.drinks[drink].price)
		sold[drink] = sold.get(drink, 0) + 1
	served += count
	run += 1
	best_run = maxi(best_run, run)
	_joy_sum += 0.25 + 0.75 * minf(1.0, to.mood() * 1.45)
	_joy_count += 1
	if to.is_vip:
		vip_wait = to.waited
	to.bill += price * (2 if to.is_vip and setup.vip.get("double", false) else 1)
	to.tip += _tip(to, price) + minf(8.0, run) * 0.3 + (PERFECT_TIP if order.is_perfect else 0.0)
	to.was_served = true
	to.state = Guest.State.DRINKING
	to.time_left = SHISHA_TIME if to.drinks.has(SHISHA) else DRINKING_TIME
	if party:
		party.serve(to.mood())
	order_served.emit(to)
	if run % RUN_FOR_POWER == 0 and powers < MOST_POWERS:
		powers += 1
		power_earned.emit()


func _tip(from: Guest, price: int) -> float:
	if from.mood() <= 0.3:
		return 0.0
	var person := setup.content.people[from.who]
	var young: float = setup.young_tips if person.get("young", false) else 1.0
	return price * 0.35 * from.mood() * person.get("tips", 1.0) * setup.tips * young


func _let_in(delta: float) -> void:
	_until_next -= delta * (BUS_PACE if event == "bus" else 1.0)
	if _until_next > 0.0:
		return
	var free: PackedInt32Array = []
	for table in guests.size():
		if guests[table] == null:
			free.append(table)
	if free:
		_seat(free[_random.randi() % free.size()])
	var part := time / setup.seconds
	var is_rush := setup.rush and ((part > 0.3 and part < 0.46) or (part > 0.7 and part < 0.84))
	if is_rush and not _is_rush:
		rush_started.emit()
	_is_rush = is_rush
	var pace := 1.1
	if time < 6.0:
		pace = 0.6
	elif setup.rush:
		pace = 0.62 if is_rush else 1.3
	_until_next = setup.gap * _random.randf_range(0.75, 1.25) * pace


func _seat(table: int) -> void:
	var party := Guest.new()
	party.is_vip = not setup.vip.is_empty() and not _vip_came and _came >= int(setup.vip.after)
	var names := PackedStringArray([setup.vip.who]) if party.is_vip else _pick_party()
	if names.is_empty():
		return
	party.id = _next_id
	party.who = names[0]
	party.friends = names.slice(1)
	if setup.plan == null:
		for name in names:
			_performers.append_array(setup.content.people_of_act(setup.content.act_of(name)))
	var swaps := setup.pantry.swaps if setup.pantry else 0
	party.drinks = _pick_drinks(names.size())
	var person := setup.content.people[party.who]
	party.full_patience = PATIENCE * person.get("patience", 1.0) * setup.patience
	if setup.pantry and setup.pantry.swaps > swaps:
		party.full_patience *= SECOND_CHOICE
	party.patience = party.full_patience
	party.time_left = floor_plan.arrival_time(table, names.size())
	party.will_change_mind = person.get("changes_mind", false) and _random.randf() < 0.7
	if party.is_vip:
		_vip_came = true
		party.drinks[0] = setup.vip.get("drink", party.drinks[0])
		party.wants_perfect = setup.vip.get("perfect", false)
	else:
		party.wants_perfect = _random.randf() < setup.perfect
		if _random.randf() < setup.rounds:
			party.more_rounds = 2 if _random.randf() < 0.3 else 1
	# The shisha is lit, not poured.
	party.wants_perfect = party.wants_perfect and party.drinks[0] != SHISHA
	_next_id += 1
	_came += 1
	guests[table] = party


## Friends who come together, or someone alone. Nobody sits at two tables.
func _pick_party() -> PackedStringArray:
	var here := _performers.duplicate()
	for party in guests:
		if party:
			here.append(party.who)
			here.append_array(party.friends)
	var is_away := func(name: String) -> bool: return not here.has(name)
	var can_come := func(name: String) -> bool: return not here.has(name) and not setup.on_stage.has(name)
	if _random.randf() < setup.groups:
		var parties := setup.content.groups.filter(func(names: Array) -> bool:
			return setup.people.has(names[0]) and names.all(can_come))
		if parties:
			return PackedStringArray(parties[_random.randi() % parties.size()])
	var alone := Array(setup.people).filter(is_away)
	return PackedStringArray([alone[_random.randi() % alone.size()]]) if alone else PackedStringArray()


## One drink each, and at most one shisha for the table.
func _pick_drinks(count: int) -> PackedStringArray:
	var drinks: PackedStringArray = []
	for i in count:
		var drink := _pick_drink()
		for again in 6:
			if drink == SHISHA and drinks.has(SHISHA):
				drink = _pick_drink()
		drinks.append(_make_sure(drink))
	return drinks


## Takes what a drink is made of off the shelves. If there is not enough of it, the guest has
## something else from the menu.
func _make_sure(drink: String) -> String:
	if setup.pantry == null:
		return drink
	var facts := setup.content.drinks
	var picked := drink
	if not setup.pantry.can_make(facts[drink]):
		var others := offered().filter(func(other: String) -> bool: return other != SHISHA and setup.pantry.can_make(facts[other]))
		if others:
			picked = others[_random.randi() % others.size()]
			setup.pantry.swaps += 1
	setup.pantry.take(facts[picked])
	return picked


## Everything the guests may ask for tonight.
func offered() -> Array:
	return Array(setup.menu) + Array(setup.recipes)


## Everything on the menu comes round before anything comes again, so that no night depends
## on luck. The learned recipes come round on their own.
func _pick_drink() -> String:
	if setup.recipes:
		_recipes_due += RECIPE_SHARE
		if _recipes_due >= 1.0:
			_recipes_due -= 1.0
			return _deal(_recipe_cards, setup.recipes)
	return _deal(_menu_cards, setup.menu)


## Takes the next card, from a new shuffled pile if there is none left.
func _deal(cards: Array[String], menu: PackedStringArray) -> String:
	if cards.is_empty():
		cards.assign(Array(menu))
		for i in range(cards.size() - 1, 0, -1):
			var other := _random.randi() % (i + 1)
			var card := cards[i]
			cards[i] = cards[other]
			cards[other] = card
	return cards.pop_back()


func _run_guest(at: Guest, table: int, delta: float) -> void:
	match at.state:
		Guest.State.ARRIVING:
			at.time_left -= delta
			if at.time_left <= 0.0:
				at.state = Guest.State.WAITING
				guest_sat.emit(at)
		Guest.State.DRINKING:
			at.time_left -= delta
			if at.time_left <= 0.0:
				_finish_round(at)
		Guest.State.PAYING:
			at.paying_for += delta
			if at.paying_for > CASHIER_WAITS[mini(setup.cashier, 3)] and table != table_at_till:
				pay(table)
		Guest.State.WAITING, Guest.State.ORDERED:
			at.waited += delta
			if at.state == Guest.State.WAITING and at.waited > HELPER_WAITS[mini(setup.helper, 3)]:
				waiter.call_to(at)
			at.patience -= delta * _anger()
			if at.will_change_mind and at.state == Guest.State.ORDERED and at.waited > 4.0:
				_change_mind(at)
			if at.patience <= 0.0:
				_lose(at, table)


func _anger() -> float:
	if event == "wind":
		return WIND_ANGER
	if event != "dark":
		return 1.0
	return TORCH_ANGER if setup.torch else DARK_ANGER


func _finish_round(at: Guest) -> void:
	if at.more_rounds == 0 or time >= setup.seconds - 4.0:
		at.state = Guest.State.PAYING
		_let_host_pay(at)
		return
	at.more_rounds -= 1
	at.drinks = _pick_drinks(at.drinks.size())
	at.wants_perfect = false
	at.patience = at.full_patience
	at.waited = 0.0
	at.state = Guest.State.WAITING
	another_round.emit(at)


## At a party the drinks are on the host. The guests only leave a tip, and get up.
func _let_host_pay(at: Guest) -> void:
	if setup.is_on_the_house:
		at.bill = 0
		pay(table_of(at.id))


## Only while the order has not reached the stove.
func _change_mind(at: Guest) -> void:
	at.will_change_mind = false
	var others := Array(setup.menu).filter(func(drink: String) -> bool: return drink != at.drinks[0] and drink != SHISHA)
	for order in queue:
		if order.guest_id == at.id and others:
			at.drinks[0] = others[_random.randi() % others.size()]
			order.drinks = at.drinks.duplicate()
			order_changed.emit(at)


func _lose(at: Guest, table: int) -> void:
	var is_other := func(order: DrinkOrder) -> bool: return order.guest_id != at.id
	queue = queue.filter(is_other)
	stove = stove.filter(is_other)
	counter = counter.filter(is_other)
	waiter.forget(at.id)
	run = 0
	if party:
		party.lose_guest(at.was_served)
	if at.was_served:
		at.state = Guest.State.PAYING
		at.tip = 0.0
		guest_sulked.emit(at)
		_let_host_pay(at)
		return
	lost += 1
	_joy_count += 1
	if at.is_vip:
		vip_wait = NEVER_SERVED
	guests[table] = null
	guest_left.emit(at, table)


func _run_stove(delta: float) -> void:
	# The coal went out.
	if event == "coal":
		return
	while stove.size() < setup.stoves and queue:
		var order: DrinkOrder = queue.pop_front()
		order.time_total = _brewing_time(order.drinks)
		order.time_left = order.time_total
		stove.append(order)
	for order in stove.duplicate():
		order.time_left -= delta
		if order.time_left <= 0.0:
			stove.erase(order)
			counter.append(order)
			order_ready.emit(order)


## The slowest drink, and a little more for each one beside it.
func _brewing_time(drinks: PackedStringArray) -> float:
	var longest := 0.0
	for drink in drinks:
		longest = maxf(longest, setup.content.drinks[drink].time)
	return longest * (1.0 + 0.2 * (drinks.size() - 1)) * setup.brewing


func _run_event(delta: float) -> void:
	if event.is_empty():
		if _events and time >= _events[0].at:
			event = _events.pop_front().kind
			_event_left = EVENT_TIMES.get(event, INF)
			event_started.emit(event)
		return
	_event_left -= delta
	if _event_left <= 0.0:
		var missed := event
		end_event(false)
		event_missed.emit(missed)


## What is ready goes out, everyone who drank pays, the rest go home.
func _close() -> void:
	if _is_closing:
		return
	_is_closing = true
	event = ""
	closing.emit()
	for order: DrinkOrder in waiter.tray + counter:
		serve(order)
	waiter.stop()
	queue.clear()
	stove.clear()
	counter.clear()
	waiter.tray.clear()
	for table in guests.size():
		if guests[table] and guests[table].was_served:
			guests[table].state = Guest.State.PAYING
			_let_host_pay(guests[table])
			pay(table)
		guests[table] = null
	_finish()


func _finish() -> void:
	result = ShiftResult.new()
	result.is_won = goal()[2]
	result.joy = joy()
	result.best_run = best_run
	result.has_run_star = best_run >= setup.combo
	result.has_joy_star = joy() >= setup.happy
	result.money = money
	result.tips = tips
	result.served = served
	result.lost = lost
	if party:
		result.joy = floori(party.joy)
		result.has_run_star = party.stars() > 1
		result.has_joy_star = party.stars() > 2
	finished.emit(result)
