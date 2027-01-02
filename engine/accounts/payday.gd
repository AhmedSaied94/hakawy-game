class_name Payday
## The evening when everybody gets what is theirs, and the week is closed.

## Fame for whatever was not paid, and for a rent that came in time.
const FAME_FOR_WORKER := -2
const FAME_FOR_RENT := -4
const FAME_FOR_BILLS := -1
const FAME_FOR_LOAN := -3
const FAME_IN_TIME := 2
## The part of what came in that is left at the end of a very good week, and before the shop at the
## end of one that was lost.
const BEST := 0.25
const LOST := 0.15
## The line of the ledger for each of them. Everybody else gets a wage.
const WHAT: Dictionary[String, String] = {Accounts.RENT: WeekBook.RENT, Accounts.BILLS: WeekBook.BILLS, Accounts.LOAN: WeekBook.NOWHERE,
	Accounts.CLUB: WeekBook.NOWHERE}


## One line of the sheet.
class Due:
	## A worker of the packs, or a chapter of [Accounts], or the loan.
	var id := ""
	var name := ""
	var note := ""
	var amount := 0
	## What happens if it is not paid.
	var warning := ""
	## Its line in the ledger.
	var what := WeekBook.NOWHERE


## How the week went, for the page that is shown after it.
class Statement:
	var week := 0
	var book: WeekBook
	## The best, a good, a close or a lost week: a key of "words" in the packs.
	var verdict := ""
	## What the landlord, or the waiter, has to say: the name of a recording.
	var voice := ""
	## How the savings club went on, or nothing.
	var news := ""


## Who wants money today. Whatever costs nothing is left out. [param upgrades] says who was hired.
static func dues(accounts: Accounts, content: PackContent, upgrades := {}) -> Array[Due]:
	var facts := content.accounts
	var found: Array[Due] = []
	var workers := accounts.workers(facts, upgrades)
	for id: String in workers:
		found.append(_due_of_worker(id, workers[id], accounts, content))
	found.append(_due_of_rent(accounts, facts))
	found.append(_due_of_bills(accounts, facts))
	if accounts.loan and accounts.week >= accounts.loan_week:
		var due := _due(Accounts.LOAN, "سلفة %s" % content.people[facts.loan.who].name, accounts.loan, facts.loan.warning)
		due.note = "من غير فايدة"
		found.append(due)
	if accounts.club.is_running():
		found.append(_due_of_club(accounts.club, facts.club))
	# The landlord comes even if everything is in the envelope already.
	return found.filter(func(due: Due) -> bool: return due.amount > 0 or (due.id == Accounts.RENT and accounts.saved > 0))


static func total(list: Array[Due]) -> int:
	return list.reduce(func(sum: int, due: Due) -> int: return sum + due.amount, 0)


## The most the owner of the café lends. Nothing, while she still waits for the last time.
static func most_to_lend(accounts: Accounts, facts: Dictionary) -> int:
	return 0 if accounts.loan else Street.price_of(facts.loan, accounts.started)


static func borrow(progress: Node, amount: int) -> void:
	var accounts: Accounts = progress.accounts
	accounts.loan = amount
	accounts.loan_week = accounts.week + Accounts.LOAN_WEEKS
	progress.earn({"money": amount}, WeekBook.NOWHERE)


## Pays whoever is in [param paid] and lets the others wait. The next week begins.
static func close(progress: Node, content: PackContent, paid: PackedStringArray) -> Statement:
	var accounts: Accounts = progress.accounts
	var statement := Statement.new()
	statement.week = accounts.week
	statement.voice = "paid"
	var money := 0
	var fame := 0
	var list := dues(accounts, content, progress.upgrades)
	_close_crew(progress, content, list, paid)
	for due in list:
		if paid.has(due.id) or due.amount == 0:
			money -= due.amount
			accounts.book.add(due.what, -due.amount)
			fame += _settle(accounts, due, statement)
		else:
			fame += _postpone(accounts, due, statement, progress.street.evenings)
	if accounts.club.is_running():
		var club := accounts.club.close_week(paid.has(Accounts.CLUB))
		statement.news = _news_of(club, accounts.club, content)
		money += club.money
		fame += club.fame
	statement.book = accounts.book
	statement.verdict = verdict_of(accounts.book)
	accounts.start_week(progress.stars.size())
	progress.earn({"money": money, "fame": fame}, WeekBook.NOWHERE)
	return statement


## What is bought in the shop stays in the café. Only a week that hardly pays for itself is lost.
static func verdict_of(book: WeekBook) -> String:
	var profit := book.profit()
	var income := WeekBook.total(book.came_in())
	if profit - book.sums.get(WeekBook.SHOP, 0) < income * LOST:
		return "loss"
	if profit < 0:
		return "edge"
	return "good" if profit <= income * BEST else "best"


## Moves money from the drawer into the envelope for the rent, or back if it is less than nothing.
static func save_up(progress: Node, amount: int, facts: Dictionary) -> void:
	var moved: int = progress.accounts.save_up(mini(amount, progress.money), facts)
	if moved:
		progress.earn({"money": -moved}, WeekBook.NOWHERE)


## Pays an old debt between two paydays. Returns false if there is not enough money.
static func pay_late(progress: Node, id: String) -> bool:
	var accounts: Accounts = progress.accounts
	var amount: int = accounts.late.get(id, 0)
	if amount == 0 or amount > progress.money:
		return false
	accounts.late.erase(id)
	if id == Accounts.RENT:
		accounts.visit = -1
		accounts.from_drawer = false
	progress.earn({"money": -amount}, _what(id))
	return true


static func _what(id: String) -> String:
	return WHAT.get(id, WeekBook.WAGES)


static func _due(id: String, name: String, amount: int, warning: String) -> Due:
	var due := Due.new()
	due.id = id
	due.name = name
	due.amount = amount
	due.warning = warning
	due.what = _what(id)
	return due


static func _due_of_worker(id: String, worker: Dictionary, accounts: Accounts, content: PackContent) -> Due:
	var nights := accounts.crew.nights_of(id, worker, accounts.days)
	var due := _due(id, content.people[id].name, _owed(id, worker, accounts), worker.warning)
	due.note = "مفيش ليالي الأسبوع ده"
	if nights:
		due.note = "%s × %d" % [ArabicCount.of(nights, "ليلة", "ليلتين", "ليالي"), accounts.wage(id, worker)]
	var advance: int = mini(due.amount, accounts.crew.advances.get(id, 0))
	due.amount -= advance
	_with_late(due, accounts)
	if advance:
		due.note += "، ناقص سلفة %d" % advance
	return due


## What a worker should get, before anything is taken off.
static func _owed(id: String, worker: Dictionary, accounts: Accounts) -> int:
	return accounts.earned(id, worker) + accounts.late.get(id, 0)


## Their mood, and what is left of their advances. Whoever had everything before is paid too.
static func _close_crew(progress: Node, content: PackContent, list: Array[Due], paid: PackedStringArray) -> void:
	var accounts: Accounts = progress.accounts
	if not accounts.counts(Accounts.CREW):
		return
	var workers := accounts.workers(content.accounts, progress.upgrades)
	for id: String in workers:
		var is_waiting := list.any(func(due: Due) -> bool: return due.id == id and not paid.has(id))
		accounts.crew.close_week(id, _owed(id, workers[id], accounts), not is_waiting)
		if not is_waiting:
			# An advance can be as large as everything that was owed: then there is no line for it.
			accounts.late.erase(id)


static func _due_of_club(club: SavingsClub, words: Dictionary) -> Due:
	var due := _due(Accounts.CLUB, "قسط الجمعية", club.due(), words.warning)
	due.note = "أسبوع %d من %d" % [mini(club.week + 1, club.members.size()), club.members.size()]
	if club.debt:
		due.note += "، ومتأخر %d" % club.debt
	return due


static func _news_of(news: SavingsClub.News, club: SavingsClub, content: PackContent) -> String:
	var parts: PackedStringArray = []
	if news.who == SavingsClub.ME:
		parts.append("الجمعية: دورك، وقبضت %d ج!" % news.money)
	elif news.who:
		parts.append("الجمعية الأسبوع ده من نصيب %s." % content.people.get(news.who, {}).get("name", "حد من الجيران"))
		if club.weeks_to_pot() >= 0:
			parts.append("دورك بعد %s." % ArabicCount.of(club.weeks_to_pot() + 1, "أسبوع", "أسبوعين", "أسابيع"))
	if news.is_over:
		parts.append("الجمعية خلصت على خير، والسمعة زادت." if news.fame > 0 else "الجمعية خلصت.")
	return " ".join(parts)


static func _due_of_rent(accounts: Accounts, facts: Dictionary) -> Due:
	var rent := accounts.rent(facts)
	var old: int = accounts.late.get(Accounts.RENT, 0)
	var due := _due(Accounts.RENT, WeekBook.NAMES[WeekBook.RENT], rent - accounts.saved + old, facts.rent.warning)
	due.note = "نص التمن، هدية الحاج" if accounts.has_gift() else facts.rent.note
	if accounts.saved:
		due.note = "في الظرف %d من %d" % [accounts.saved, rent]
	return _with_late(due, accounts)


static func _due_of_bills(accounts: Accounts, facts: Dictionary) -> Due:
	var sum: int = accounts.meters.values().reduce(func(all: int, used: int) -> int: return all + used, 0)
	var due := _due(Accounts.BILLS, WeekBook.NAMES[WeekBook.BILLS], sum + accounts.late.get(Accounts.BILLS, 0), facts.chapters.bills.warning)
	var with_taxes := accounts.counts(Accounts.TAXES)
	var known: Array = facts.bills.values().filter(func(bill: Dictionary) -> bool: return with_taxes or not bill.has("of_sales"))
	due.note = "، ".join(known.map(func(bill: Dictionary) -> String: return bill.name))
	return _with_late(due, accounts)


static func _with_late(due: Due, accounts: Accounts) -> Due:
	if accounts.late.has(due.id):
		due.note += "، ومتأخر %d" % accounts.late[due.id]
	return due


## Returns the fame it brings.
static func _settle(accounts: Accounts, due: Due, statement: Statement) -> int:
	var was_late := accounts.late.erase(due.id)
	if due.id == Accounts.LOAN:
		accounts.loan = 0
	if due.id != Accounts.RENT:
		return 0
	# What was in the envelope goes to the landlord too.
	accounts.book.add(WeekBook.RENT, -accounts.saved)
	accounts.saved = 0
	accounts.visit = -1
	accounts.from_drawer = false
	statement.voice = "gift" if accounts.has_gift() else "rent"
	accounts.on_time = 0 if was_late or accounts.has_gift() else accounts.on_time + 1
	return 0 if was_late else FAME_IN_TIME


static func _postpone(accounts: Accounts, due: Due, statement: Statement, evenings: int) -> int:
	match due.id:
		Accounts.LOAN:
			return FAME_FOR_LOAN
		Accounts.CLUB:
			# The club has its own book.
			return 0
		Accounts.BILLS:
			accounts.late[due.id] = ceili(due.amount * Accounts.BILLS_GROW)
			return FAME_FOR_BILLS
		Accounts.RENT:
			# The envelope goes to the landlord as a part of it.
			accounts.book.add(WeekBook.RENT, -accounts.saved)
			accounts.saved = 0
			accounts.late[due.id] = ceili(due.amount * Accounts.RENT_GROWS)
			accounts.on_time = 0
			accounts.visit = evenings + Accounts.LANDLORD_WAITS
			statement.voice = "no_rent"
			return FAME_FOR_RENT
	accounts.late[due.id] = due.amount
	return FAME_FOR_WORKER
