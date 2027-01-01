class_name AutoPlayer
extends RefCounted
## Plays a shift by itself, about as well as a person who is good, average or new.
##
## It has its own random numbers, so many can play at the same time on different threads.

const STEP := 0.1
## Seconds between two actions, chance of a perfect pour, share of beats that hit the drum,
## seconds to notice an event and how often it is not noticed at all.
const KINDS := {
	"good": {"pace": 0.5, "pour": 0.8, "beat": 0.88, "notice": 1.5, "miss": 0.03},
	"middle": {"pace": 0.9, "pour": 0.65, "beat": 0.75, "notice": 2.5, "miss": 0.12},
	"new": {"pace": 1.5, "pour": 0.45, "beat": 0.6, "notice": 4.0, "miss": 0.25},
}
const BEATS := 16
## Things that take a few taps to put right take this much longer.
const TAPPING := 1.2

var shift: Shift

var _kind: Dictionary
var _random := RandomNumberGenerator.new()
var _next_action := 0.0
var _event_time := 0.0
var _is_missed := false


func _init(kind: String) -> void:
	_kind = KINDS[kind]


func play(setup: ShiftSetup, random_seed: int) -> ShiftResult:
	_random.seed = random_seed
	_next_action = 0.0
	_event_time = 0.0
	_is_missed = false
	shift = Shift.new(setup, random_seed)
	shift.order_ready.connect(_pour)
	# A lambda would keep the shift and this player alive for ever, as each would hold the other.
	shift.event_started.connect(_look_up)
	if shift.party:
		shift.party.part_started.connect(_take_part)
	while shift.result == null:
		shift.step(STEP)
		_mind_event()
		if shift.time >= _next_action:
			_next_action = shift.time + _act() * _random.randf_range(0.7, 1.3)
	return shift.result


## Hires what the guests hope for and then the best of the rest, as long as the deposit lasts.
## With [param is_greedy] only one thing, to keep more of the money.
static func prepare(plan: PartyPlan, content: PackContent, is_greedy := false) -> void:
	var party := content.parties[plan.id]
	var wishes: Array = party.picks.duplicate()
	wishes.sort_custom(func(a: String, b: String) -> bool:
		if (a == party.loves) != (b == party.loves):
			return a == party.loves
		return content.acts[a].joy > content.acts[b].joy)
	for pick: String in wishes:
		if plan.can_add(pick, content.acts) and not (is_greedy and plan.picks):
			plan.picks.append(pick)
	plan.is_ready = true


## Agrees to whatever somebody books, and holds the big night right away.
static func hold_party(progress: Node, content: PackContent, kind: String, round: int) -> void:
	var nights: int = progress.stars.size()
	var evenings: int = progress.street.evenings
	var card: EveningCard = progress.bookings.next_card(content, nights, evenings, progress.fame)
	if card == null:
		return
	progress.close_card(card, content, round % 2)
	var plan: PartyPlan = progress.bookings.plan
	if plan == null:
		return
	prepare(plan, content, round % 3 == 2)
	progress.earn({"money": plan.left(content.acts)})
	var night := content.nights[progress.stars.keys()[-1]]
	var setup := ShiftSetup.from_party(plan, night, content, progress.upgrades)
	progress.settle(night, setup, AutoPlayer.new(kind).play(setup, evenings * 100 + round))


## Buys the cheapest thing in the shop again and again, while there is money. [param kept] is for
## whoever must be paid soon.
static func go_shopping(progress: Node, content: PackContent, kept := 0) -> void:
	while true:
		var goods := content.upgrades.keys().filter(func(id: String) -> bool:
			return progress.can_buy(id, content) and progress.price_of(id, content) <= progress.money - kept)
		if goods.is_empty():
			return
		goods.sort_custom(func(a: String, b: String) -> bool: return progress.price_of(a, content) < progress.price_of(b, content))
		progress.buy(goods[0], content)


## Reads about the new chapters of the books, answers the landlord, and pays on payday.
## [param round] decides how: some never think of the envelope. Returns how the week went, if it is
## over now, or null.
static func keep_books(progress: Node, content: PackContent, round: int) -> Payday.Statement:
	var accounts: Accounts = progress.accounts
	accounts.saves = round % 2 == 0
	accounts.buys = true
	var card := accounts.next_card(content.accounts, progress.stars.size(), progress.street.evenings)
	if card:
		var choice := 0
		while card.is_question() and -card.choices[choice].get("money", 0) > progress.money:
			choice += 1
		progress.close_card(card, content, choice)
	for id: String in accounts.late.keys():
		Payday.pay_late(progress, id)
	if not accounts.is_payday():
		return null
	var dues := Payday.dues(accounts, content)
	var short: int = Payday.total(dues) - progress.money
	if short > 0 and short <= Payday.most_to_lend(accounts, content.accounts):
		Payday.borrow(progress, short)
	var paid: PackedStringArray = []
	var left: int = progress.money
	for due in dues:
		if due.amount <= left:
			paid.append(due.id)
			left -= due.amount
	return Payday.close(progress, content, paid)


## What a careful player leaves in the drawer for the next payday.
static func kept_for_payday(progress: Node, content: PackContent) -> int:
	var accounts: Accounts = progress.accounts
	return Payday.total(Payday.dues(accounts, content)) if accounts.is_open() else 0


## Reads what happened in the street, and answers a move with one answer after the other. Pays
## for a trick when the rival has many guests and there is money for three.
static func look_at_street(progress: Node, content: PackContent, round: int) -> void:
	var nights: int = progress.stars.size()
	var card: EveningCard = progress.street.next_card(content, nights)
	if card:
		var choice: int = (round + progress.street.answers.size()) % maxi(1, card.choices.size())
		while card.is_move() and -card.choices[choice].get("money", 0) > progress.money:
			choice = (choice + 1) % card.choices.size()
		progress.close_card(card, content, choice)
	if not progress.street.is_open(content, nights):
		return
	for trick: Dictionary in content.street.tricks:
		var can_pay: bool = Street.price_of(trick, nights) * 3 < progress.money
		if can_pay and progress.street.share > Street.FAIR:
			progress.play_trick(trick)


func _look_up(_event: String) -> void:
	_event_time = 0.0
	_is_missed = _random.randf() < _kind.miss


func _take_part(part: Dictionary) -> void:
	if part.kind == Party.MOMENT:
		shift.party.finish_moment(_kind.beat)


func _pour(order: DrinkOrder) -> void:
	if order.wants_perfect:
		shift.pour(order, _random.randf() < _kind.pour)


func _mind_event() -> void:
	if shift.event in ["", "bus"]:
		return
	_event_time += STEP
	if shift.event == "drum":
		var hits := range(BEATS).filter(func(_beat: int) -> bool: return _random.randf() < _kind.beat).size()
		shift.end_event(true, hits)
	elif not Shift.EVENT_TIMES.has(shift.event):
		# It stays until someone puts it right, so everybody notices in the end.
		if _event_time > _kind.notice + TAPPING:
			shift.end_event(true)
	elif _event_time > _kind.notice and not _is_missed:
		shift.end_event(true)


## Does the most pressing thing and returns how long it takes.
func _act() -> float:
	var paying := -1
	var waiting := -1
	var least := INF
	for table in shift.guests.size():
		var guest := shift.guests[table]
		if guest == null:
			continue
		if guest.state == Guest.State.PAYING:
			paying = table
		elif guest.state == Guest.State.WAITING and not shift.waiter.is_called_to(guest) and guest.patience < least:
			least = guest.patience
			waiting = table
	if waiting >= 0:
		shift.tap(waiting)
	elif paying >= 0:
		shift.pay(paying)
		return _kind.pace * 2.5
	elif shift.powers and _is_somebody_angry():
		shift.use_power(Shift.Power.CALM)
	elif shift.party and shift.party.join():
		return _kind.pace * 1.5
	else:
		return 0.15
	return _kind.pace


func _is_somebody_angry() -> bool:
	return shift.guests.any(func(guest: Guest) -> bool: return guest and guest.is_waiting() and guest.patience < 6.0)
