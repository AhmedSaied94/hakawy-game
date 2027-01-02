extends BooksScreensCase
## The pages of the ledger that come with the later chapters.


func test_the_second_row_of_tabs_comes_with_its_chapters() -> void:
	_open([Accounts.WAGES])
	var screen := _ledger()
	is_true(not screen.get_node("%Front").visible, "one row is enough")
	screen.free()
	_open([Accounts.PRICES, Accounts.CREW, Accounts.TAXES])
	screen = _ledger(LedgerScreen.page_of(Accounts.PRICES))
	is_true(screen.get_node("%Front").visible and screen._tabs["prices"].button_pressed, "the price list is open")
	equal(LedgerScreen.page_of(Accounts.CREW), "wages")
	equal(LedgerScreen.page_of(Accounts.REPAIRS), "bills")
	equal(LedgerScreen.page_of(Accounts.STOCK), "index")


func test_a_price_is_changed_with_one_tap() -> void:
	_open([Accounts.WAGES, Accounts.PRICES])
	var screen := _ledger(Accounts.PRICES)
	is_true(_words(screen._paper).contains("مناسبة"), "the guests are content")
	for i in _facts.kinds.size():
		var dear := screen._paper.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "غالي")
		(dear[i] as Button).pressed.emit()
	equal(Progress.accounts.prices.levels.size(), _facts.kinds.size())
	is_true(_words(screen._paper).contains("غالية أوي"), "and now they are not")


func test_everybody_has_a_glass() -> void:
	_open([Accounts.WAGES, Accounts.CREW])
	Progress.upgrades["helper"] = 1
	Progress.accounts.crew.mood["coal"] = 10
	Progress.accounts.crew.advances["waiter"] = 20
	var screen := _ledger(Accounts.WAGES)
	var words := _words(screen._paper)
	for part: String in ["زيكا", "سمير", "مرتاح", "زعلان أوي", "سلفة 20"]:
		is_true(words.contains(part), part)
	is_true(not words.contains("عواطف"), "she does not work here")


func test_joining_a_savings_club() -> void:
	_open([Accounts.WAGES, Accounts.CLUB])
	var screen := _ledger(Accounts.CLUB)
	is_true(_button(screen._paper, "بدري") == null, "nobody trusts a new one that much")
	_button(screen._paper, "في النص").pressed.emit()
	var sums := Deals.sums_for_club(Progress.accounts, _facts)
	_button(screen._paper, str(sums[1])).pressed.emit()
	_button(screen._paper, "ادخل").pressed.emit()
	var club := Progress.accounts.club
	equal([club.part, club.weeks_to_pot()], [sums[1], 3])
	var words := _words(screen._paper)
	is_true(words.contains("الجمعية ماشية") and words.contains(str(club.pot())), "what comes of it")
	club.week = 5
	club.debt = 77
	screen._show_page()
	is_true(_words(screen._paper).contains("قبضناها") and _words(screen._paper).contains("77"), "what is still owed")


func test_asking_for_borrowed_money() -> void:
	_open([Accounts.WAGES, Accounts.LENDING])
	Progress.street.evenings = 10
	var debts := Progress.accounts.debts
	var screen := _ledger(Accounts.LENDING)
	is_true(_words(screen._paper).contains("محدش"), "nobody owes anything")
	debts.lend("hurry", 90, 12)
	screen._show_page()
	is_true(_button(screen._paper, "بذوق") == null, "it is too early to ask")
	debts.lend("miser", 120, 10)
	screen._show_page()
	_button(screen._paper, "شديدة").pressed.emit()
	is_true(_words(screen._paper).contains("عم قرني"), "there is an answer")
	if debts.of("miser"):
		is_true(_button(screen._paper, "بذوق").disabled, "enough for tonight")
		_button(screen._paper, "مسامحة").pressed.emit()
		is_true(_words(screen._paper).contains("سامحتني"), "what a relief")
	equal(debts.debts.size(), 1)
	var tag := NewsTag.new()
	tag.about = NewsTag.About.BOOKS
	add_child(tag)
	debts.lend("n1", 60, 3)
	tag.refresh()
	is_true(tag.text.contains("60"), "the way to the ledger says so")


func test_mending_from_the_page_of_the_bills() -> void:
	_open([Accounts.WAGES, Accounts.BILLS, Accounts.REPAIRS])
	Progress.accounts.repairs.broken["tv"] = 1
	Progress.accounts.repairs.broken["something old"] = 1
	var screen := _ledger(Accounts.BILLS)
	is_true(not _words(screen._paper).contains("ضرايب"), "there are no taxes yet")
	_button(screen._paper, "تصليح").pressed.emit()
	is_true(Progress.money < 5000 and not Progress.accounts.repairs.broken.has("tv"), "it works again")
	is_true(_button(screen._paper, "تصليح") == null, "nothing else can be mended")


func test_opening_a_branch() -> void:
	_open([Accounts.WAGES, Accounts.BRANCHES])
	var screen := _ledger(Accounts.BRANCHES)
	is_true(_button(screen._paper, "افتح") == null, "Cairo is not done yet")
	for id in Content.all.nights_of("cairo"):
		Progress.stars[id] = 1
	screen._show_page()
	is_true(_button(screen._paper, "افتح").disabled, "too dear")
	Progress.money = 9000
	screen._show_page()
	_button(screen._paper, "افتح").pressed.emit()
	equal(Progress.accounts.branches.open.size(), 1)
	is_true(_button(screen._paper, "افتح") == null and _words(screen._paper).contains("كل ليلة كسبانة"), "it brings money now")


func test_many_branches_need_more_hooks() -> void:
	for count: int in [0, 5, 26]:
		var towns: PackedStringArray = []
		for i in count:
			towns.append("بلد %d" % i)
		var board := TradeThings.key_board(towns)
		equal(board.get_child_count(), count + 2, "a key for each, the wood and the title:")
		board.free()


func test_the_week_tells_about_the_club() -> void:
	_open([Accounts.WAGES, Accounts.CLUB], Accounts.WEEK)
	Progress.accounts.club.begin(100, SavingsClub.Turn.MIDDLE, _facts.club.members, Luck.from_seed(3))
	Progress.accounts.club.week = 3
	var payday: PaydayScreen = _add("res://game/books/payday_screen.tscn")
	var done: Array[Payday.Statement] = []
	payday.closed.connect(func(statement: Payday.Statement) -> void: done.append(statement))
	payday._pay()
	var week: WeekScreen = _add("res://game/books/week_screen.tscn", func(screen: WeekScreen) -> void: screen.statement = done[0])
	is_true(_words(week).contains("600"), "the pot is ours")


func test_a_worker_at_the_door_gets_an_answer() -> void:
	_open([Accounts.WAGES, Accounts.CREW])
	var screen: CardScreen = _add("res://game/street/card_screen.tscn", func(card: CardScreen) -> void:
		card.card = AccountCards.advance("waiter", 80, Content.all))
	screen._decide()
	_press(screen)
	equal([Progress.money, Progress.accounts.crew.advances.get("waiter", 0)], [4920, 80])
