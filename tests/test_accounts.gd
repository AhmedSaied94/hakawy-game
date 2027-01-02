extends BooksCase


func test_the_books_open_with_the_first_chapter() -> void:
	equal(accounts.next_card(content, 5, 9), null, "not before the sixth night:")
	play()
	equal(accounts.days, 0, "nobody counts evenings yet:")
	var card := accounts.next_card(content, 6, 9)
	equal(card.key, "chapter/wages")
	is_true(card.is_of_accounts() and not card.is_question() and not card.is_move(), "it only tells something")
	read_chapter("wages")
	is_true(accounts.is_open() and accounts.counts("wages"), "the first week begins")
	equal(accounts.nights_to_payday(), 6)


func test_old_players_get_one_chapter_after_the_other() -> void:
	open_books(["wages"], 100)
	var evening: int = progress.street.evenings
	equal(accounts.next_card(content, 100, evening), null, "one is enough for now:")
	equal(accounts.next_card(content, 100, evening + 2).key, "chapter/rent")
	equal(accounts.next_card(content, 11, evening + 2), null, "the rent comes after twelve nights:")


func test_a_week_is_six_evenings_that_went_well() -> void:
	open_books(["wages"])
	play(5)
	play(3, false)
	equal(accounts.days, 5, "a night that was lost costs nobody anything:")
	is_true(not accounts.is_payday(), "one more")
	play()
	is_true(accounts.is_payday(), "now everybody is paid")


func test_a_chapter_in_the_middle_of_a_week_counts_from_the_next_one() -> void:
	open_books(["wages"])
	play(2)
	read_chapter("rent")
	is_true(not accounts.counts("rent"), "not yet")
	equal(accounts.rent(content.accounts), 0)
	play(4)
	close(["waiter", "coal"])
	is_true(accounts.counts("rent"), "from the new week on")
	equal(accounts.rent(content.accounts), 600)


func test_everything_is_written_down() -> void:
	open_books(["wages"])
	play(1, true, 200)
	var earned := 120
	equal(accounts.book.sums["sales"] + accounts.book.sums["tips"], earned, "a night that was won before brings a part:")
	equal(accounts.book.sums["tips"], 12)
	progress.earn({"money": 50})
	progress.buy("slip", content)
	var price := int(content.upgrades.slip.prices[0])
	equal(accounts.book.sums["shop"], -price)
	equal(accounts.book.profit(), earned + 50 - price)
	equal(accounts.book.came_in(), [["مبيعات القهوة", 108], ["بقشيش", 12], ["حاجات تانية", 50]])
	equal(accounts.book.went_out(), [["الدكان", price]])


func test_the_envelope_for_the_rent() -> void:
	open_books(["wages", "rent"])
	progress.money = 1000
	equal(accounts.save_up(200, content.accounts), 200)
	equal(accounts.save_up(900, content.accounts), 400, "no more than the rent fits in:")
	equal(accounts.save_up(-1000, content.accounts), -600, "and no more comes out than there is:")
	accounts.saves = true
	var lines := play(1, true, 1000)
	equal(lines[-1], ["في ظرف الإيجار", -100], "a sixth of the rent every evening:")
	equal(accounts.saved, 100)
	equal(progress.money, 1000 + 600 - 100)
	is_true(not accounts.book.sums.has("rent"), "it is not paid yet")


func test_only_money_that_is_there_goes_into_the_envelope() -> void:
	open_books(["wages", "rent"])
	accounts.saves = true
	progress.money = 0
	play(1, true, 50)
	equal(accounts.saved, 30)
	equal(progress.money, 0)


func test_bills_grow_with_what_is_used() -> void:
	open_books(["wages", "rent", "bills"])
	play()
	var before := accounts.meters.duplicate()
	is_true(before.power > 0 and before.water > 0 and before.gas > 0, "three meters run: %s" % before)
	progress.upgrades["tv"] = 1
	var night := content.nights["cairo-01"]
	var setup := ShiftSetup.from_night(night, 1, content, 0, progress.upgrades)
	var result := ShiftResult.new()
	result.is_won = true
	result.served = 90
	progress.settle(night, setup, result)
	is_true(accounts.meters.power - before.power > before.power, "a television needs electricity")
	is_true(accounts.meters.water - before.water > before.water, "more glasses need more water")
	equal(accounts.meters.gas, before.gas * 2, "and the same stove as much gas:")


func test_who_was_not_paid_makes_the_night_harder() -> void:
	open_books(["wages", "rent", "bills"])
	var night := content.nights["cairo-01"]
	var good := ShiftSetup.from_night(night, 1, content)
	good.use_accounts(accounts)
	accounts.late.assign({"waiter": 240, "coal": 150, "bills": 90})
	var bad := ShiftSetup.from_night(night, 1, content)
	bad.use_accounts(accounts)
	is_true(bad.speed < good.speed, "Zika is slower")
	is_true(bad.brewing > good.brewing, "the coals burn slowly")
	is_true(bad.patience < good.patience and bad.is_dim and not good.is_dim, "the light is weak")


func test_the_landlord_comes_for_his_money() -> void:
	open_books(["wages", "rent"])
	progress.money = 2000
	accounts.late["rent"] = 690
	accounts.visit = progress.street.evenings + 1
	equal(accounts.next_card(content, 12, progress.street.evenings), null, "he waits:")
	var card := accounts.next_card(content, 12, progress.street.evenings + 1)
	is_true(card.is_question() and card.is_of_accounts() and not card.is_move(), "he wants an answer")
	progress.close_card(card, content, Accounts.Answer.HALF)
	equal(progress.money, 2000 - 345)
	equal(accounts.late["rent"], 345)
	card = accounts.next_card(content, 12, accounts.visit)
	progress.close_card(card, content, Accounts.Answer.ALL)
	equal(progress.money, 2000 - 690)
	is_true(accounts.late.is_empty() and accounts.visit < 0, "nothing is owed any more")
	equal(accounts.book.sums["rent"], -690)


func test_the_landlord_can_take_his_part_every_evening() -> void:
	open_books(["wages", "rent"])
	progress.money = 0
	accounts.late["rent"] = 100
	accounts.visit = 0
	progress.close_card(accounts.next_card(content, 12, 50), content, Accounts.Answer.DRAWER)
	equal(accounts.late["rent"], 100)
	var lines := play(1, true, 500)
	equal(lines[-1], ["الحاج عوض خد من الدرج", -90])
	equal(progress.money, 300 - 90)
	lines = play(1, true, 500)
	equal(lines[-1], ["الحاج عوض خد من الدرج", -10], "no more than is left:")
	play(1, true, 500)
	is_true(not accounts.from_drawer and accounts.late.is_empty(), "they are even")


func test_everything_comes_back_after_a_restart() -> void:
	open_books(["wages", "rent", "bills", "stock"])
	progress.money = 5000
	accounts.saves = true
	accounts.buys = true
	accounts.late["coal"] = 30
	play(3)
	Payday.borrow(progress, 200)
	accounts.prices.levels["hot"] = 2
	accounts.crew.give_advance("waiter", 50, 5)
	accounts.crew.give_raise("coal")
	accounts.club.begin(100, SavingsClub.Turn.MIDDLE, content.accounts.club.members, Luck.from_seed(1))
	accounts.club.close_week(false)
	accounts.debts.lend("miser", 80, 9)
	accounts.debts.debts[0].excuses = 2
	accounts.repairs.broken["fan"] = 1
	accounts.branches.open["cairo"] = 1
	progress.save()
	var again: Node = PROGRESS.new()
	again._file = FILE
	again.restore()
	equal(JSON.stringify(again.accounts.to_json()), JSON.stringify(accounts.to_json()))
	again.free()


func test_a_damaged_file_does_no_harm() -> void:
	var start := JSON.stringify(Accounts.new().to_json())
	for data: Variant in [null, [], {"prices": [], "crew": {"mood": {"coal": 900.0}}, "club": {"part": 50.0, "members": ["miser"]},
		"debts": {"debts": [5.0, {"who": 3.0}]}, "repairs": {"broken": {"fan": -2.0}}, "branches": 7.0},
		{"chapters": 5, "days": "x", "late": {"rent": -4.0}, "stock": {"tea": "a lot"}, "book": [], "saves": 1.0}]:
		equal(JSON.stringify(Accounts.from_json(data).to_json()), start)
	var odd := Accounts.from_json({"days": -5.0, "saved": -100.0, "loan": -3.0, "orders": 1e300})
	is_true(odd.days == 0 and odd.saved == 0 and odd.loan == 0 and odd.orders <= 1000.0, "no number is out of reach")


func test_many_unpaid_people_do_not_make_a_night_impossible() -> void:
	open_books(["wages", "bills"])
	for i in 6:
		content.accounts.workers["worker-%d" % i] = {"late": {"speed": -0.2, "patience": 0.8, "brewing": 1.25}}
		accounts.late["worker-%d" % i] = 10
	var setup := ShiftSetup.from_night(content.nights["cairo-01"], 1, content)
	var before := [setup.speed, setup.patience, setup.brewing]
	setup.use_accounts(accounts)
	equal(snappedf(setup.speed - before[0], 0.01), Accounts.SLOWEST)
	equal(snappedf(setup.patience / before[1], 0.01), Accounts.WORST.patience[0])
	equal(snappedf(setup.brewing / before[2], 0.01), Accounts.WORST.brewing[1])


func test_the_neighbour_takes_no_more_than_there_is() -> void:
	open_books(Accounts.CHAPTERS)
	accounts.start_week(40)
	accounts.stock.clear()
	progress.money = 0
	var setup := ShiftSetup.from_night(content.nights["cairo-01"], 1, content)
	setup.use_accounts(accounts)
	setup.pantry.owed = 500
	var result := ShiftResult.new()
	result.money = 100
	progress.settle(content.nights["cairo-01"], setup, result)
	equal(progress.money, 0)
	equal(accounts.book.profit(), 0, "the ledger agrees with the drawer:")
