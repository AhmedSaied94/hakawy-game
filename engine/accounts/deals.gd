class_name Deals
## What the player decides in the ledger between two nights, and what it does to the money and the fame.
## [param progress] is always the autoload Progress, or one like it.


## How a talk about borrowed money went.
class Answer:
	## [who, words]
	var reply: Array = []
	## What came back. Nothing if there was only an excuse.
	var money := 0


static func set_price(progress: Node, kind: String, level: int) -> void:
	progress.accounts.prices.levels[kind] = clampi(level, 0, PriceList.LEVELS.size() - 1)
	progress.earn({}, WeekBook.NOWHERE)


## What is paid a week into a savings club: the three sums to choose from.
static func sums_for_club(accounts: Accounts, facts: Dictionary) -> Array[int]:
	return SavingsClub.sums(Street.price_of(facts.club, accounts.started))


static func begin_club(progress: Node, content: PackContent, sum: int, turn: SavingsClub.Turn) -> bool:
	var accounts: Accounts = progress.accounts
	if accounts.club.is_running() or not accounts.club.can_begin(turn) or not accounts.counts(Accounts.CLUB):
		return false
	var others: Array = accounts.workers(content.accounts, progress.upgrades).keys() + Array(content.accounts.club.members)
	accounts.club.begin(sum, turn, others, Luck.from_seed(hash([accounts.dice, accounts.week, Accounts.CLUB])))
	progress.earn({}, WeekBook.NOWHERE)
	return true


## Asks somebody for the money they borrowed, or null if they were asked tonight already.
static func ask_back(progress: Node, content: PackContent, who: String, word: DebtBook.Word) -> Answer:
	var accounts: Accounts = progress.accounts
	var evenings: int = progress.street.evenings
	var debt := accounts.debts.of(who)
	if debt == null or not accounts.debts.can_ask(debt, evenings):
		return null
	var people: Dictionary = content.accounts.lending.people
	if not people.has(who):
		return null
	var luck := Luck.from_seed(hash([accounts.dice, evenings, who]))
	var answer := Answer.new()
	var excuses: Array = people[who].excuses
	answer.reply = excuses[debt.excuses % excuses.size()]
	if accounts.debts.ask(debt, word, people, evenings, luck):
		answer.reply = people[who].pays
		answer.money = debt.amount
	progress.earn({"money": answer.money, "fame": DebtBook.FAME_FOR_FIRM if word == DebtBook.Word.FIRM else 0}, WeekBook.NOWHERE)
	return answer


## Lets somebody keep the money. Returns what they say, or nothing if they are not around any more.
static func forgive(progress: Node, content: PackContent, who: String) -> Array:
	var accounts: Accounts = progress.accounts
	var debt := accounts.debts.of(who)
	if debt == null:
		return []
	accounts.debts.forgive(debt)
	progress.earn({"fame": DebtBook.FAME_FOR_FORGIVING}, WeekBook.NOWHERE)
	return content.accounts.lending.people.get(who, {}).get("forgiven", [])


static func price_to_mend(accounts: Accounts, id: String, facts: Dictionary) -> int:
	return Street.price_of(facts.devices[id], accounts.started)


static func mend(progress: Node, content: PackContent, id: String) -> bool:
	var price := price_to_mend(progress.accounts, id, content.accounts)
	if not progress.accounts.repairs.broken.has(id) or price > progress.money:
		return false
	progress.accounts.repairs.broken.erase(id)
	progress.earn({"money": -price}, WeekBook.REPAIRS)
	return true


static func open_branch(progress: Node, content: PackContent, place: String) -> bool:
	var price := Branches.price(place, content)
	var open: Dictionary[String, int] = progress.accounts.branches.open
	if open.has(place) or price > progress.money or place not in Branches.possible(content, progress.stars):
		return false
	open[place] = 1
	progress.earn({"money": -price}, WeekBook.NEW_BRANCHES)
	return true
