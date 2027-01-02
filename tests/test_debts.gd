extends BooksCase
## People who borrow money from the café.

const PEOPLE := {"good": {"forgets": 0.0}, "bad": {"forgets": 1.0}, "odd": {"forgets": 0.5}, "last": {"forgets": 0.5}}


func test_lending_moves_money_but_is_no_loss() -> void:
	open_books(["wages", "lending"])
	progress.money = 1000
	progress.fame = 50
	var card := AccountCards.borrow({"who": "miser", "amount": 120, "nights": 3}, content)
	progress.close_card(card, content, 0)
	equal(progress.money, 880)
	equal(progress.fame, 50 + DebtBook.FAME_FOR_GIVING)
	var debt := accounts.debts.of("miser")
	equal([debt.amount, debt.due], [120, progress.street.evenings + 3])
	equal(accounts.book.profit(), 0, "it is still the money of the café:")
	progress.close_card(AccountCards.borrow({"who": "hurry", "amount": 120, "nights": 3}, content), content, 1)
	equal(accounts.debts.of("hurry").amount, 60, "the half:")
	progress.close_card(AccountCards.borrow({"who": "n5", "amount": 120, "nights": 3}, content), content, 2)
	is_true(accounts.debts.of("n5") == null and progress.money == 820, "no is no")


func test_most_people_come_by_themselves() -> void:
	open_books(["wages", "lending"])
	content.accounts.lending.people.n1.forgets = 0.0
	accounts.debts.lend("n1", 80, progress.street.evenings + 2)
	var before: int = progress.money
	play()
	equal(accounts.debts.total(), 80, "not before the day:")
	before = progress.money
	var lines := play(1, false, 0)
	equal(lines[-1][1], 80)
	equal(progress.money, before + 80)
	is_true(accounts.debts.debts.is_empty(), "crossed out")


func test_who_is_late_can_be_asked_once_an_evening() -> void:
	open_books(["wages", "lending"])
	accounts.debts.lend("miser", 100, 5)
	progress.street.evenings = 4
	equal(Deals.ask_back(progress, content, "miser", DebtBook.Word.KIND), null, "too early:")
	progress.fame = 50
	progress.money = 0
	var answer: Deals.Answer
	for evening in range(5, 60):
		progress.street.evenings = evening
		answer = Deals.ask_back(progress, content, "miser", DebtBook.Word.KIND)
		equal(answer.reply[0], "miser")
		if answer.money:
			break
		equal(Deals.ask_back(progress, content, "miser", DebtBook.Word.KIND), null, "enough for tonight:")
	equal(progress.money, 100)
	equal(progress.fame, 50, "a friendly word costs nothing:")
	equal(Deals.ask_back(progress, content, "miser", DebtBook.Word.KIND), null, "nothing is owed:")


func test_a_firm_word_helps_more_and_costs_fame() -> void:
	var paid := {DebtBook.Word.KIND: 0, DebtBook.Word.FIRM: 0}
	for word: DebtBook.Word in paid:
		for i in 200:
			var book := DebtBook.new()
			book.lend("odd", 10, 0)
			paid[word] += int(book.ask(book.debts[0], word, PEOPLE, 1, Luck.from_seed(i)))
	is_true(paid[DebtBook.Word.FIRM] > paid[DebtBook.Word.KIND] + 30, str(paid))
	open_books(["wages", "lending"])
	accounts.debts.lend("miser", 100, 0)
	progress.fame = 50
	Deals.ask_back(progress, content, "miser", DebtBook.Word.FIRM)
	equal(progress.fame, 50 + DebtBook.FAME_FOR_FIRM)


func test_forgiving_brings_a_good_name() -> void:
	open_books(["wages", "lending"])
	accounts.debts.lend("hurry", 100, 0)
	progress.fame = 50
	equal(Deals.forgive(progress, content, "hurry")[0], "hurry")
	equal(progress.fame, 50 + DebtBook.FAME_FOR_FORGIVING)
	is_true(accounts.debts.debts.is_empty(), "crossed out")
	equal(Deals.forgive(progress, content, "hurry"), [], "only once:")
	equal(progress.fame, 50 + DebtBook.FAME_FOR_FORGIVING)


func test_nobody_borrows_twice_and_not_too_many() -> void:
	var book := DebtBook.new()
	for evening in range(DebtBook.REST, 300):
		var wish := book.wish(PEOPLE, 62, evening, Luck.from_seed(evening))
		if wish:
			is_true(book.of(wish.who) == null, "only once")
			equal(wish.amount % 5, 0, "a round sum:")
			book.lend(wish.who, wish.amount, evening + wish.nights)
			book.last = evening
	equal(book.debts.size(), DebtBook.MOST_DEBTS)


func test_a_person_of_a_lost_pack_still_pays() -> void:
	open_books(["wages", "lending"])
	accounts.debts.lend("ghost", 40, 0)
	equal(Deals.ask_back(progress, content, "ghost", DebtBook.Word.KIND), null, "nobody to talk to:")
	for i in 100:
		if accounts.debts.debts.is_empty():
			break
		play(1, false, 0)
	is_true(accounts.debts.debts.is_empty(), "the money came back")
	accounts.debts.lend("ghost", 40, 0)
	equal(Deals.forgive(progress, content, "ghost"), [], "nobody says thanks:")
	is_true(accounts.debts.debts.is_empty(), "but it is forgiven")
