extends BooksCase


func _begin(turn: SavingsClub.Turn, sum := 100) -> void:
	open_books(["wages", "club"])
	is_true(Deals.begin_club(progress, content, sum, turn), "it begins")


## A whole week that ends with the instalment, or without it.
func _week(is_paid := true) -> Payday.Statement:
	play(6)
	var paid: PackedStringArray = ["waiter", "coal"]
	if is_paid:
		paid.append("club")
	return close(paid)


func test_what_goes_in_comes_out() -> void:
	_begin(SavingsClub.Turn.LAST)
	progress.money = 0
	var club := accounts.club
	equal(club.members.size(), SavingsClub.SIZE)
	equal(club.weeks_to_pot(), 5)
	var news := ""
	for week in SavingsClub.SIZE:
		equal(due("club").amount, 100)
		var before: int = progress.money
		play(6)
		var earned: int = progress.money - before
		before = progress.money
		var wages := due("waiter").amount + due("coal").amount
		news = close(["waiter", "coal", "club"]).news
		var pot := 600 if week == 5 else 0
		equal(progress.money, before - wages - 100 + pot, "week %d after %d:" % [week, earned])
	is_true(news.contains("600") and news.contains("خلصت على خير"), news)
	is_true(not club.is_running() and club.finished == 1 and due("club") == null, "it is over")
	is_true(club.can_begin(SavingsClub.Turn.EARLY), "now they trust the café")


func test_only_reliable_people_get_it_early() -> void:
	open_books(["wages", "club"])
	is_true(not Deals.begin_club(progress, content, 100, SavingsClub.Turn.EARLY), "not the first time")
	accounts.club.finished = 1
	is_true(Deals.begin_club(progress, content, 100, SavingsClub.Turn.EARLY), "the second time")
	is_true(not Deals.begin_club(progress, content, 100, SavingsClub.Turn.LAST), "one at a time")
	equal(accounts.club.weeks_to_pot(), 1)


func test_a_missed_week_costs_fame_and_is_paid_later() -> void:
	_begin(SavingsClub.Turn.MIDDLE)
	play(6)
	progress.fame = 100
	close(["waiter", "coal"])
	equal(progress.fame, 100 + SavingsClub.FAME_FOR_MISSING)
	is_true(not accounts.late.has("club"), "the club has its own book")
	equal(due("club").amount, 200)
	_week()
	equal(due("club").amount, 100)
	_week()
	_week()
	_week()
	var last := _week()
	is_true(last.news.contains("خلصت"), last.news)
	equal(accounts.club.finished, 0, "nobody forgets it:")


func test_debts_are_taken_off_the_pot() -> void:
	_begin(SavingsClub.Turn.MIDDLE)
	var money := 0
	for week in 4:
		money += accounts.club.close_week(false).money
	equal(money, 600 - 400)
	equal(accounts.club.debt, 0)


func test_a_debt_after_the_last_week_must_still_be_paid() -> void:
	_begin(SavingsClub.Turn.MIDDLE)
	for week in 5:
		accounts.club.close_week(true)
	is_true(not accounts.club.close_week(false).is_over, "somebody waits")
	equal(accounts.club.due(), 100)
	is_true(accounts.club.close_week(true).is_over and not accounts.club.is_running(), "now it is over")


func test_guests_hear_of_a_missed_week() -> void:
	_begin(SavingsClub.Turn.MIDDLE)
	var before := accounts.trouble(content.accounts)
	_week(false)
	var after := accounts.trouble(content.accounts)
	is_true(after.tips < before.tips, "whoever keeps the pot gets fewer tips")
	equal(after.patience, before.patience, "but the nights are not harder:")
	_week()
	equal(accounts.trouble(content.accounts), before, "until it is paid:")


func test_three_round_sums() -> void:
	equal(SavingsClub.sums(63), [60, 160, 320] as Array[int])
