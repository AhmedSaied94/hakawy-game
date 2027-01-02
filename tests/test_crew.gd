extends BooksCase
## The people who work here: their mood, their advances and their raises.


func _hire() -> void:
	progress.upgrades["helper"] = 1


func _card(kind: String) -> EveningCard:
	var wage := accounts.wage("waiter", content.accounts.workers.waiter)
	return AccountCards.advance("waiter", 80, content) if kind == Accounts.ADVANCE else AccountCards.raise("waiter", wage, content)


func test_who_was_hired_wants_a_wage_from_the_chapter_on() -> void:
	open_books(["wages"])
	_hire()
	play(6)
	equal(due("samir"), null, "nobody asked yet:")
	read_chapter("crew")
	close(["waiter", "coal"])
	play(6)
	is_true(due("samir").amount > 0 and due("awatef") == null, "only who works here")
	close(["waiter", "coal"])
	is_true(accounts.late.has("samir"), "he waits")
	var setup := ShiftSetup.from_night(content.nights["cairo-01"], 1, content, 0, progress.upgrades)
	equal(setup.helper, 1)
	setup.use_accounts(accounts)
	equal(setup.helper, 0, "and stays at home:")


func test_who_was_hired_is_paid_for_the_nights_they_came() -> void:
	open_books(["wages", "crew"])
	content.accounts.workers.samir.merge({"price": 30.0, "each_night": 0.0}, true)
	play(4)
	_hire()
	equal(due("samir"), null, "nobody works before they are hired:")
	play(1)
	play(1, false)
	play(1)
	equal(due("samir").amount, 2 * 30)
	equal(due("waiter").amount, 6 * 40, "the others were here all week:")
	close(["waiter", "coal"])
	play(6)
	equal(due("samir").amount, 2 * 30, "nobody is paid for staying at home:")
	is_true(Payday.pay_late(progress, "samir"), "now he comes back")
	accounts.start_week(40)
	play(6)
	equal(due("samir").amount, 6 * 30)


func test_who_waits_for_wages_asks_for_nothing_else() -> void:
	open_books(["wages", "crew"])
	accounts.chapters["crew"] = 1
	for id: String in accounts.workers(content.accounts, {}):
		accounts.crew.mood[id] = 5
	# Nobody has won enough nights for another chapter.
	equal(accounts.next_card(content, 0, 90).kind(), Accounts.RAISE)
	for id: String in accounts.workers(content.accounts, {}):
		accounts.late[id] = 50
	for evening in range(50, 90):
		equal(accounts.next_card(content, 0, evening), null)


func test_an_advance_is_taken_off_the_wage() -> void:
	open_books(["wages", "crew"])
	progress.money = 1000
	progress.close_card(_card(Accounts.ADVANCE), content, 0)
	equal(progress.money, 920)
	equal(accounts.crew.mood_of("waiter"), Crew.FIRST_MOOD + Crew.WHOLE_ADVANCE)
	play(6)
	equal(due("waiter").amount, 240 - 80)
	is_true(due("waiter").note.contains("80"), "the sheet says why")
	close(["waiter", "coal"])
	is_true(accounts.crew.advances.is_empty(), "they are even")
	play(6)
	equal(due("waiter").amount, 240)


func test_an_advance_larger_than_the_wage_is_not_forgotten() -> void:
	open_books(["wages", "crew"])
	accounts.crew.advances["waiter"] = 300
	accounts.late["waiter"] = 20
	play(6)
	equal(due("waiter"), null, "nothing is left to pay:")
	close(["coal"])
	equal(accounts.crew.advances["waiter"], 40)
	is_true(not accounts.late.has("waiter"), "what was late is paid with it")
	equal(accounts.crew.mood_of("waiter"), Crew.FIRST_MOOD + Crew.PAID)


func test_nobody_pays_an_advance_twice() -> void:
	open_books(["wages", "crew"])
	accounts.crew.advances["waiter"] = 100
	play(6)
	close(["coal"])
	equal(accounts.late["waiter"], 140, "the advance is off:")
	is_true(accounts.crew.advances.is_empty(), "and gone")
	equal(accounts.crew.mood_of("waiter"), Crew.FIRST_MOOD + Crew.NOT_PAID)


func test_a_raise_stays() -> void:
	open_books(["wages", "crew"])
	progress.close_card(_card(Accounts.RAISE), content, 0)
	equal(accounts.wage("waiter", content.accounts.workers.waiter), 45, "a little more than 40:")
	is_true(accounts.crew.mood_of("waiter") > 90, "and a happy waiter")
	progress.money = 500
	progress.close_card(_card(Accounts.RAISE), content, 1)
	equal(progress.money, 500 - 45 * Crew.GIFT_NIGHTS)
	equal(accounts.wage("waiter", content.accounts.workers.waiter), 45, "a present changes nothing:")
	progress.close_card(_card(Accounts.RAISE), content, 2)
	is_true(accounts.crew.mood_of("waiter") < 100, "no is no")


func test_the_mood_makes_the_night_better_or_worse() -> void:
	open_books(["wages", "crew"])
	var night := content.nights["cairo-01"]
	var usual := ShiftSetup.from_night(night, 1, content)
	for feeling: int in [90, 60, 10]:
		accounts.crew.mood.assign({"waiter": feeling, "coal": feeling})
		var setup := ShiftSetup.from_night(night, 1, content)
		setup.use_accounts(accounts)
		equal(signf(snappedf(setup.brewing - usual.brewing, 0.001)), {90: -1.0, 60: 0.0, 10: 1.0}[feeling], str(feeling))
	equal(Crew.word_for(90), "مبسوط")
	equal(Crew.word_for(0), "زعلان أوي")


func test_they_ask_now_and_then() -> void:
	var crew := Crew.new()
	var wages := {"waiter": 40, "coal": 25}
	var asked := 0
	for evening in 400:
		var wish := crew.wish_for_advance(wages, evening % 6, evening, Luck.from_seed(evening))
		if wish:
			asked += 1
			crew.last_advance = evening
			is_true(wish.amount > 0 and wish.amount <= 120 and wish.amount % 5 == 0, "a round sum")
			is_true(evening % 6 in Crew.ADVANCE_DAYS, "in the middle of the week")
	is_true(asked > 10 and asked <= 400 / Crew.ADVANCE_REST, "asked %d times" % asked)
	equal(crew.wish_for_raise(wages, 3, 1000, Luck.from_seed(1)), "", "only after a payday:")
	crew.mood["coal"] = 5
	equal(crew.wish_for_raise(wages, 0, 1000, Luck.from_seed(1)), "coal", "the angry one comes first:")
	crew.raises["coal"] = Crew.MOST_RAISES
	crew.mood["waiter"] = 5
	equal(crew.wish_for_raise(wages, 0, 1000, Luck.from_seed(1)), "waiter", "enough is enough:")


func test_people_come_one_after_the_other() -> void:
	open_books(Accounts.CHAPTERS)
	accounts.start_week(40)
	for device: String in content.accounts.devices:
		progress.upgrades[device] = 1
	_hire()
	var kinds := {}
	var last := -Accounts.WISHES_REST
	for evening in range(50, 350):
		accounts.days = evening % 6
		progress.street.evenings = evening
		var card := accounts.next_card(content, 200, evening, progress.upgrades)
		equal(card == null, accounts.next_card(content, 200, evening, progress.upgrades) == null, "the same after a restart:")
		if card:
			is_true(card.is_of_accounts() and evening - last >= Accounts.WISHES_REST, "not every evening")
			last = evening
			kinds[card.kind()] = kinds.get(card.kind(), 0) + 1
			progress.money = 5000
			progress.close_card(card, content, 0)
			for debt: DebtBook.Debt in accounts.debts.debts.duplicate():
				accounts.debts.forgive(debt)
	equal(kinds.size(), 4, str(kinds))
