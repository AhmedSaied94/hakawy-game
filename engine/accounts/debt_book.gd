class_name DebtBook
extends RefCounted
## Who borrowed money from the café, and when they want to bring it back. Most do. Some have to be asked.

enum Word { KIND, FIRM }

const MOST_DEBTS := 3
## Evenings until they want to pay.
const SOONEST := 3
const LATEST := 6
## The three sums somebody may ask for, as parts of the smallest.
const PARTS: Array[float] = [1.0, 1.5, 2.0]
const ROUND := 5.0
const REST := 8
const CHANCE := 0.5
## How likely somebody who is late comes by themselves on an evening.
const CONSCIENCE := 0.1
## How likely a friendly and a firm word help, less for those who like to forget.
const KIND := 0.65
const FIRM := 0.3
const FORGETS := 0.5
const EACH_TIME := 0.1
const FAME_FOR_GIVING := 2
const FAME_FOR_REFUSING := -1
const FAME_FOR_FIRM := -2
const FAME_FOR_FORGIVING := 7


class Debt:
	var who := ""
	var amount := 0
	## The evening on which it should be paid back.
	var due := 0
	## How often they had an excuse, and the evening on which they were asked last.
	var excuses := 0
	var asked := -1


var debts: Array[Debt] = []
var last := 0


func of(who: String) -> Debt:
	for debt in debts:
		if debt.who == who:
			return debt
	return null


func total() -> int:
	return debts.reduce(func(sum: int, debt: Debt) -> int: return sum + debt.amount, 0)


## What should have been paid back by now.
func overdue(evenings: int) -> int:
	return debts.reduce(func(sum: int, debt: Debt) -> int: return sum + (debt.amount if evenings >= debt.due else 0), 0)


## Who wants to borrow something this evening: {"who", "amount", "nights"}, or nothing.
func wish(people: Dictionary, smallest: int, evenings: int, luck: RandomNumberGenerator) -> Dictionary:
	if debts.size() >= MOST_DEBTS or evenings - last < REST or luck.randf() > CHANCE:
		return {}
	var free := people.keys().filter(func(id: String) -> bool: return of(id) == null)
	if free.is_empty():
		return {}
	return {"who": free[luck.randi_range(0, free.size() - 1)], "nights": luck.randi_range(SOONEST, LATEST),
		"amount": roundi(smallest * PARTS[luck.randi_range(0, PARTS.size() - 1)] / ROUND) * int(ROUND)}


func lend(who: String, amount: int, due: int) -> void:
	var debt := Debt.new()
	debt.who = who
	debt.amount = amount
	debt.due = due
	debts.append(debt)


## Everybody who came by themselves tonight. They are crossed out. [param people] says how much each
## of them likes to forget.
func come_back(people: Dictionary, evenings: int, luck: RandomNumberGenerator) -> Array[Debt]:
	var came: Array[Debt] = []
	for debt in debts:
		if evenings < debt.due:
			continue
		var chance := 1.0 - _forgets(debt.who, people) if evenings == debt.due else CONSCIENCE
		if luck.randf() < chance:
			came.append(debt)
	for debt in came:
		debts.erase(debt)
	return came


func can_ask(debt: Debt, evenings: int) -> bool:
	return evenings >= debt.due and debt.asked < evenings


## The player wants the money back. Returns whether it is there: then the debt is crossed out.
func ask(debt: Debt, word: Word, people: Dictionary, evenings: int, luck: RandomNumberGenerator) -> bool:
	debt.asked = evenings
	var chance := KIND + (FIRM if word == Word.FIRM else 0.0) - FORGETS * _forgets(debt.who, people) + EACH_TIME * debt.excuses
	if luck.randf() < chance:
		debts.erase(debt)
		return true
	debt.excuses += 1
	return false


func forgive(debt: Debt) -> void:
	debts.erase(debt)


func to_json() -> Dictionary:
	return {"last": last, "debts": debts.map(func(debt: Debt) -> Dictionary:
		return {"who": debt.who, "amount": debt.amount, "due": debt.due, "excuses": debt.excuses, "asked": debt.asked})}


func read(data: Dictionary) -> void:
	last = SavedNumbers.one(data, "last")
	var list: Variant = data.get("debts")
	for entry: Variant in (list if list is Array else []):
		if entry is not Dictionary or entry.get("who") is not String or of(entry.who) or debts.size() >= MOST_DEBTS:
			continue
		lend(entry.who, SavedNumbers.one(entry, "amount"), SavedNumbers.one(entry, "due"))
		debts[-1].excuses = SavedNumbers.one(entry, "excuses")
		debts[-1].asked = SavedNumbers.one(entry, "asked", -1, -1)


static func _forgets(who: String, people: Dictionary) -> float:
	return people.get(who, {}).get("forgets", 0.5)
