extends TestCase
## The ledger, the payday, the store room, and the way to them.

var _facts: Dictionary = Content.all.accounts


func _enter_tree() -> void:
	# The shutter is up already.
	HomeScreen._was_opened = true
	Progress._file = "user://test_books_screens.json"
	for list: Dictionary in [Progress.stars, Progress.upgrades, Progress.losses]:
		list.clear()
	Progress.street = Street.new()
	Progress.bookings = Bookings.new()
	Progress.accounts = Accounts.new()
	Progress.money = 5000
	Progress.fame = 50


func _exit_tree() -> void:
	Progress.accounts = Accounts.new()
	Progress.stars.clear()


## The books are open as if the player had read these chapters long ago.
func _open(chapters: PackedStringArray, days := 2) -> void:
	for id in chapters:
		Progress.accounts.chapters[id] = 1
	Progress.accounts.days = days


func _add(path: String, prepare := Callable()) -> Control:
	var screen: Control = load(path).instantiate()
	if prepare:
		prepare.call(screen)
	add_child(screen)
	return screen


func _ledger(page := LedgerScreen.WEEK) -> LedgerScreen:
	return _add("res://game/books/ledger_screen.tscn", func(screen: LedgerScreen) -> void: screen.page = page)


func _stock() -> StockScreen:
	return _add("res://game/books/stock_screen.tscn", func(screen: StockScreen) -> void: screen.night = Content.night("cairo-01"))


func _game() -> Game:
	return _add("res://game/game.tscn")


## Everything that is written somewhere on a screen.
func _words(node: Node) -> String:
	var found := ""
	for child in node.get_children():
		if child is Label or child is Button:
			found += child.text + "\n"
		found += _words(child)
	return found


func _button(node: Node, words: String) -> Button:
	for child in node.get_children():
		if child is Button and child.text.contains(words):
			return child
		var inside := _button(child, words)
		if inside:
			return inside
	return null


func _press(screen: TalkScreen, number := 0) -> void:
	(screen._buttons.get_child(number) as Button).pressed.emit()


func test_the_ledger_has_a_page_for_every_chapter() -> void:
	_open([Accounts.WAGES])
	var screen := _ledger()
	equal(screen._tabs.keys(), ["week", "wages", "index"])
	is_true(not screen.get_node("%Stock").visible, "no store room yet")
	screen.free()
	_open(Accounts.CHAPTERS)
	screen = _ledger()
	equal(screen._tabs.keys(), ["week", "wages", "rent", "bills", "index"])
	for id in screen._tabs:
		screen._tabs[id].pressed.emit()
		is_true(screen._tabs[id].button_pressed and screen._paper.get_child_count() > 0, "page " + id)
	is_true(screen.get_node("%Stock").visible, "the way to the store room")


func test_this_week_is_written_down() -> void:
	_open([Accounts.WAGES])
	var screen := _ledger()
	is_true(_words(screen._paper).contains("لسه مفيش"), "nothing yet")
	Progress.earn({"money": 321}, WeekBook.SALES)
	Progress.earn({"money": -21}, WeekBook.SHOP)
	var words := _words(screen._paper)
	for part: String in ["مبيعات القهوة", "321 ج", "الدكان", "21 ج", "300 ج"]:
		is_true(words.contains(part), part)
	Progress.earn({"money": -600}, WeekBook.SHOP)
	is_true(_words(screen._paper).contains("خسارة الأسبوع"), "a loss is called a loss")


func test_money_goes_into_the_envelope_and_back() -> void:
	_open([Accounts.WAGES, Accounts.RENT])
	var accounts := Progress.accounts
	var screen := _ledger(Accounts.RENT)
	var rent := accounts.rent(_facts)
	_button(screen._paper, "حط").pressed.emit()
	is_true(accounts.saved > 0 and accounts.saved < rent, "a part of it")
	equal(Progress.money, 5000 - accounts.saved, "out of the drawer:")
	_button(screen._paper, "كمّله").pressed.emit()
	equal([accounts.saved, Progress.money], [rent, 5000 - rent], "all of it:")
	is_true(_button(screen._paper, "كامل").disabled, "no more than that")
	_button(screen._paper, "رجّعهم").pressed.emit()
	equal([accounts.saved, Progress.money], [0, 5000], "and back:")
	equal(accounts.book.sums.size(), 0, "nothing of it is spent:")
	screen._paper.find_children("*", "CheckButton", true, false)[0].button_pressed = true
	is_true(accounts.saves, "by itself from now on")


func test_old_debts_can_be_paid_in_between() -> void:
	_open([Accounts.WAGES, Accounts.BILLS])
	Progress.accounts.late["waiter"] = 90
	Progress.accounts.late["bills"] = 9000
	var screen := _ledger(Accounts.WAGES)
	_button(screen._paper, "ادفع المتأخر").pressed.emit()
	equal(Progress.money, 4910)
	is_true(_button(screen._paper, "ادفع المتأخر") == null, "that is settled")
	screen._turn_to(Accounts.BILLS)
	is_true(_button(screen._paper, "ادفع المتأخر").disabled, "too much money")


func test_everybody_is_paid() -> void:
	_open([Accounts.WAGES, Accounts.RENT], Accounts.WEEK)
	var screen: PaydayScreen = _add("res://game/books/payday_screen.tscn")
	equal(screen.get_node("%Rows").get_child_count(), 3, "two workers and the landlord:")
	var sum := Payday.total(screen._dues)
	is_true(screen.get_node("%Pay").text.contains(str(sum)), "all of it at first")
	var row: DueRow = screen.get_node("%Rows").get_child(0)
	row.button_pressed = false
	is_true(screen.get_node("%Warning").text.contains(screen._dues[0].warning), "what comes of it")
	is_true(screen.get_node("%Pay").text.contains(str(sum - screen._dues[0].amount)), "less to pay")
	row.button_pressed = true
	var done: Array[Payday.Statement] = []
	screen.closed.connect(func(statement: Payday.Statement) -> void: done.append(statement))
	screen.get_node("%Pay").pressed.emit()
	equal(Progress.money, 5000 - sum)
	equal([done.size(), done[0].voice], [1, "rent"])
	var week: WeekScreen = _add("res://game/books/week_screen.tscn", func(after: WeekScreen) -> void: after.statement = done[0])
	is_true(_words(week).contains(_facts.words.rent[1]), "the landlord has something to say")
	is_true(_words(week).contains("قبض العمال"), "and it is written down")


func test_the_owner_lends_what_is_missing() -> void:
	_open([Accounts.WAGES], Accounts.WEEK)
	var sum := Payday.total(Payday.dues(Progress.accounts, Content.all))
	Progress.money = sum - 100
	var screen: PaydayScreen = _add("res://game/books/payday_screen.tscn")
	is_true(screen.get_node("%Pay").disabled, "not enough")
	screen.get_node("%Borrow").pressed.emit()
	equal([Progress.money, Progress.accounts.loan], [sum, 100])
	is_true(not screen.get_node("%Pay").disabled and not screen.get_node("%Borrow").visible, "now it is enough")


func test_filling_the_shelves() -> void:
	_open(Accounts.CHAPTERS)
	var accounts := Progress.accounts
	var screen := _stock()
	var need := screen._need
	is_true(not need.is_empty() and screen.get_node("%Rows").get_child_count() == need.size(), "what the night needs")
	screen.get_node("%Tonight").pressed.emit()
	for good: String in need:
		equal(accounts.stock.get(good, 0), mini(screen._room, need[good]), good)
	is_true(screen.get_node("%Tonight").disabled, "enough for tonight")
	var before := Progress.money
	screen.get_node("%Week").pressed.emit()
	is_true(Progress.money < before and screen.get_node("%Week").disabled, "and for the week")
	screen.get_node("%Zika").button_pressed = true
	is_true(accounts.buys, "he does it by himself")


func test_a_payday_comes_before_everything_else() -> void:
	_open([Accounts.WAGES], Accounts.WEEK)
	var game := _game()
	is_true(game._screen is PaydayScreen, "it waits at the door")
	game.show_story("cairo-01")
	is_true(game._screen is PaydayScreen, "nobody works before it")
	(game._screen as PaydayScreen)._pay()
	is_true(game._screen is WeekScreen, "then the week is added up")
	(game._screen as WeekScreen).left.emit()
	is_true(game._screen is HomeScreen, "and a new one begins")
	is_true(game._screen.get_node("%Ledger").visible, "with a way to the ledger")
	game._screen.ledger_opened.emit()
	is_true(game._screen is LedgerScreen, "the ledger")
	game.go_back()
	is_true(game._screen is HomeScreen, "and back")


func test_the_books_begin_with_a_card() -> void:
	for id in Content.all.all_nights().slice(0, int(_facts.chapters.wages.after)):
		Progress.stars[id] = 2
	Progress.street.evenings = 6
	var game := _game()
	var screen: CardScreen = game._screen
	is_true(screen.card.is_chapter(), "the first chapter")
	for i in screen.card.talk.size():
		is_true(not screen._is_told, "somebody says it")
		_press(screen)
	is_true(screen._is_told, "nobody says how it works")
	_press(screen)
	is_true(Progress.accounts.is_open(), "the books are open")
	is_true(game._screen is LedgerScreen and game._screen.page == Accounts.WAGES, "and there they are")
	(game._screen as LedgerScreen).left.emit()
	is_true(game._screen is HomeScreen, "one card an evening")


func test_the_landlord_stands_at_the_door() -> void:
	_open([Accounts.WAGES, Accounts.RENT])
	Progress.accounts.late["rent"] = 500
	Progress.accounts.visit = 1
	Progress.street.evenings = 1
	var game := _game()
	var screen: CardScreen = game._screen
	equal(screen.card.key, "landlord/rent")
	screen._decide()
	_press(screen, Accounts.Answer.HALF)
	equal([Progress.money, Progress.accounts.late["rent"]], [4750, 250])
	_press(screen)
	is_true(game._screen is HomeScreen, "he comes back another time")


func test_what_is_missing_is_bought_at_the_door() -> void:
	_open(Accounts.CHAPTERS)
	var story: StoryScreen = _add("res://game/story_screen.tscn", func(screen: StoryScreen) -> void: screen.night = Content.night("cairo-01"))
	var chosen := [0]
	story.finished.connect(func(_choice: int) -> void: chosen[0] += 1)
	story._choose(0)
	equal(story._buttons.get_child_count(), 2, "buy it or not:")
	_press(story)
	is_true(Progress.money < 5000 and not Progress.accounts.stock.is_empty(), "bought")
	story._choose(0)
	equal(story._buttons.get_child_count(), 1, "nothing is missing:")
	Progress.accounts.stock.clear()
	Progress.accounts.buys = true
	story._choose(0)
	equal(story._buttons.get_child_count(), 1, "Zika sees to it:")
	equal(chosen, [1])


func test_a_night_runs_out_of_tea() -> void:
	_open(Accounts.CHAPTERS)
	Progress.accounts.late["bills"] = 50
	for good: String in _facts.goods:
		Progress.accounts.stock[good] = 2
	var screen: ShiftScreen = _add("res://game/shift_screen.tscn", func(shift: ShiftScreen) -> void: shift.night = Content.night("cairo-01"))
	is_true(screen._cafe._light.is_dim, "the lamps are weak")
	var crate: CrateCall = screen.get_node("%Crate")
	is_true(crate.visible and not crate._key.disabled, "the boy can go")
	crate._key.pressed.emit()
	is_true(crate._key.disabled and screen._shift.setup.pantry.owed > 0, "he is on his way")
	screen._shift.setup.pantry.step(Pantry.WAY_TIME + 1.0)
	equal(screen._message.text, "البضاعة وصلت!")
	is_true(not crate.visible, "there is enough again")


func test_what_cannot_be_paid_is_not_fetched() -> void:
	_open(Accounts.CHAPTERS)
	Progress.money = 0
	var screen: ShiftScreen = _add("res://game/shift_screen.tscn", func(shift: ShiftScreen) -> void: shift.night = Content.night("cairo-01"))
	var crate: CrateCall = screen.get_node("%Crate")
	is_true(crate.visible and crate._key.disabled, "nobody runs for nothing")


func test_zika_without_money_says_so() -> void:
	_open(Accounts.CHAPTERS)
	Progress.accounts.buys = true
	Progress.money = 1
	var story: StoryScreen = _add("res://game/story_screen.tscn", func(screen: StoryScreen) -> void: screen.night = Content.night("cairo-01"))
	story._choose(0)
	equal(story._buttons.get_child_count(), 2, "the player hears that something is missing:")
	is_true((story._buttons.get_child(0) as Button).disabled, "and that it is too dear")


func test_a_full_envelope_cannot_wait() -> void:
	_open([Accounts.WAGES, Accounts.RENT], Accounts.WEEK)
	Progress.accounts.saved = Progress.accounts.rent(_facts)
	var screen: PaydayScreen = _add("res://game/books/payday_screen.tscn")
	var rows := screen.get_node("%Rows").get_children()
	is_true((rows[-1] as DueRow).disabled and not (rows[0] as DueRow).disabled, "the landlord gets his envelope")


func test_at_a_big_night_the_owner_brings_the_drinks() -> void:
	_open(Accounts.CHAPTERS)
	var setup := ShiftSetup.from_party(party_plan("birthday"), Content.night("cairo-01"), Content.all)
	setup.use_accounts(Progress.accounts)
	is_true(setup.pantry == null, "no goods of the player")
	is_true(StockRoom.missing_for(setup, Progress.accounts).is_empty(), "nothing to buy")
