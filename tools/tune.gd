extends SceneTree
## Finds the numbers of the nights of some places by playing them many times:
##   godot --headless --path . --script tools/tune.gd -- <folder with packs> <folder for the numbers> <place> ...
##
## An average player plays every night with what they own by then, which is all that came to
## the shop a few nights before. The goal is set so that they win about as often as
## [method _wanted_wins] says. No place needs the numbers of another, so many can be tuned at
## the same time. hakawy-packs/tools/stages/plan.py puts the numbers into the packs and finds
## the prices of the shop from them.

const PLAYER := "middle"
const ROUNDS := 40
## Part of a shift's money that the first win brings on top.
const REWARD_SHARE := 0.35
## Nights until they have bought something new.
const SAVING_TIME := 2
## How often the average player gets each of the two extra stars.
const STAR_SHARE := 0.45
## Small, because some nights go from too hard to too easy within a tenth.
const PATIENCE_STEP := 1.03
const LEAST_PATIENCE := 0.27
const MOST_PATIENCE := 1.1
const HALVINGS := 5
const FEW_ROUNDS := 20
## A night where guests may leave is fine when it is won at most this much too often.
const CLOSE := 0.08
## These teach the game, so their guests stay as patient as they were made.
const FIRST_NIGHTS := 3
const LOWEST_COUNT := {"serve": 5, "money": 50, "tips": 10, "run": 3, "sell": 2, "perfect": 2, "drum": 5, "joy": 60, "vip": 8, "lost": 0}
const HIGHEST_COUNT := {"joy": 92, "drum": 14, "vip": 45, "perfect": 12}

var _content := PackContent.new()
var _nights := {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	_content.add(PackFiles.open(PackStore.BUILT_IN.path_join("cairo")))
	for folder in DirAccess.get_directories_at(args[0]):
		var problems := _content.add(PackFiles.open(args[0].path_join(folder)))
		assert(problems.is_empty(), "%s: %s" % [folder, problems])
	for place in args.slice(2):
		var number := (int(_content.places[place].order) - 1) * 12
		for id in _content.nights_of(place):
			_tune(id, number)
			number += 1
		_save(args[1].path_join(place + ".json"))
	quit()


## How often the average player should win a night at once. Every place starts easy and ends
## hard, and every place is a little harder than the one before.
func _wanted_wins(number: int) -> float:
	var spot := number % 12
	var place := number / 12
	if place == 0:
		return 0.98 - 0.022 * spot
	# A quiet night after a hard one.
	var rest := 0.08 if spot in [4, 8] else 0.0
	return 0.93 - 0.026 * spot - 0.003 * place + rest


## The level of everything that has been in the shop for a while.
func _owned_by(number: int) -> Dictionary[String, int]:
	var owned: Dictionary[String, int] = {}
	for id in _content.upgrades:
		var nights: Array = _content.upgrades[id].nights
		var level := nights.filter(func(after: float) -> bool: return after <= number - SAVING_TIME).size()
		if level:
			owned[id] = level
	return owned


## The share of guests who give up on the average player. Nobody should feel safe for long.
func _wanted_leavers(number: int) -> float:
	if number < 12:
		return 0.002 + 0.003 * number
	return 0.01 + 0.005 * (number % 12) + 0.0005 * (number / 12)


func _tune(id: String, number: int) -> void:
	var night := _content.nights[id]
	var wanted := _wanted_wins(number)
	var owned := _owned_by(number)
	var evenings := []
	if number < FIRST_NIGHTS:
		pass
	elif night.goal.kind == "lost":
		evenings = _tune_lost(night, owned, number, wanted)
	else:
		var leavers := _wanted_leavers(number)
		_find_patience(night, owned, func(some: Array) -> bool: return _mean(some, "lost") < leavers * _mean(some, "parties"))
	if evenings.is_empty():
		evenings = _play_many(night, owned, ROUNDS)
	while _wins(night.goal, _easiest_count(night.goal), evenings) < wanted and night.shift.patience < MOST_PATIENCE:
		night.shift.patience = snappedf(night.shift.patience * PATIENCE_STEP, 0.001)
		evenings = _play_many(night, owned, ROUNDS)
	if night.goal.kind != "lost":
		night.goal.count = _best_count(night.goal, evenings, wanted)
	_book(id, night, evenings, wanted)


## Guests never get less patient than [constant LEAST_PATIENCE], so when that is still too easy
## fewer of them may leave. Returns the evenings with the numbers it chose.
func _tune_lost(night: Dictionary, owned: Dictionary[String, int], number: int, wanted: float) -> Array:
	var evenings := []
	for count in range(2 if number < 120 else 3, 0, -1):
		night.goal.count = count
		_find_patience(night, owned, func(some: Array) -> bool: return _wins(night.goal, count, some) > wanted)
		evenings = _play_many(night, owned, ROUNDS)
		if _wins(night.goal, count, evenings) <= wanted + CLOSE:
			break
	return evenings


## Halves the range again and again. [param is_too_easy] looks at a few evenings.
func _find_patience(night: Dictionary, owned: Dictionary[String, int], is_too_easy: Callable) -> void:
	var low := LEAST_PATIENCE
	var high := MOST_PATIENCE
	for step in HALVINGS:
		night.shift.patience = snappedf(sqrt(low * high), 0.001)
		if is_too_easy.call(_play_many(night, owned, FEW_ROUNDS)):
			high = night.shift.patience
		else:
			low = night.shift.patience


## For a "lost" goal the count is set already.
func _easiest_count(goal: Dictionary) -> int:
	match goal.kind:
		"lost":
			return goal.count
		"vip":
			return HIGHEST_COUNT.vip
	return LOWEST_COUNT[goal.kind]


## Plays with both answers to the question of the night.
func _play_many(night: Dictionary, owned: Dictionary[String, int], rounds: int) -> Array:
	var evenings := []
	for round in rounds:
		var setup := ShiftSetup.from_night(night, round % 2, _content, 0, owned)
		var player := AutoPlayer.new(PLAYER)
		player.play(setup, round + 1)
		var shift := player.shift
		evenings.append({
			"serve": shift.served, "money": shift.money, "tips": shift.tips, "run": shift.best_run, "perfect": shift.perfect,
			"drum": shift.drum_hits, "joy": shift.joy(), "lost": shift.lost, "vip": roundi(shift.vip_wait) if shift.vip_wait >= 0.0 else 999,
			"sell": shift.sold.get(setup.goal_drink, 0), "parties": shift._came, "extra": setup.bonus - setup.cost,
		})
	return evenings


## The share of evenings that reach [param count].
func _wins(goal: Dictionary, count: int, evenings: Array) -> float:
	var most_lost := int(goal.get("lost_max", 1000))
	var won := evenings.filter(func(evening: Dictionary) -> bool:
		if goal.kind in ["lost", "joy"] and evening.serve < Shift.FEWEST_SERVED:
			return false
		if goal.kind in ["lost", "vip"]:
			return evening[goal.kind] <= count
		return evening[goal.kind] >= count and evening.lost <= most_lost)
	return float(won.size()) / evenings.size()


func _best_count(goal: Dictionary, evenings: Array, wanted: float) -> int:
	var lowest: int = LOWEST_COUNT[goal.kind]
	var highest: int = HIGHEST_COUNT.get(goal.kind, 1000000)
	var best := lowest
	var least := INF
	for evening: Dictionary in evenings:
		var count := clampi(_round_count(goal.kind, evening[goal.kind]), lowest, highest)
		var off := absf(_wins(goal, count, evenings) - wanted)
		if off < least:
			best = count
			least = off
	return best


func _round_count(kind: String, count: int) -> int:
	if kind not in ["money", "tips"]:
		return count
	var step := 5 if count < 200 else 10 if count < 1000 else 50
	return int(floorf(float(count) / step)) * step


func _book(id: String, night: Dictionary, evenings: Array, wanted: float) -> void:
	var money := _mean(evenings, "money")
	var wins := maxf(0.2, _wins(night.goal, night.goal.count, evenings))
	var reward := roundi(money * REWARD_SHARE)
	_nights[id] = {
		"count": int(night.goal.count), "reward": reward, "patience": night.shift.patience,
		# What they earn while they lose, and at last when they win.
		"income": roundi(money + reward + _mean(evenings, "extra") + (1.0 / wins - 1.0) * money * 0.6),
		"combo": clampi(_star_line(evenings, "run"), 5, 99), "happy": clampi(_star_line(evenings, "joy"), 60, 96),
	}
	print("%-16s %-7s %5d  wins %3d%% (%3d%%)  money %5d  lost %.1f of %d  joy %d  run %d  patience %.2f" % [
		id, night.goal.kind, night.goal.count, roundi(wins * 100), roundi(wanted * 100), money,
		_mean(evenings, "lost"), _mean(evenings, "parties"), _mean(evenings, "joy"), _mean(evenings, "run"), night.shift.patience])


## What the better evenings reach.
func _star_line(evenings: Array, key: String) -> int:
	var values := evenings.map(func(evening: Dictionary) -> int: return evening[key])
	values.sort()
	return values[int(values.size() * (1.0 - STAR_SHARE))]


func _mean(evenings: Array, key: String) -> float:
	return evenings.reduce(func(sum: float, evening: Dictionary) -> float: return sum + evening[key], 0.0) / evenings.size()


func _save(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(_nights, "\t") + "\n")
	_nights = {}
