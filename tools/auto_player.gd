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
	shift = Shift.new(setup, random_seed)
	shift.order_ready.connect(_pour)
	# A lambda would keep the shift and this player alive for ever, as each would hold the other.
	shift.event_started.connect(_look_up)
	while shift.result == null:
		shift.step(STEP)
		_mind_event()
		if shift.time >= _next_action:
			_next_action = shift.time + _act() * _random.randf_range(0.7, 1.3)
	return shift.result


## Buys the cheapest thing in the shop again and again, while there is money.
static func go_shopping(progress: Node, content: PackContent) -> void:
	while true:
		var goods := content.upgrades.keys().filter(func(id: String) -> bool: return progress.can_buy(id, content))
		if goods.is_empty():
			return
		goods.sort_custom(func(a: String, b: String) -> bool: return progress.price_of(a, content) < progress.price_of(b, content))
		progress.buy(goods[0], content)


func _look_up(_event: String) -> void:
	_event_time = 0.0
	_is_missed = _random.randf() < _kind.miss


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
	else:
		return 0.15
	return _kind.pace


func _is_somebody_angry() -> bool:
	return shift.guests.any(func(guest: Guest) -> bool: return guest and guest.is_waiting() and guest.patience < 6.0)
