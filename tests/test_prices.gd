extends BooksCase
## What the player asks for the drinks, what the state takes, what breaks, and the branches.


func _setup(known := 0) -> ShiftSetup:
	var setup := ShiftSetup.from_night(content.nights["cairo-01"], 1, content, 0, progress.upgrades)
	setup.use_accounts(accounts, known)
	return setup


func _ask(level: int) -> void:
	for kind: String in content.accounts.kinds:
		Deals.set_price(progress, kind, level)


func test_every_drink_has_a_kind() -> void:
	for id in content.drinks:
		is_true(PriceList.kind_of(content.drinks[id], content.accounts.kinds) != "", id)


func test_the_price_list_counts_at_once() -> void:
	open_books(["wages"])
	play(2)
	equal(_setup().price_of("tea"), int(content.drinks.tea.price), "before the chapter it is the market:")
	read_chapter("prices")
	_ask(3)
	equal(_setup().price_of("tea"), roundi(content.drinks.tea.price * 1.25))
	Deals.set_price(progress, "hot", 99)
	equal(accounts.prices.level_of("hot"), PriceList.LEVELS.size() - 1, "there is nothing dearer:")


func test_dear_drinks_drive_guests_away_from_a_poor_cafe() -> void:
	open_books(["wages", "prices"])
	var market := _setup()
	_ask(3)
	var dear := _setup()
	is_true(dear.gap > market.gap and dear.patience < market.patience and dear.tips < market.tips, "fewer, angrier and poorer")
	_ask(0)
	is_true(_setup().gap < market.gap, "cheap drinks bring more of them")
	_ask(2)
	progress.upgrades["stage"] = 6
	var famous := _setup(2500)
	_ask(1)
	equal(famous.patience, _setup(2500).patience, "nobody minds it in a beautiful and famous café:")


func test_taxes_are_a_part_of_what_was_sold() -> void:
	open_books(["wages", "bills"])
	play()
	is_true(not accounts.meters.has("tax"), "not yet")
	is_true(not due("bills").note.contains("ضرايب"), "nobody has heard of them yet")
	read_chapter("taxes")
	accounts.start_week(40)
	play(2, true, 1000)
	equal(accounts.meters.tax, 48, "two evenings of 600:")
	is_true(due("bills").note.contains("ضرايب"), "they are paid with the bills")


func test_something_breaks_and_helps_less() -> void:
	open_books(["wages", "repairs"])
	progress.upgrades["fan"] = 2
	var whole := _setup()
	progress.money = 1000
	var id := ""
	for evening in range(Repairs.REST, 200):
		id = accounts.repairs.next(content.accounts.devices, progress.upgrades, evening, Luck.from_seed(evening))
		if id:
			break
	equal(id, "fan", "only what is there can break:")
	var price := Deals.price_to_mend(accounts, id, content.accounts)
	var card := AccountCards.repair(id, price, content.accounts)
	progress.close_card(card, content, 1)
	equal(snappedf(_setup().patience * 1.07, 0.001), snappedf(whole.patience, 0.001), "one level less:")
	equal(accounts.repairs.next(content.accounts.devices, progress.upgrades, 500, Luck.from_seed(1)), "", "one at a time:")
	is_true(Deals.mend(progress, content, id) and not Deals.mend(progress, content, id), "once is enough")
	equal(progress.money, 1000 - price)
	equal(accounts.book.sums.repairs, -price)
	equal(_setup().patience, whole.patience)


func test_mending_at_once_breaks_nothing() -> void:
	open_books(["wages", "repairs"])
	progress.money = 1000
	progress.close_card(AccountCards.repair("fan", 200, content.accounts), content, 0)
	equal(progress.money, 800)
	is_true(accounts.repairs.broken.is_empty(), "it works")


func test_a_branch_needs_a_finished_place_and_money() -> void:
	open_books(["wages", "branches"], 11)
	equal(Branches.possible(content, progress.stars), PackedStringArray(), "the last night is missing:")
	open_books([], 12)
	equal(Branches.possible(content, progress.stars), PackedStringArray(["cairo"]))
	var price := Branches.price("cairo", content)
	progress.money = price - 1
	is_true(not Deals.open_branch(progress, content, "cairo"), "too dear")
	progress.money = price
	is_true(Deals.open_branch(progress, content, "cairo") and not Deals.open_branch(progress, content, "cairo"), "one in every place")
	equal(progress.money, 0)
	var income := Branches.income("cairo", content)
	equal(play()[-1], ["إيراد الفروع", income])
	equal(accounts.book.sums.branches, income)
	equal(accounts.book.sums.new_branches, -price)
	play(1, false)
	equal(accounts.book.sums.branches, income, "nothing on an evening that was lost:")


func test_a_branch_further_away_costs_more_and_brings_more() -> void:
	content.places["far"] = content.places.cairo.duplicate()
	content.places.far.order = 20.0
	is_true(Branches.price("far", content) > Branches.price("cairo", content), "dearer")
	is_true(Branches.income("far", content) > Branches.income("cairo", content), "better")
