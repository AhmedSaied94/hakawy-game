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
## The chapters this engine knows, and the kinds of [EveningCard] that come from here.
const CHAPTERS: PackedStringArray = [WAGES, RENT, BILLS, STOCK]
const CHAPTER := "chapter"
const LANDLORD := "landlord"
## Evenings between two new chapters, for whoever won many nights before there were books.
const REST := 2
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
const WORST: Dictionary[String, Array] = {"patience": [0.75, 1.0], "tips": [0.5, 1.0], "brewing": [1.0, 1.35]}
## Borrowed money is paid back on the second payday after it.
const LOAN_WEEKS := 2
## No sum in a saved game is larger than this.
const LARGEST := 1 << 40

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


func is_open() -> bool:
	return chapters.has(WAGES)


## Is this chapter part of the present week?
func counts(chapter: String) -> bool:
	return chapters.get(chapter, 0) > 0


func is_payday() -> bool:
	return counts(WAGES) and days >= WEEK


func nights_to_payday() -> int:
	return maxi(0, WEEK - days)


func wage(worker: Dictionary) -> int:
	return Street.price_of(worker, started)


func has_gift() -> bool:
	return on_time >= TIMES_FOR_GIFT


func rent(facts: Dictionary) -> int:
	if not counts(RENT):
		return 0
	var price := Street.price_of(facts.rent, started)
	return ceili(price / 2.0) if has_gift() else price


## An evening is over. [param lines] is what it brought: see [method Progress.settle]. Returns the
## lines of what goes out of the drawer at once. [param money] is what the player has by now.
func end_evening(setup: ShiftSetup, result: ShiftResult, lines: Array, money: int) -> Array:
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
	if result.is_won:
		days += 1
		if counts(BILLS):
			_run_meters(setup, result)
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
	for effect in _troubles(facts):
		sum.speed = maxf(SLOWEST, sum.speed + effect.get("speed", 0.0))
		for part: String in WORST:
			sum[part] = clampf(sum[part] * effect.get(part, 1.0), WORST[part][0], WORST[part][1])
	return sum


## A new chapter, or the landlord at the door, or null.
func next_card(facts: Dictionary, nights_won: int, evenings: int) -> EveningCard:
	if facts.is_empty():
		return null
	if visit >= 0 and evenings >= visit and late.has(RENT):
		return _landlord_card(facts.rent.visit)
	last_chapter = mini(last_chapter, evenings)
	if evenings - last_chapter < REST:
		return null
	for id in CHAPTERS:
		var chapter: Dictionary = facts.chapters[id]
		if not chapters.has(id):
			return _chapter_card(id, chapter) if nights_won >= int(chapter.after) else null
	return null


## The player has read a card, or answered it. Returns what it costs, as money and fame.
func close_card(card: EveningCard, choice: int, facts: Dictionary, nights_won: int, evenings: int) -> Dictionary:
	var id := card.about_what()
	if card.is_chapter():
		if not chapters.has(id):
			last_chapter = evenings
			_open_chapter(id, facts, nights_won)
		return {}
	if not late.has(RENT):
		return {}
	visit = -1
	var paid := -int(card.choices[choice].get("money", 0))
	_lower(RENT, paid)
	book.add(WeekBook.RENT, -paid)
	if choice == Answer.HALF:
		visit = evenings + LANDLORD_WAITS
	from_drawer = choice == Answer.DRAWER
	return card.choices[choice]


func start_week(nights_won: int) -> void:
	week += 1
	days = 0
	started = nights_won
	book = WeekBook.new()
	meters.clear()
	for id in chapters:
		chapters[id] = 1


func to_json() -> Dictionary:
	return {"chapters": chapters, "last_chapter": last_chapter, "week": week, "days": days, "started": started, "book": book.sums,
		"meters": meters, "saved": saved, "saves": saves, "on_time": on_time, "late": late, "visit": visit, "from_drawer": from_drawer,
		"loan": loan, "loan_week": loan_week, "stock": stock, "orders": orders, "buys": buys}


## Takes what was saved, and the beginning for everything that is missing or makes no sense.
static func from_json(data: Variant) -> Accounts:
	var accounts := Accounts.new()
	if data is not Dictionary:
		return accounts
	for key: String in ["last_chapter", "week", "days", "started", "saved", "on_time", "visit", "loan", "loan_week"]:
		if data.get(key) is float:
			accounts.set(key, maxi(-REST, int(data[key])))
	for key: String in ["week", "days", "started", "saved", "on_time", "loan", "loan_week"]:
		accounts.set(key, maxi(0, accounts.get(key)))
	for key: String in ["saves", "from_drawer", "buys"]:
		accounts.set(key, data.get(key) is bool and data[key])
	if data.get("orders") is float:
		accounts.orders = clampf(data.orders, 1.0, 1000.0)
	_take(data.get("chapters"), accounts.chapters, 0)
	_take(data.get("meters"), accounts.meters, 0)
	_take(data.get("late"), accounts.late, 1)
	_take(data.get("stock"), accounts.stock, 0)
	_take(data.get("book"), accounts.book.sums, -LARGEST)
	return accounts


func _troubles(facts: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for id: String in facts.get("workers", {}):
		if late.has(id):
			found.append(facts.workers[id].late)
	if late.has(BILLS):
		for bill: Dictionary in facts.bills.values():
			found.append(bill.late)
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
	chapters[id] = int(days == 0)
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
func _run_meters(setup: ShiftSetup, result: ShiftResult) -> void:
	var bills: Dictionary = setup.content.accounts.bills
	for id: String in bills:
		var bill: Dictionary = bills[id]
		var used := result.served
		if bill.has("from"):
			used = bill["from"].reduce(func(sum: int, look: String) -> int: return sum + setup.looks.get(look, 0), 0)
		var base: float = bill.price + bill.each_night * started
		meters[id] = meters.get(id, 0) + roundi(base * (1.0 + bill.each * used))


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


func _chapter_card(id: String, chapter: Dictionary) -> EveningCard:
	var card := EveningCard.new()
	card.key = Street.BETWEEN.join([CHAPTER, id])
	card.title = chapter.title
	card.talk = chapter.talk
	card.told = chapter.how
	return card


func _landlord_card(words: Dictionary) -> EveningCard:
	var all: int = late[RENT]
	var half := ceili(all / 2.0)
	var card := EveningCard.new()
	card.key = Street.BETWEEN.join([LANDLORD, RENT])
	card.title = words.title
	card.talk = words.talk
	card.question = words.question
	card.choices = [
		{"text": "خد الـ %d ج كلهم" % all, "note": "ونبقى خالصين", "reply": words.all, "money": -all},
		{"text": "نص دلوقتي، %d ج" % half, "note": "والباقي بعد ليلتين", "reply": words.half, "money": -half},
		{"text": "مفيش يا حاج. خد من الدرج", "note": "%d%% من كل ليلة لحد ما نخلص" % roundi(HIS_PART * 100), "reply": words.drawer, "fame": -3},
	]
	return card


static func _take(from: Variant, to: Dictionary[String, int], least: int) -> void:
	for id: String in (from if from is Dictionary else {}):
		if from[id] is float and from[id] >= least and from[id] < LARGEST:
			to[id] = int(from[id])
