extends TestCase

var _shop: ShopScreen


func _enter_tree() -> void:
	Progress._file = "user://test_shop.json"
	Progress.money = 10000
	for list: Dictionary in [Progress.stars, Progress.upgrades, Progress.seen]:
		list.clear()


func _open() -> void:
	_shop = load("res://game/shop_screen.tscn").instantiate()
	add_child(_shop)


func _row(id: String) -> ShopRow:
	return _shop._goods.get_node_or_null(id)


func _win(count: int) -> void:
	for i in count:
		Progress.stars["night-%d" % i] = 1


func test_everything_finds_its_shelf() -> void:
	_win(1000)
	_open()
	var found := 0
	for button in _shop._shelves.get_children():
		_shop.open_shelf(button.name)
		found += int(_shop._page.visible)
		found += _shop._goods.get_child_count()
		for row: ShopRow in _shop._goods.get_children():
			is_true(row._picture.texture != null, "picture of " + row._id)
	equal(found, Content.all.upgrades.size())


func test_a_tap_buys_and_the_shelf_follows() -> void:
	_open()
	var prices: Array = Content.all.upgrades.slip.prices
	Progress.money = int(prices[0]) + 20
	Progress.changed.emit()
	is_true(not _row("slip")._buy.disabled, "it can be paid")
	_row("slip")._buy.pressed.emit()
	equal(Progress.upgrades.get("slip"), 1)
	equal(_row("slip")._level.level, 1, "level shown:")
	equal(_row("slip")._buy.text, "%d ج" % prices[1])
	equal(_shop._money.text, "20 ج")


func test_what_is_complete_says_so() -> void:
	_win(20)
	_open()
	_shop.open_shelf(_shop._shelf_of("lantern"))
	Progress.upgrades["lantern"] = 1
	Progress.changed.emit()
	equal(_row("lantern")._buy.text, "كامل")
	is_true(_row("lantern")._buy.disabled, "nothing more to buy")


func test_what_comes_soon_is_shown_and_what_is_far_is_not() -> void:
	_open()
	is_true(_row("grind") != null and _row("grind")._buy.disabled, "the mill comes in two nights")
	is_true(_row("grind")._note.text.contains("ليلتين"), "and says so: " + _row("grind")._note.text)
	is_true(_row("cashier") == null, "the cashier is still a secret")
	var names := _shop.goods_on("tools")
	is_true(names.find("slip") < names.find("grind"), "what can be bought comes first")


func test_a_recipe_says_what_it_needs() -> void:
	_win(9)
	_open()
	_shop.open_shelf("menu")
	is_true(_row("make_mahwg")._note.text.contains("مطحنة"), "the mill: " + _row("make_mahwg")._note.text)


func test_new_things_are_marked_once() -> void:
	_open()
	is_true(_row("slip").get_node("%New").visible, "new")
	is_true(_shop._shelves.get_child(0).text.contains("("), "and counted on the shelf")
	_shop.free()
	_open()
	is_true(not _row("slip").get_node("%New").visible, "not new any more")


func test_an_empty_shelf_stays_a_secret() -> void:
	_open()
	is_true(_shop._shelves.get_node_or_null("decor") == null, "no decoration in the first nights")
	_shop.free()
	_win(1000)
	_open()
	for shelf in ShopScreen.SHELVES:
		equal(_shop._shelves.has_node(shelf), not _shop.goods_on(shelf).is_empty(), shelf + ":")


func _open_page() -> CafePage:
	_open()
	_shop.open_shelf(ShopScreen.CAFE)
	return _shop._page


func test_the_cafe_is_rebuilt_step_by_step() -> void:
	_win(3)
	var page := _open_page()
	equal(page._shown, 1, "the next stage is in the window:")
	is_true(page.visible and not _shop.get_node("%Scroll").visible, "instead of the rows")
	var price: int = Content.all.upgrades.cafe.prices[0]
	is_true(page._buy.text.contains(str(price)) and not page._buy.disabled, "for sale: " + page._buy.text)
	page._buy.pressed.emit()
	equal(Progress.upgrades.get("cafe"), 1)
	equal(Progress.money, 10000 - price)
	is_true(Sounds.speech._now != null and Sounds.speech._now.who == "boss", "the boss is proud")
	is_true(page._buy.disabled, "not twice: " + page._buy.text)
	page.look_at_stage(2)
	is_true(page._buy.disabled and page._buy.text.contains("6 ليالي"), "the next one has to wait: " + page._buy.text)
	page.look_at_stage(0)
	is_true(page._buy.disabled, "nobody goes back")


func test_no_stage_can_be_skipped() -> void:
	_win(1000)
	var page := _open_page()
	page.look_at_stage(3)
	is_true(page._buy.disabled, "the one before comes first")
	page._steps.get_child(1).pressed.emit()
	equal(page._shown, 1, "a tap on a number looks there:")
	is_true(not page._buy.disabled, "this one is next")


func test_the_finished_cafe_stays_on_its_shelf() -> void:
	_win(1000)
	Progress.upgrades["cafe"] = Content.all.stages.size() - 1
	var page := _open_page()
	equal(page._shown, Content.all.stages.size() - 1)
	is_true(page._buy.disabled, "nothing left to buy")


func test_far_stages_do_not_hide_the_shelf() -> void:
	_win(32)
	Progress.upgrades["cafe"] = 3
	_open()
	is_true(_shop._shelves.has_node(ShopScreen.CAFE), "the next one is 56 nights away")


func test_stages_can_be_for_sale_from_the_first_night() -> void:
	var upgrade: Dictionary = Content.all.upgrades.cafe
	var nights: Array = upgrade.nights
	upgrade.erase("nights")
	var page := _open_page()
	is_true(not page._buy.disabled and page._buy.text.contains(str(int(upgrade.prices[0]))), "for sale: " + page._buy.text)
	upgrade.nights = nights
