class_name BookKeeper
## Keeps the books for the [AutoPlayer], as a careful person would. [param round] makes some of them
## a little different: some never think of the envelope.

## A branch is opened when there is this much more money than it costs.
const TO_SPARE := 1.3


## Reads the next card, answers whoever wants something, looks after everything in the ledger, and
## pays on payday. Returns how the week went, if it is over now, or null.
static func keep_books(progress: Node, content: PackContent, round: int) -> Payday.Statement:
	var accounts: Accounts = progress.accounts
	accounts.saves = round % 2 == 0
	accounts.buys = true
	_answer(progress, content)
	for id: String in accounts.late.keys():
		Payday.pay_late(progress, id)
	_look_after(progress, content, round)
	return _pay_everybody(progress, content) if accounts.is_payday() else null


## What a careful player leaves in the drawer for the next payday.
static func kept_for_payday(progress: Node, content: PackContent) -> int:
	var accounts: Accounts = progress.accounts
	return Payday.total(Payday.dues(accounts, content, progress.upgrades)) if accounts.is_open() else 0


static func _answer(progress: Node, content: PackContent) -> void:
	var card: EveningCard = progress.accounts.next_card(content, progress.stars.size(), progress.street.evenings, progress.upgrades)
	if card == null:
		return
	var choice := 0
	while card.is_question() and -card.choices[choice].get("money", 0) > progress.money:
		choice += 1
	progress.close_card(card, content, choice)


static func _look_after(progress: Node, content: PackContent, round: int) -> void:
	var accounts: Accounts = progress.accounts
	if accounts.counts(Accounts.PRICES):
		_set_prices(progress, content)
	for id: String in accounts.repairs.broken.keys():
		Deals.mend(progress, content, id)
	for debt: DebtBook.Debt in accounts.debts.debts.duplicate():
		Deals.ask_back(progress, content, debt.who, DebtBook.Word.KIND)
	if accounts.counts(Accounts.CLUB) and not accounts.club.is_running():
		var turn := SavingsClub.Turn.EARLY if accounts.club.can_begin(SavingsClub.Turn.EARLY) else SavingsClub.Turn.LAST
		Deals.begin_club(progress, content, Deals.sums_for_club(accounts, content.accounts)[round % SavingsClub.PARTS.size()], turn)
	if accounts.counts(Accounts.BRANCHES):
		for place in Branches.possible(content, progress.stars):
			if Branches.price(place, content) * TO_SPARE < progress.money:
				Deals.open_branch(progress, content, place)


## As much as the guests put up with.
static func _set_prices(progress: Node, content: PackContent) -> void:
	var most := PriceList.bearable(progress.upgrades.get("stage", 0), progress.fame)
	var level := PriceList.MARKET
	while level + 1 < PriceList.LEVELS.size() and PriceList.LEVELS[level + 1] <= most:
		level += 1
	for kind: String in content.accounts.kinds:
		progress.accounts.prices.levels[kind] = level


static func _pay_everybody(progress: Node, content: PackContent) -> Payday.Statement:
	var dues := Payday.dues(progress.accounts, content, progress.upgrades)
	var short: int = Payday.total(dues) - progress.money
	if short > 0 and short <= Payday.most_to_lend(progress.accounts, content.accounts):
		Payday.borrow(progress, short)
	var paid: PackedStringArray = []
	var left: int = progress.money
	for due in dues:
		if due.amount <= left:
			paid.append(due.id)
			left -= due.amount
	return Payday.close(progress, content, paid)
