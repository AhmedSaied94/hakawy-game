extends BooksCase


func test_everybody_who_wants_money() -> void:
	open_books(["wages", "rent", "bills"])
	play(6)
	var ids := Payday.dues(accounts, content).map(func(one: Payday.Due) -> String: return one.id)
	equal(ids, ["waiter", "coal", "rent", "bills"])
	equal(due("waiter").amount, 240)
	equal(due("waiter").note, "6 ليالي × 40")
	equal(due("coal").amount, 150)
	equal(due("rent").amount, 600)
	equal(due("bills").amount, WeekBook.total(accounts.meters.keys().map(func(id: String) -> Array: return [id, accounts.meters[id]])))


func test_a_week_that_is_paid() -> void:
	open_books(["wages", "rent"])
	progress.money = 2000
	progress.fame = 10
	accounts.save_up(200, content.accounts)
	play(6, true, 0)
	equal(due("rent").amount, 400, "a part is in the envelope:")
	var statement := close(["waiter", "coal", "rent"])
	equal(progress.money, 2000 - 240 - 150 - 400)
	equal(statement.week, 1)
	equal(statement.book.sums["wages"], -390)
	equal(statement.book.sums["rent"], -600, "with what was in the envelope:")
	equal(accounts.saved, 0)
	equal([accounts.week, accounts.days, accounts.book.sums.size()], [2, 0, 0], "a new page:")
	is_true(progress.fame > 10 and accounts.late.is_empty(), "everybody is content")


func test_a_full_envelope_is_handed_over() -> void:
	open_books(["wages", "rent"])
	progress.money = 1000
	accounts.save_up(600, content.accounts)
	play(6, true, 0)
	equal(due("rent").amount, 0, "nothing more to pay:")
	close(["waiter", "coal"])
	equal(accounts.saved, 0)
	equal(accounts.on_time, 1)
	is_true(accounts.late.is_empty(), "the landlord has his money")


func test_who_must_wait() -> void:
	open_books(["wages", "rent", "bills"])
	progress.money = 2000
	play(6, true, 0)
	var fame: int = progress.fame
	var bills := due("bills").amount
	accounts.save_up(100, content.accounts)
	var money: int = progress.money
	close([])
	equal(progress.money, money, "nobody got anything:")
	equal(accounts.late["waiter"], 240, "wages do not grow:")
	equal(accounts.late["rent"], 575, "the landlord wants more:")
	equal(accounts.saved, 0, "and has the envelope:")
	equal(accounts.late["bills"], ceili(bills * 1.1))
	equal(accounts.visit, progress.street.evenings + 2)
	is_true(progress.fame < fame, "people talk")
	play(6, true, 0)
	equal(due("waiter").amount, 480, "next time it is twice as much:")
	equal(due("rent").amount, 600 + 575)
	is_true(due("coal").note.contains("150"), "the sheet says what is late")


func test_the_fourth_rent_costs_half() -> void:
	open_books(["wages", "rent"])
	progress.money = 9000
	for week in 3:
		play(6, true, 0)
		equal(due("rent").amount, 600)
		equal(close(["waiter", "coal", "rent"]).voice, "rent")
	equal(accounts.rent(content.accounts), 300)
	play(6, true, 0)
	equal(close(["waiter", "coal", "rent"]).voice, "gift", "he says it when he gives it:")
	equal(accounts.rent(content.accounts), 600, "once:")


func test_a_loan_comes_back_two_paydays_later() -> void:
	open_books(["wages"])
	progress.money = 0
	play(6, true, 0)
	equal(Payday.most_to_lend(accounts, content.accounts), 500)
	Payday.borrow(progress, 390)
	equal(Payday.most_to_lend(accounts, content.accounts), 0, "one at a time:")
	equal(close(["waiter", "coal"]).book.sums.get("other", 0), 0, "a loan is no income:")
	equal(progress.money, 0)
	progress.money = 2000
	play(6, true, 0)
	equal(due("loan"), null, "not yet:")
	close(["waiter", "coal"])
	play(6, true, 0)
	equal(due("loan").amount, 390)
	close(["waiter", "coal"])
	equal(accounts.loan, 390, "she waits:")
	play(6, true, 0)
	close(["waiter", "coal", "loan"])
	equal(accounts.loan, 0)


func test_old_debts_can_be_paid_any_time() -> void:
	open_books(["wages", "rent"])
	accounts.late.assign({"waiter": 240, "rent": 690})
	accounts.visit = 99
	progress.money = 700
	is_true(Payday.pay_late(progress, "rent"), "there is enough")
	equal(progress.money, 10)
	equal(accounts.visit, -1, "he need not come:")
	is_true(not Payday.pay_late(progress, "waiter"), "not for both")
	is_true(not Payday.pay_late(progress, "nobody"), "nothing is owed")
	equal(accounts.book.sums["rent"], -690)


func test_what_is_said_about_a_week() -> void:
	for case: Array in [["best", 1000, -200, -300], ["good", 1000, -400, -500], ["edge", 1000, -400, -700], ["loss", 1000, -900, 0]]:
		var book := WeekBook.new()
		book.add("sales", case[1])
		book.add("rent", case[2])
		book.add("shop", case[3])
		equal(Payday.verdict_of(book), case[0])
	equal(Payday.verdict_of(WeekBook.new()), "good", "an empty week is not lost:")
