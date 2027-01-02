class_name AccountsChecker
extends PieceChecker
## Checks the books of the café: see [Accounts].

const KEYS: PackedStringArray = ["chapters", "workers", "rent", "bills", "goods", "loan", "words", "kinds", "club", "lending", "devices",
	"branches"]
const CHAPTER_KEYS: PackedStringArray = ["after", "title", "note", "talk", "how", "warning"]
const WORKER_KEYS: PackedStringArray = ["price", "each_night", "late", "warning", "job", "says"]
## Who must be hired in the shop first, and the looks of them.
const JOBS: PackedStringArray = ["helper", "cashier"]
const SAYS_KEYS: PackedStringArray = ["ask", "thanks", "wait", "raise", "raised"]
const RENT_KEYS: PackedStringArray = ["who", "price", "each_night", "note", "warning", "visit"]
const VISIT_KEYS: PackedStringArray = ["title", "talk", "question", "all", "half", "drawer"]
const BILL_KEYS: PackedStringArray = ["name", "note", "price", "each_night", "each", "from", "late", "of_sales"]
const GOOD_KEYS: PackedStringArray = ["name", "label", "price", "holder", "color"]
const LOAN_KEYS: PackedStringArray = ["who", "price", "each_night", "warning"]
## What is said when the week is closed, and when something has run out.
const WORDS: PackedStringArray = ["payday", "best", "good", "edge", "loss", "paid", "rent", "no_rent", "gift", "ran_out"]
const KIND_KEYS: PackedStringArray = ["name", "note", "cups"]
const CLUB_KEYS: PackedStringArray = ["price", "each_night", "members", "warning", "late"]
const LENDING_KEYS: PackedStringArray = ["price", "each_night", "half", "no", "people"]
const DEBTOR_KEYS: PackedStringArray = ["forgets", "talk", "excuses", "pays", "thanks", "forgiven"]
const DEVICE_KEYS: PackedStringArray = ["title", "note", "price", "each_night", "talk", "mended", "waits"]
const BRANCH_KEYS: PackedStringArray = ["price", "nights"]
const MOST_KINDS := 5
const MOST_DEBTORS := 12
const MOST_DEVICES := 8
const MOST_WORKERS := 6
const MOST_BILLS := 5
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
	_check_trade(facts, own, before)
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
	if id in [Accounts.RENT, Accounts.BILLS, Accounts.LOAN, Accounts.CLUB]:
		_problem(where, "somebody else is called that on a payday")
	_known_keys(worker, WORKER_KEYS, "worker", where)
	_known(id, _people, where)
	_check_price(worker, where)
	_text(worker, "warning", where)
	_check_late(worker.get("late"), where)
	if worker.has("job") and worker.job not in JOBS:
		_problem(where, "nobody can be hired as " + str(worker.job))
	if not worker.has("says"):
		# Whoever has nothing to say never asks for anything.
		return
	if worker.says is not Dictionary:
		_problem(where, "says must be a group of lines")
		return
	_known_keys(worker.says, SAYS_KEYS, "says", where)
	_check_talk(worker.says.get("ask"), where)
	for key in SAYS_KEYS.slice(1):
		_check_line(worker.says.get(key), where)


func _check_bill(_id: String, bill: Dictionary, where: String) -> void:
	_known_keys(bill, BILL_KEYS, "bill", where)
	_text(bill, "name", where)
	_text(bill, "note", where)
	_check_late(bill.get("late"), where)
	if bill.has("of_sales"):
		_number(bill, "of_sales", where, 0, 0.3)
		return
	_check_price(bill, where)
	_number(bill, "each", where, 0, 1)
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


## What came later: the prices, the savings club, borrowed money, repairs and the branches.
func _check_trade(facts: Dictionary, own: PackContent, before: PackContent) -> void:
	_uses("accounts.trade", "accounts")
	var upgrades := own.upgrades.merged(before.upgrades) if before else own.upgrades
	_check_each(facts.kinds, MOST_KINDS, "kind", _check_kind)
	_known_keys(facts.club, CLUB_KEYS, "club", "club")
	_check_price(facts.club, "club")
	_text(facts.club, "warning", "club")
	_check_late(facts.club.get("late"), "club")
	var members: Variant = facts.club.get("members")
	if members is not Array or members.size() < SavingsClub.SIZE:
		_problem("club", "there must be at least %d members" % SavingsClub.SIZE)
	else:
		for id: Variant in members:
			_known(id, _people, "club")
	_known_keys(facts.lending, LENDING_KEYS, "lending", "lending")
	_check_price(facts.lending, "lending")
	_check_line(facts.lending.get("half"), "lending")
	_check_line(facts.lending.get("no"), "lending")
	if facts.lending.get("people") is Dictionary:
		_check_each(facts.lending.people, MOST_DEBTORS, "debtor", _check_debtor)
	else:
		_problem("lending", "nobody borrows anything")
	_check_each(facts.devices, MOST_DEVICES, "device", _check_device.bind(upgrades))
	_known_keys(facts.branches, BRANCH_KEYS, "branches", "branches")
	_list_of_numbers(facts.branches.get("price"), 2, "price", "branches", 100000)
	_number(facts.branches, "nights", "branches", 6, 1000)


func _check_kind(_id: String, kind: Dictionary, where: String) -> void:
	_known_keys(kind, KIND_KEYS, "kind", where)
	_text(kind, "name", where)
	_text(kind, "note", where)
	if kind.get("cups") is not Array or kind.cups.is_empty():
		_problem(where, "cups must be a list")
		return
	for cup: Variant in kind.cups:
		_uses("cup." + str(cup), where)


func _check_debtor(id: String, person: Dictionary, where: String) -> void:
	_known_keys(person, DEBTOR_KEYS, "debtor", where)
	_known(id, _people, where)
	_number(person, "forgets", where, 0, 1)
	_check_talk(person.get("talk"), where)
	_check_talk(person.get("excuses"), where)
	for key in ["pays", "thanks", "forgiven"]:
		_check_line(person.get(key), where)


func _check_device(id: String, device: Dictionary, where: String, upgrades: Dictionary) -> void:
	_known_keys(device, DEVICE_KEYS, "device", where)
	_known(id, upgrades, where)
	_text(device, "title", where)
	_text(device, "note", where)
	_check_price(device, where)
	_check_talk(device.get("talk"), where)
	_check_line(device.get("mended"), where)
	_check_line(device.get("waits"), where)


func _check_late(late: Variant, where: String) -> void:
	if late is not Dictionary:
		_problem(where, "late must be a group of effects")
		return
	for key: Variant in late:
		if LATE_NUMBERS.has(key):
			_number(late, key, where, LATE_NUMBERS[key][0], LATE_NUMBERS[key][1])
		else:
			_problem(where, "nobody who waits for money can change " + str(key))
