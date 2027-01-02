class_name Crew
extends RefCounted
## How everybody who works here feels about it, and what they already got before their payday.
##
## Nobody leaves for good. Whoever is angry only works a little slower.

const FIRST_MOOD := 70
const BEST_MOOD := 100
## The least for each word, the best one first.
const WORDS: Array[Array] = [[80, "مبسوط"], [55, "مرتاح"], [35, "زعلان شوية"], [0, "زعلان أوي"]]
const HAPPY := 80
const ANGRY := 40
const FOR_HAPPY := {"brewing": 0.96}
const FOR_ANGRY := {"speed": -0.05, "brewing": 1.06}
## What changes a mood.
const PAID := 7
const NOT_PAID := -26
const WHOLE_ADVANCE := 11
const HALF_ADVANCE := 5
const NO_ADVANCE := -8
const MORE_WAGE := 26
const GIFT := 16
const NO_RAISE := -14
## One raise, as a part of the first wage, and how many there can be.
const RAISE := 0.12
const MOST_RAISES := 5
## Who wants money does so in the middle of a week, and seldom.
const ADVANCE_DAYS: Array[int] = [2, 3, 4]
const ADVANCE_NIGHTS: Array[int] = [2, 3]
const ADVANCE_REST := 10
const ADVANCE_CHANCE := 0.4
const RAISE_REST := 24
const RAISE_CHANCE := 0.35
const GIFT_NIGHTS := 3
const ROUND := 5.0

var mood: Dictionary[String, int] = {}
## What is taken off the next wages.
var advances: Dictionary[String, int] = {}
var raises: Dictionary[String, int] = {}
## Nights of this week on which everybody who had to be hired was really here.
var nights: Dictionary[String, int] = {}
## The evenings on which somebody last asked for an advance and for a raise.
var last_advance := 0
var last_raise := 0


## Who works here, out of [param workers] of the packs. Some have to be hired in the shop first, and
## want no wage before the chapter about them.
static func of_cafe(workers: Dictionary, upgrades: Dictionary, is_known: bool) -> Dictionary:
	var here := {}
	for id: String in workers:
		if not workers[id].has("job") or (is_known and upgrades.get(workers[id].job, 0) > 0):
			here[id] = workers[id]
	return here


## A night is over. Whoever was hired only now, or stayed at home, gets nothing for it.
func count_night(workers: Dictionary, setup: ShiftSetup) -> void:
	for id: String in workers:
		if workers[id].has("job") and setup.get(workers[id].job) > 0:
			nights[id] = nights.get(id, 0) + 1


## For how many nights of a week with [param days] a worker is paid.
func nights_of(id: String, worker: Dictionary, days: int) -> int:
	return nights.get(id, 0) if worker.has("job") else days


func mood_of(id: String) -> int:
	return mood.get(id, FIRST_MOOD)


static func word_for(feeling: int) -> String:
	for entry in WORDS:
		if feeling >= entry[0]:
			return entry[1]
	return WORDS[-1][1]


func cheer(id: String, by: int) -> void:
	mood[id] = clampi(mood_of(id) + by, 0, BEST_MOOD)


## A wage of the packs with every raise.
func with_raises(id: String, wage: int) -> int:
	return roundi(wage * (1.0 + RAISE * raises.get(id, 0)))


## What everybody together does to a night.
func effect() -> Dictionary:
	if mood.is_empty():
		return {}
	var average: float = mood.values().reduce(func(sum: int, one: int) -> int: return sum + one, 0) / float(mood.size())
	if average >= HAPPY:
		return FOR_HAPPY
	return FOR_ANGRY if average < ANGRY else {}


## Who wants an advance this evening, and how much: {"who", "amount"}, or nothing. [param wages] has
## the wage of everybody for one night.
func wish_for_advance(wages: Dictionary, days: int, evenings: int, luck: RandomNumberGenerator) -> Dictionary:
	if days not in ADVANCE_DAYS or evenings - last_advance < ADVANCE_REST or luck.randf() > ADVANCE_CHANCE:
		return {}
	var free := wages.keys().filter(func(id: String) -> bool: return not advances.has(id))
	if free.is_empty():
		return {}
	var who: String = free[luck.randi_range(0, free.size() - 1)]
	return {"who": who, "amount": ceili(wages[who] * ADVANCE_NIGHTS[luck.randi_range(0, 1)] / ROUND) * int(ROUND)}


## Who wants a higher wage, right after a payday, or nobody. An angry one comes sooner.
func wish_for_raise(wages: Dictionary, days: int, evenings: int, luck: RandomNumberGenerator) -> String:
	if days > 0 or evenings - last_raise < RAISE_REST:
		return ""
	var able := wages.keys().filter(func(id: String) -> bool: return raises.get(id, 0) < MOST_RAISES)
	able.sort_custom(func(a: String, b: String) -> bool: return mood_of(a) < mood_of(b))
	if able.is_empty() or (mood_of(able[0]) >= ANGRY and luck.randf() > RAISE_CHANCE):
		return ""
	return able[0] if mood_of(able[0]) < ANGRY else able[luck.randi_range(0, able.size() - 1)]


func give_advance(id: String, amount: int, feeling: int) -> void:
	if amount > 0:
		advances[id] = advances.get(id, 0) + amount
	cheer(id, feeling)


func give_raise(id: String) -> void:
	raises[id] = raises.get(id, 0) + 1
	cheer(id, MORE_WAGE)


## Payday: [param earned] is what the worker should get. What is left of the advance stays for next time.
func close_week(id: String, earned: int, is_paid: bool) -> void:
	cheer(id, PAID if is_paid else NOT_PAID)
	var left: int = advances.get(id, 0) - earned
	if left > 0:
		advances[id] = left
	else:
		advances.erase(id)


func to_json() -> Dictionary:
	return {"mood": mood, "advances": advances, "raises": raises, "nights": nights, "last_advance": last_advance, "last_raise": last_raise}


func read(data: Dictionary) -> void:
	SavedNumbers.take(data.get("mood"), mood, 0, BEST_MOOD)
	SavedNumbers.take(data.get("advances"), advances, 1)
	SavedNumbers.take(data.get("raises"), raises, 0, MOST_RAISES)
	SavedNumbers.take(data.get("nights"), nights)
	last_advance = SavedNumbers.one(data, "last_advance")
	last_raise = SavedNumbers.one(data, "last_raise")
