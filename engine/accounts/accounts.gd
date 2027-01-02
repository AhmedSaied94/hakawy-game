class_name Accounts
extends RefCounted
## The books of the café. They start with a payday and get a chapter more from time to time, as
## the player gets on: see "accounts" in [PackContent].
##
## A week is six evenings that went well. Whoever loses a night pays nobody for it.

## Answers to the landlord, in the order they are offered.
enum Answer { ALL, HALF, DRAWER }

const WEEK := 6
const WAGES := "wages"
const RENT := "rent"
const BILLS := "bills"
const STOCK := "stock"
const LOAN := "loan"
const PRICES := "prices"
const CREW := "crew"
const CLUB := "club"
const LENDING := "lending"
const TAXES := "taxes"
const REPAIRS := "repairs"
const BRANCHES := "branches"
## The chapters this engine knows, and those that need not wait for a new week.
const CHAPTERS: PackedStringArray = [WAGES, RENT, BILLS, STOCK, PRICES, CREW, CLUB, LENDING, TAXES, REPAIRS, BRANCHES]
const AT_ONCE: PackedStringArray = [PRICES, CLUB, LENDING, REPAIRS, BRANCHES]
## The kinds of [EveningCard] that come from here.
const CHAPTER := "chapter"
const LANDLORD := "landlord"
const ADVANCE := "advance"
const RAISE := "raise"
const REPAIR := "repair"
const BORROW := "borrow"
const CARDS: PackedStringArray = [CHAPTER, LANDLORD, ADVANCE, RAISE, REPAIR, BORROW]
## Evenings between two new chapters, for whoever won many nights before there were books.
const REST := 2
## And between two people who want something.
const WISHES_REST := 3
## The landlord waits this long for his money, and adds something to it.
const LANDLORD_WAITS := 2
const RENT_GROWS := 1.15
const BILLS_GROW := 1.1
## After this many rents in time the next one costs half.
const TIMES_FOR_GIFT := 3
## What the landlord takes out of the drawer every evening when he was asked to.
const HIS_PART := 0.3
## The most that everybody who was not paid can do together: the speed of the waiter, and parts of the rest.
const SLOWEST := -0.3
const WORST: Dictionary[String, Array] = {"patience": [0.75, 1.0], "tips": [0.5, 1.0], "brewing": [0.96, 1.35]}
## Borrowed money is paid back on the second payday after it.
const LOAN_WEEKS := 2

## Chapters the player has read about, with a 1 if they count already and a 0 until the next week.
var chapters: Dictionary[String, int] = {}
var last_chapter := -REST
## The number of this week, its evenings so far, and the nights that were won when it began: what
## everything costs this week depends on them.
var week := 1
var days := 0
var started := 0
var book := WeekBook.new()
## What electricity, water and gas cost so far this week.
var meters: Dictionary[String, int] = {}
## The envelope for the rent, and whether something goes into it every evening.
var saved := 0
var saves := false
var on_time := 0
## Who waits for money from an older week: a worker, the rent, the bills or the lender.
var late: Dictionary[String, int] = {}
## The evening on which the landlord comes for his money, or -1.
var visit := -1
var from_drawer := false
var loan := 0
var loan_week := 0
## Goods to what is on the shelves.
var stock: Dictionary[String, int] = {}
## Drinks in an ordinary night.
var orders := StockRoom.FIRST_ORDERS
## Zika buys what is missing before every night.
var buys := false
var prices := PriceList.new()
var crew := Crew.new()
var club := SavingsClub.new()
var debts := DebtBook.new()
var repairs := Repairs.new()
var branches := Branches.new()
## Whoever closes the game and opens it again meets the same people: what happens on an evening
## depends on this number.
var dice := 0
## The evening on which somebody last wanted something.
var last_wish := -WISHES_REST


func is_open() -> bool:
	return chapters.has(WAGES)


## Is this chapter part of the present week?
func counts(chapter: String) -> bool:
	return chapters.get(chapter, 0) > 0


func is_payday() -> bool:
	return counts(WAGES) and days >= WEEK


func nights_to_payday() -> int:
	return maxi(0, WEEK - days)


func wage(id: String, worker: Dictionary) -> int:
	return crew.with_raises(id, Street.price_of(worker, started))


## What a worker has earned this week so far.
func earned(id: String, worker: Dictionary) -> int:
	return wage(id, worker) * crew.nights_of(id, worker, days)


## Everybody who gets a wage: id to what the packs say about them.
func workers(facts: Dictionary, upgrades: Dictionary) -> Dictionary:
	return Crew.of_cafe(facts.get("workers", {}), upgrades, counts(CREW))


func has_gift() -> bool:
	return on_time >= TIMES_FOR_GIFT


func rent(facts: Dictionary) -> int:
	if not counts(RENT):
		return 0
	var price := Street.price_of(facts.rent, started)
	return ceili(price / 2.0) if has_gift() else price


## An evening is over. [param lines] is what it brought: see [method Progress.settle]. Returns the
## lines of what goes out of the drawer, or into it, at once. [param money] is what the player has by
## now, and [param evenings] how many there were with this one.
func end_evening(setup: ShiftSetup, result: ShiftResult, lines: Array, money: int, evenings := 0) -> Array:
	if not is_open():
		return []
	_write_down(lines, result)
	var out := []
	if setup.pantry:
		stock = setup.pantry.left.duplicate()
		orders = lerpf(orders, maxf(result.served, 1.0), 0.5)
		# The neighbour does not ask for more than there is in the drawer.
		var owed := mini(setup.pantry.owed, money)
		if owed:
			out.append(["خامات على السريع", -owed])
			book.add(WeekBook.STOCK, -owed)
	out.append_array(_take_back(setup.content, evenings))
	if result.is_won:
		days += 1
		crew.count_night(setup.content.accounts.get("workers", {}), setup)
		out.append_array(_bring_in(setup.content))
		if counts(BILLS):
			_run_meters(setup, result, lines)
		var earned := WeekBook.total(lines)
		out.append_array(_pay_landlord(mini(roundi(earned * HIS_PART), money + WeekBook.total(out))))
		out.append_array(_fill_envelope(setup.content.accounts, money + WeekBook.total(out)))
	return out


## Puts money into the envelope for the rent, or takes some back. Returns how much really moved.
func save_up(amount: int, facts: Dictionary) -> int:
	var moved := clampi(amount, -saved, maxi(0, rent(facts) - saved))
	saved += moved
	return moved


## What the player feels of everything that is not paid yet: one effect as in [ShiftSetup]. However
## many wait for their money, the night can still be won.
func trouble(facts: Dictionary) -> Dictionary:
	var sum := {"speed": 0.0, "patience": 1.0, "tips": 1.0, "brewing": 1.0}
	var effects := _troubles(facts)
	if counts(CREW):
		effects.append(crew.effect())
	for effect in effects:
		sum.speed = maxf(SLOWEST, sum.speed + effect.get("speed", 0.0))
		for part: String in WORST:
			sum[part] = clampf(sum[part] * effect.get(part, 1.0), WORST[part][0], WORST[part][1])
	return sum


## The landlord at the door, a new chapter, or somebody who wants something. Or null.
func next_card(content: PackContent, nights_won: int, evenings: int, upgrades := {}) -> EveningCard:
	var facts := content.accounts
	if facts.is_empty():
		return null
	if visit >= 0 and evenings >= visit and late.has(RENT):
		return AccountCards.landlord(late[RENT], HIS_PART, facts.rent.visit)
	var card := _next_chapter(facts, nights_won, evenings)
	return card if card else _next_wish(content, evenings, upgrades)


func _next_chapter(facts: Dictionary, nights_won: int, evenings: int) -> EveningCard:
	last_chapter = mini(last_chapter, evenings)
	if evenings - last_chapter < REST:
		return null
	for id in CHAPTERS:
		if not chapters.has(id):
			return AccountCards.chapter(id, facts) if nights_won >= int(facts.chapters[id].after) else null
	return null


## One of the people who work here or sit at the tables, or something that broke.
func _next_wish(content: PackContent, evenings: int, upgrades: Dictionary) -> EveningCard:
	var facts := content.accounts
	last_wish = mini(last_wish, evenings)
	if evenings - last_wish < WISHES_REST:
		return null
	var luck := Luck.from_seed(hash([dice, evenings]))
	if counts(CREW):
		var wages := {}
		var here := workers(facts, upgrades)
		for id: String in here:
			# Whoever still waits for older wages asks for nothing else.
			if here[id].has("says") and not late.has(id):
				wages[id] = wage(id, here[id])
		var wish := crew.wish_for_advance(wages, days, evenings, luck)
		if wish:
			return AccountCards.advance(wish.who, wish.amount, content)
		var who := crew.wish_for_raise(wages, days, evenings, luck)
		if who:
			return AccountCards.raise(who, wages[who], content)
	if counts(REPAIRS):
		var id := repairs.next(facts.devices, upgrades, evenings, luck)
		if id:
			return AccountCards.repair(id, Street.price_of(facts.devices[id], started), facts)
	if counts(LENDING):
		var wish := debts.wish(facts.lending.people, Street.price_of(facts.lending, started), evenings, luck)
		if wish:
			return AccountCards.borrow(wish, content)
	return null


## The player has read a card, or answered it. Returns what it costs, as money and fame.
func close_card(card: EveningCard, choice: int, facts: Dictionary, nights_won: int, evenings: int) -> Dictionary:
	var id := card.about_what()
	if card.is_chapter():
		if not chapters.has(id):
			last_chapter = evenings
			_open_chapter(id, facts, nights_won)
		return {}
	var answer: Dictionary = card.choices[choice]
	if card.kind() == LANDLORD:
		return _answer_landlord(answer, choice, evenings)
	last_wish = evenings
	_answer_wish(card.kind(), id, answer, evenings)
	return answer


func _answer_landlord(answer: Dictionary, choice: int, evenings: int) -> Dictionary:
	if not late.has(RENT):
		return {}
	visit = -1
	var paid := -int(answer.get("money", 0))
	_lower(RENT, paid)
	book.add(WeekBook.RENT, -paid)
	if choice == Answer.HALF:
		visit = evenings + LANDLORD_WAITS
	from_drawer = choice == Answer.DRAWER
	return answer


func _answer_wish(kind: String, id: String, answer: Dictionary, evenings: int) -> void:
	var paid := -int(answer.get("money", 0))
	match kind:
		ADVANCE:
			crew.last_advance = evenings
			crew.give_advance(id, paid, answer.mood)
			book.add(WeekBook.WAGES, -paid)
		RAISE:
			crew.last_raise = evenings
			if answer.has("raise"):
				crew.give_raise(id)
			else:
				crew.cheer(id, answer.mood)
			book.add(WeekBook.WAGES, -paid)
		REPAIR:
			repairs.last = evenings
			if not answer.has("is_mended"):
				repairs.broken[id] = 1
			book.add(WeekBook.REPAIRS, -paid)
		BORROW:
			debts.last = evenings
			if paid:
				debts.lend(id, paid, evenings + int(answer.nights))


func start_week(nights_won: int) -> void:
	week += 1
	days = 0
	crew.nights.clear()
	started = nights_won
	book = WeekBook.new()
	meters.clear()
	for id in chapters:
		chapters[id] = 1


func to_json() -> Dictionary:
	return {"chapters": chapters, "last_chapter": last_chapter, "week": week, "days": days, "started": started, "book": book.sums,
		"meters": meters, "saved": saved, "saves": saves, "on_time": on_time, "late": late, "visit": visit, "from_drawer": from_drawer,
		"loan": loan, "loan_week": loan_week, "stock": stock, "orders": orders, "buys": buys,
		"prices": prices.to_json(), "crew": crew.to_json(), "club": club.to_json(), "debts": debts.to_json(), "repairs": repairs.to_json(),
		"branches": branches.to_json(), "dice": dice, "last_wish": last_wish}


## Takes what was saved, and the beginning for everything that is missing or makes no sense.
static func from_json(data: Variant) -> Accounts:
	var accounts := Accounts.new()
	if data is not Dictionary:
		return accounts
	for key: String in ["last_chapter", "last_wish", "visit"]:
		accounts.set(key, SavedNumbers.one(data, key, accounts.get(key), -WISHES_REST))
	for key: String in ["week", "days", "started", "saved", "on_time", "loan", "loan_week", "dice"]:
		accounts.set(key, SavedNumbers.one(data, key, accounts.get(key)))
	for key: String in ["saves", "from_drawer", "buys"]:
		accounts.set(key, data.get(key) is bool and data[key])
	if data.get("orders") is float:
		accounts.orders = clampf(data.orders, 1.0, 1000.0)
	SavedNumbers.take(data.get("chapters"), accounts.chapters)
	SavedNumbers.take(data.get("meters"), accounts.meters)
	SavedNumbers.take(data.get("late"), accounts.late, 1)
	SavedNumbers.take(data.get("stock"), accounts.stock)
	SavedNumbers.take(data.get("book"), accounts.book.sums, -SavedNumbers.LARGEST)
	for key: String in ["prices", "crew", "club", "debts", "repairs", "branches"]:
		accounts.get(key).read(SavedNumbers.part(data, key))
	return accounts


func _troubles(facts: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for id: String in facts.get("workers", {}):
		if late.has(id):
			found.append(facts.workers[id].late)
	if late.has(BILLS):
		for bill: Dictionary in facts.bills.values():
			found.append(bill.late)
	if club.debt:
		found.append(facts.club.late)
	return found


## Nobody waits for more than is owed.
func _lower(id: String, by: int) -> void:
	late[id] = late.get(id, 0) - by
	if late[id] <= 0:
		late.erase(id)


func _open_chapter(id: String, facts: Dictionary, nights_won: int) -> void:
	# The very first one begins the first week.
	if id == WAGES:
		started = nights_won
		dice = randi()
	chapters[id] = int(days == 0 or id in AT_ONCE)
	if id == STOCK:
		for good: String in facts.goods:
			stock[good] = StockRoom.ROOM


func _write_down(lines: Array, result: ShiftResult) -> void:
	for line: Array in lines:
		var what: String = line[2]
		if what == WeekBook.SALES and result.money > 0:
			var tips := roundi(float(line[1]) * result.tips / result.money)
			book.add(WeekBook.TIPS, tips)
			book.add(what, line[1] - tips)
		else:
			book.add(what, line[1])


## Every thing that was bought for the café, and every drink, makes the bills a little higher.
func _run_meters(setup: ShiftSetup, result: ShiftResult, lines: Array) -> void:
	var bills: Dictionary = setup.content.accounts.bills
	for id: String in bills:
		var bill: Dictionary = bills[id]
		if bill.has("of_sales"):
			if counts(TAXES):
				meters[id] = meters.get(id, 0) + roundi(_sold(lines) * bill.of_sales)
			continue
		var used := result.served
		if bill.has("from"):
			used = bill["from"].reduce(func(sum: int, look: String) -> int: return sum + setup.looks.get(look, 0), 0)
		var base: float = bill.price + bill.each_night * started
		meters[id] = meters.get(id, 0) + roundi(base * (1.0 + bill.each * used))


func _sold(lines: Array) -> int:
	return WeekBook.total(lines.filter(func(line: Array) -> bool: return line[2] == WeekBook.SALES))


## Who brought back what they had borrowed.
func _take_back(content: PackContent, evenings: int) -> Array:
	if debts.debts.is_empty():
		return []
	var luck := Luck.from_seed(hash([dice, evenings, LENDING]))
	return debts.come_back(content.accounts.lending.people, evenings, luck).map(func(debt: DebtBook.Debt) -> Array:
		return ["سلفة رجعت من %s" % content.people.get(debt.who, {}).get("name", "زبون قديم"), debt.amount])


func _bring_in(content: PackContent) -> Array:
	var sum := branches.total(content) if counts(BRANCHES) else 0
	book.add(WeekBook.BRANCHES, sum)
	return [["إيراد الفروع", sum]] if sum else []


func _pay_landlord(part: int) -> Array:
	if not from_drawer or not late.has(RENT):
		from_drawer = false
		return []
	var paid := clampi(part, 0, late[RENT])
	_lower(RENT, paid)
	book.add(WeekBook.RENT, -paid)
	return [["الحاج عوض خد من الدرج", -paid]] if paid else []


func _fill_envelope(facts: Dictionary, money: int) -> Array:
	if not saves:
		return []
	var moved := save_up(clampi(ceili(float(rent(facts)) / WEEK), 0, maxi(0, money)), facts)
	return [["في ظرف الإيجار", -moved]] if moved else []
