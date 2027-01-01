class_name AccountsChecker
extends PieceChecker
## Checks the books of the café: see [Accounts].

const KEYS: PackedStringArray = ["chapters", "workers", "rent", "bills", "goods", "loan", "words"]
const CHAPTER_KEYS: PackedStringArray = ["after", "title", "note", "talk", "how", "warning"]
const WORKER_KEYS: PackedStringArray = ["price", "each_night", "late", "warning"]
const RENT_KEYS: PackedStringArray = ["who", "price", "each_night", "note", "warning", "visit"]
const VISIT_KEYS: PackedStringArray = ["title", "talk", "question", "all", "half", "drawer"]
const BILL_KEYS: PackedStringArray = ["name", "note", "price", "each_night", "each", "from", "late"]
const GOOD_KEYS: PackedStringArray = ["name", "label", "price", "holder", "color"]
const LOAN_KEYS: PackedStringArray = ["who", "price", "each_night", "warning"]
## What is said when the week is closed, and when something has run out.
const WORDS: PackedStringArray = ["payday", "best", "good", "edge", "loss", "paid", "rent", "no_rent", "gift", "ran_out"]
const MOST_WORKERS := 6
const MOST_BILLS := 4
## As many as there is room for on the shelves.
const MOST_GOODS := 8
## What somebody who was not paid may do to a night. Nothing that could make it impossible.
const LATE_NUMBERS := {"patience": [0.8, 1], "tips": [0.5, 1], "speed": [-0.2, 0], "brewing": [1, 1.25]}


func read(own: PackContent, before: PackContent) -> void:
	_knows_names = before != null
	_people = own.people.merged(before.people) if before else own.people
	if own.accounts.is_empty():
		return
	var facts := own.accounts
	_known_keys(facts, KEYS, "accounts", "accounts")
	for key in KEYS:
		if facts.get(key) is not Dictionary:
			_problem("accounts", "%s must be a group of fields" % key)
	if problems:
		return
	_check_chapters(facts.chapters)
	_check_each(facts.workers, MOST_WORKERS, "worker", _check_worker)
	_check_each(facts.bills, MOST_BILLS, "bill", _check_bill)
	_check_each(facts.goods, MOST_GOODS, "good", _check_good)
	_check_rent(facts.rent)
	_known_keys(facts.loan, LOAN_KEYS, "loan", "loan")
	_known(facts.loan.get("who"), _people, "loan")
	_check_price(facts.loan, "loan")
	_text(facts.loan, "warning", "loan")
	for key in WORDS:
		_check_line(facts.words.get(key), "words, " + key)


## A later chapter must not open before an earlier one.
func _check_chapters(chapters: Dictionary) -> void:
	_known_keys(chapters, Accounts.CHAPTERS, "chapters", "accounts")
	var last := 0
	for id in Accounts.CHAPTERS:
		var where := "chapter " + id
		if chapters.get(id) is not Dictionary:
			_problem(where, "it is missing")
			continue
		var chapter: Dictionary = chapters[id]
		_known_keys(chapter, CHAPTER_KEYS, "chapter", where)
		_number(chapter, "after", where, last, 10000)
		last = int(chapter.after) if chapter.get("after") is float else last
		_text(chapter, "title", where)
		_text(chapter, "note", where)
		_text(chapter, "how", where)
		_check_talk(chapter.get("talk"), where)
	if chapters.get(Accounts.BILLS) is Dictionary:
		_text(chapters[Accounts.BILLS], "warning", "chapter bills")


func _check_each(group: Dictionary, most: int, what: String, check: Callable) -> void:
	if group.is_empty() or group.size() > most:
		_problem(what, "there must be 1 to %d" % most)
	for id: String in group:
		var where := "%s %s" % [what, id]
		if group[id] is Dictionary:
			check.call(id, group[id], where)
		else:
			_problem(where, "it must be a group of fields")


func _check_worker(id: String, worker: Dictionary, where: String) -> void:
	if id in [Accounts.RENT, Accounts.BILLS, Accounts.LOAN]:
		_problem(where, "somebody else is called that on a payday")
	_known_keys(worker, WORKER_KEYS, "worker", where)
	_known(id, _people, where)
	_check_price(worker, where)
	_text(worker, "warning", where)
	_check_late(worker.get("late"), where)


func _check_bill(_id: String, bill: Dictionary, where: String) -> void:
	_known_keys(bill, BILL_KEYS, "bill", where)
	_text(bill, "name", where)
	_text(bill, "note", where)
	_check_price(bill, where)
	_number(bill, "each", where, 0, 1)
	_check_late(bill.get("late"), where)
	var looks: Variant = bill.get("from", [])
	if looks is not Array:
		_problem(where, "from must be a list of looks of what the shop sells")
		return
	for look: Variant in looks:
		_uses("look." + str(look), where)


func _check_good(id: String, good: Dictionary, where: String) -> void:
	_known_keys(good, GOOD_KEYS, "good", where)
	if not id.is_valid_filename():
		_problem(where, "the id is unusable")
	_text(good, "name", where)
	_text(good, "label", where)
	_number(good, "price", where, 0.1, 1000)
	_uses("holder." + str(good.get("holder")), where)
	if good.get("color") is not String or not Color.html_is_valid(good.color):
		_problem(where, "color must be written like a8380e")


func _check_rent(rent: Dictionary) -> void:
	_known_keys(rent, RENT_KEYS, "rent", "rent")
	_known(rent.get("who"), _people, "rent")
	_check_price(rent, "rent")
	_text(rent, "note", "rent")
	_text(rent, "warning", "rent")
	if rent.get("visit") is not Dictionary:
		_problem("rent", "the visit of the landlord is missing")
		return
	_known_keys(rent.visit, VISIT_KEYS, "visit", "rent")
	_text(rent.visit, "title", "rent")
	_text(rent.visit, "question", "rent")
	_check_talk(rent.visit.get("talk"), "rent")
	for answer in ["all", "half", "drawer"]:
		_check_line(rent.visit.get(answer), "rent")


func _check_late(late: Variant, where: String) -> void:
	if late is not Dictionary:
		_problem(where, "late must be a group of effects")
		return
	for key: Variant in late:
		if LATE_NUMBERS.has(key):
			_number(late, key, where, LATE_NUMBERS[key][0], LATE_NUMBERS[key][1])
		else:
			_problem(where, "nobody who waits for money can change " + str(key))
