extends TestCase


## A pack with nothing but books.
class OnlyBooks extends PackFiles:
	func has(file: String) -> bool:
		return file == "accounts.json"

	func read_json(_file: String) -> Variant:
		return {"chapters": {}}


var _content := PackContent.new()


func _init() -> void:
	_content.add(PackFiles.open("res://packs/cairo"))


func _check(change: Callable) -> PieceChecker:
	var own := PackContent.new()
	own.add(PackFiles.open("res://packs/cairo"))
	change.call(own.accounts)
	var checker := AccountsChecker.new()
	checker.read(own, PackContent.new())
	return checker


func test_the_books_of_the_game_are_right() -> void:
	var checker := _check(func(_facts: Dictionary) -> void: pass)
	equal(checker.problems, PackedStringArray())
	equal(checker.level, 7, "older games leave it alone:")


func test_mistakes_are_found() -> void:
	var mistakes: Dictionary[String, Callable] = {
		"no chapters": func(facts: Dictionary) -> void: facts.erase("chapters"),
		"a chapter is missing": func(facts: Dictionary) -> void: facts.chapters.erase("rent"),
		"wrong order": func(facts: Dictionary) -> void: facts.chapters.bills.after = 2.0,
		"unknown chapter": func(facts: Dictionary) -> void: facts.chapters["war"] = facts.chapters.rent,
		"nobody talks": func(facts: Dictionary) -> void: facts.chapters.rent.talk = [],
		"a stranger works here": func(facts: Dictionary) -> void: facts.workers["nobody"] = facts.workers.waiter,
		"no workers": func(facts: Dictionary) -> void: facts.workers.clear(),
		"a worker is a number": func(facts: Dictionary) -> void: facts.workers.waiter = 5.0,
		"a worker called rent": func(facts: Dictionary) -> void: facts.workers["rent"] = facts.workers.waiter,
		"free work": func(facts: Dictionary) -> void: facts.workers.waiter.price = 0.0,
		"an angry waiter stands still": func(facts: Dictionary) -> void: facts.workers.waiter.late = {"speed": -0.9},
		"an angry waiter takes the tables": func(facts: Dictionary) -> void: facts.workers.waiter.late = {"tables": -1},
		"a landlord without a name": func(facts: Dictionary) -> void: facts.rent.erase("who"),
		"he never comes": func(facts: Dictionary) -> void: facts.rent.erase("visit"),
		"he has no answer": func(facts: Dictionary) -> void: facts.rent.visit.erase("half"),
		"a bill for a rocket": func(facts: Dictionary) -> void: facts.bills.power["from"] = ["rocket"],
		"a bill from nowhere": func(facts: Dictionary) -> void: facts.bills.power["from"] = "tv",
		"no colour": func(facts: Dictionary) -> void: facts.goods.tea.color = "brown",
		"no shelf": func(facts: Dictionary) -> void: facts.goods.tea.holder = "bag",
		"a loan without an end": func(facts: Dictionary) -> void: facts.loan.price = 1e9,
		"nothing to say": func(facts: Dictionary) -> void: facts.words.erase("gift"),
	}
	_all_found(mistakes)


func test_mistakes_in_the_later_chapters_are_found() -> void:
	var mistakes: Dictionary[String, Callable] = {
		"nobody hires a king": func(facts: Dictionary) -> void: facts.workers.samir.job = "king",
		"a worker who never thanks": func(facts: Dictionary) -> void: facts.workers.coal.says.erase("thanks"),
		"a worker who says a number": func(facts: Dictionary) -> void: facts.workers.coal.says = 5.0,
		"a worker called like the club": func(facts: Dictionary) -> void: facts.workers["club"] = facts.workers.waiter,
		"taxes of everything": func(facts: Dictionary) -> void: facts.bills.tax.of_sales = 2.0,
		"no kinds": func(facts: Dictionary) -> void: facts.erase("kinds"),
		"a kind without cups": func(facts: Dictionary) -> void: facts.kinds.hot.cups = [],
		"a cup nobody can draw": func(facts: Dictionary) -> void: facts.kinds.hot.cups = ["bucket"],
		"a small club": func(facts: Dictionary) -> void: facts.club.members = ["miser"],
		"a stranger in the club": func(facts: Dictionary) -> void: facts.club.members[0] = "nobody",
		"a club that closes the café": func(facts: Dictionary) -> void: facts.club.late = {"patience": 0.1},
		"nobody borrows": func(facts: Dictionary) -> void: facts.lending.people = [],
		"somebody forgets too much": func(facts: Dictionary) -> void: facts.lending.people.miser.forgets = 3.0,
		"no excuse": func(facts: Dictionary) -> void: facts.lending.people.miser.excuses = [],
		"a rocket breaks": func(facts: Dictionary) -> void: facts.devices["rocket"] = facts.devices.fan,
		"mended for nothing": func(facts: Dictionary) -> void: facts.devices.fan.price = 0.0,
		"a branch without a price": func(facts: Dictionary) -> void: facts.branches.price = [5.0],
		"a branch that pays at once": func(facts: Dictionary) -> void: facts.branches.nights = 0.0,
	}
	_all_found(mistakes)


func _all_found(mistakes: Dictionary[String, Callable]) -> void:
	for what in mistakes:
		is_true(not _check(mistakes[what]).problems.is_empty(), what)


func test_drinks_are_made_of_goods_that_exist() -> void:
	var files := PackFiles.open("res://packs/cairo")
	for goods: Variant in [{"gold": 1.0}, {"tea": 0.0}, {"tea": 99.0}, ["tea"]]:
		var checker := PackChecker.new()
		checker._knows_names = true
		checker._goods = _content.accounts.goods
		checker._check_drink({"name": "x", "price": 5.0, "time": 1.0, "goods": goods}, "drink x")
		is_true(not checker.problems.is_empty(), str(goods))
	equal(PackChecker.check(files, PackContent.new()).problems, PackedStringArray())


func test_only_one_pack_has_the_books() -> void:
	equal(_content.add(OnlyBooks.new()).size(), 1, "others stay out:")
	var content := PackContent.new()
	equal(content.add(OnlyBooks.new()), PackedStringArray(), "the first ones come in:")
	for id in _content.accounts.workers:
		is_true(_content.people.has(id), "%s works here" % id)
