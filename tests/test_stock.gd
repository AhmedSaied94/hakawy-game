extends BooksCase


func _setup(stock: Dictionary, menu: PackedStringArray) -> ShiftSetup:
	open_books(["wages", "rent", "bills", "stock"])
	accounts.stock.assign(stock)
	var setup := ShiftSetup.from_night(content.nights["cairo-01"], 1, content)
	setup.menu = menu
	setup.use_accounts(accounts)
	return setup


func test_every_drink_is_made_of_something() -> void:
	for id in content.drinks:
		is_true(not Pantry.needs_of(content.drinks[id]).is_empty(), id)


func test_the_shelves_are_full_at_first() -> void:
	open_books(["wages", "rent", "bills", "stock"])
	for good: String in content.accounts.goods:
		equal(accounts.stock[good], StockRoom.ROOM, good)


func test_drinks_use_up_the_goods() -> void:
	var setup := _setup({"tea": 5, "milk": 3}, ["tea", "sahlab"])
	var tea := content.drinks["tea"]
	is_true(setup.pantry.can_make(tea), "there is tea")
	setup.pantry.take(tea)
	equal(setup.pantry.left["tea"], 5 - int(tea.goods.tea))
	equal(accounts.stock["tea"], 5, "the shelves only change when the night is over:")
	var result := ShiftResult.new()
	result.served = 10
	progress.settle(content.nights["cairo-01"], setup, result)
	equal(accounts.stock["tea"], 4, "even if it was lost:")


func test_guests_take_something_else_when_it_is_gone() -> void:
	var setup := _setup({"tea": 0, "coffee": 80}, ["tea", "coffee"])
	var shift := Shift.new(setup, 7)
	for i in 400:
		shift.step(0.1)
	var drinks := {}
	for guest in shift.guests:
		for drink: String in (guest.drinks if guest else []):
			drinks[drink] = true
	equal(drinks.keys(), ["coffee"])
	is_true(setup.pantry.swaps > 0 and setup.pantry.owed == 0, "nobody had to run")


func test_the_neighbour_helps_when_nothing_is_left() -> void:
	var setup := _setup({}, ["tea", "coffee"])
	progress.money = 1000
	var result := AutoPlayer.new("good").play(setup, 3)
	is_true(result.served > 5, "the night goes on")
	is_true(setup.pantry.owed > 0, "and it costs something")
	var lines: Array = progress.settle(content.nights["cairo-01"], setup, result)
	is_true(["خامات على السريع", -setup.pantry.owed] in lines, "it is paid after the night: %s" % [lines])
	equal(accounts.book.sums["stock"], -setup.pantry.owed)


func test_somebody_runs_to_the_merchant() -> void:
	var setup := _setup({"tea": 2, "coffee": 80}, ["tea", "coffee"])
	var drinks := [content.drinks["tea"], content.drinks["coffee"]]
	equal(setup.pantry.nearly_out(drinks), PackedStringArray(["tea"]))
	var price := setup.pantry.price_of_hurry(drinks)
	setup.pantry.send(drinks)
	setup.pantry.send(drinks)
	equal(setup.pantry.owed, price, "only one goes:")
	setup.pantry.step(Pantry.WAY_TIME / 2.0)
	equal(setup.pantry.left["tea"], 2)
	setup.pantry.step(Pantry.WAY_TIME)
	is_true(setup.pantry.left["tea"] > 10 and setup.pantry.nearly_out(drinks).is_empty(), "he is back")


func test_buying_for_a_night_and_for_a_week() -> void:
	var setup := _setup({"tea": 1}, ["tea", "coffee"])
	var need := StockRoom.need(setup, 40.0)
	equal(need.keys(), ["tea", "coffee"])
	var tonight := StockRoom.missing(accounts.stock, need, 1, 80)
	equal(tonight["tea"], need["tea"] - 1)
	var week := StockRoom.missing(accounts.stock, need, 6, 80)
	equal(week["tea"], 79, "no more than there is room for:")
	progress.money = 10
	is_true(not StockRoom.buy(progress, tonight, content.accounts.goods), "too little money")
	progress.money = 1000
	is_true(StockRoom.buy(progress, tonight, content.accounts.goods), "enough")
	equal(accounts.stock["tea"], need["tea"])
	equal(progress.money, 1000 - StockRoom.price_of(tonight, content.accounts.goods))
	is_true(StockRoom.missing(accounts.stock, need, 1, 80).is_empty(), "nothing is missing")


func test_zika_buys_if_he_was_asked_to() -> void:
	var setup := _setup({}, ["tea"])
	progress.money = 1000
	StockRoom.send_zika(progress, setup)
	equal(progress.money, 1000)
	accounts.buys = true
	StockRoom.send_zika(progress, setup)
	is_true(accounts.stock["tea"] > 0 and progress.money < 1000, "he went")


func test_the_same_night_without_a_pantry_stays_the_same() -> void:
	var night := content.nights["cairo-05"]
	var plain := AutoPlayer.new("good").play(ShiftSetup.from_night(night, 0, content), 11)
	var setup := ShiftSetup.from_night(night, 0, content)
	var full: Dictionary[String, int] = {}
	for good: String in content.accounts.goods:
		full[good] = 1000
	setup.pantry = Pantry.new(content.accounts.goods, full, 1000)
	var stocked := AutoPlayer.new("good").play(setup, 11)
	equal([stocked.money, stocked.served, stocked.joy], [plain.money, plain.served, plain.joy])
