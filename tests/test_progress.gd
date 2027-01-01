extends TestCase

const FILE := "user://test_progress.json"
const PROGRESS := preload("res://engine/progress.gd")

var _progress: Node = PROGRESS.new()
var _content := PackContent.new()


func _init() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
	_progress._file = FILE
	_content.add(PackFiles.open("res://packs/cairo"))
	_content.places["alex"] = {"name": "x", "area": "x", "order": 2.0}
	_content.nights["alex-01"] = {"id": "alex-01", "place": "alex"}
	_content.places["aswan"] = {"name": "x", "area": "x", "order": 4.0}
	_content.nights["aswan-01"] = {"id": "aswan-01", "place": "aswan"}


func _exit_tree() -> void:
	_progress.free()


func _result(is_won: bool, money := 100) -> ShiftResult:
	var result := ShiftResult.new()
	result.is_won = is_won
	result.has_joy_star = true
	result.money = money
	return result


## Changes what something in the shop costs, and after how many nights it comes.
func _sell(id: String, prices: Array, nights: Array) -> Dictionary:
	_content.upgrades[id].merge({"prices": prices, "nights": nights}, true)
	return _content.upgrades[id]


func _settle(id: String, choice: int, is_won: bool) -> void:
	var night := _content.nights[id]
	_progress.settle(night, ShiftSetup.from_night(night, choice, _content), _result(is_won))


func test_nights_open_one_after_the_other() -> void:
	is_true(_progress.is_open("cairo-01", _content), "the first is open")
	is_true(not _progress.is_open("cairo-02", _content), "the second is not")
	_settle("cairo-01", 1, false)
	is_true(not _progress.is_open("cairo-02", _content), "losing opens nothing")
	_settle("cairo-01", 1, true)
	is_true(_progress.is_open("cairo-02", _content), "winning does")


func test_the_next_place_opens_after_the_last_night() -> void:
	is_true(not _progress.is_open("alex-01", _content), "closed at first")
	_progress.stars["cairo-12"] = 1
	is_true(_progress.is_open("alex-01", _content), "open after Cairo")
	is_true(not _progress.is_open("aswan-01", _content), "a place whose neighbour is not downloaded stays closed")


func test_money_of_a_night() -> void:
	_settle("cairo-02", 0, true)
	var bonus := int(_content.nights["cairo-02"].choices[0].effect.bonus)
	var wanted := 100 + bonus + int(_content.nights["cairo-02"].reward)
	equal(_progress.money, wanted, "shift, bonus and first prize:")
	equal(_progress.stars["cairo-02"], 2)
	_settle("cairo-02", 0, true)
	equal(_progress.money, wanted + 60 + bonus, "no prize again:")
	_settle("cairo-02", 0, false)
	equal(_progress.money, wanted + 60 + bonus + 60, "no bonus for losing:")
	equal(_progress.losses["cairo-02"], 1)
	equal(_progress.stars["cairo-02"], 2, "old stars stay:")


func test_progress_survives_a_restart() -> void:
	_settle("cairo-01", 0, true)
	_progress.learn("power")
	var again: Node = PROGRESS.new()
	again._file = FILE
	again.restore()
	equal(again.money, _progress.money)
	is_true(again.lessons.has("power"), "the lesson is not given again")
	equal(again.stars, _progress.stars)
	again.free()


func test_a_damaged_save_does_not_stop_the_game() -> void:
	expects_errors = true
	for text: String in ["", "{", "[]", '{"money": "x", "stars": 5}', '{"stars": {"a": "b"}}']:
		FileAccess.open(FILE, FileAccess.WRITE).store_string(text)
		_progress.restore()
		equal(_progress.money, 0, text)


func test_buying_costs_money_and_the_price_goes_up() -> void:
	var prices: Array = _sell("slip", [80, 190, 380], [0, 0, 0]).prices
	is_true(not _progress.buy("slip", _content), "nothing without money")
	_progress.money = 300
	is_true(_progress.buy("slip", _content), "the first level")
	equal(_progress.money, 300 - 80)
	equal(_progress.price_of("slip", _content), prices[1], "next price:")
	is_true(_progress.buy("slip", _content), "the second")
	is_true(not _progress.buy("slip", _content), "30 are not enough for the third")
	equal(_progress.money, 30)
	equal(_progress.upgrades["slip"], 2)
	var again: Node = PROGRESS.new()
	again._file = FILE
	again.restore()
	equal(again.upgrades, _progress.upgrades, "after a restart:")
	again.free()


func test_the_shop_has_an_end_and_keeps_the_best_for_later() -> void:
	_sell("lantern", [240], [0])
	_sell("tray", [90, 220, 420, 2600], [0, 0, 0, 24])
	_progress.money = 100000
	is_true(_progress.buy("lantern", _content), "only one level")
	equal(_progress.price_of("lantern", _content), -1)
	is_true(not _progress.buy("lantern", _content), "and no second")
	for i in 3:
		_progress.buy("tray", _content)
	equal(_progress.nights_until("tray", _content), 24)
	is_true(not _progress.buy("tray", _content), "too early")
	for i in 24:
		_progress.stars["night-%d" % i] = 1
	is_true(_progress.buy("tray", _content), "24 nights later")


func test_a_save_that_cannot_be_written_keeps_the_old_one() -> void:
	expects_errors = true
	_progress.money = 70
	_progress.save()
	# A folder of that name is in the way.
	DirAccess.make_dir_absolute(FILE + ".new")
	_progress.money = 90
	_progress.save()
	DirAccess.remove_absolute(FILE + ".new")
	_progress.restore()
	equal(_progress.money, 70, "the save before:")


func test_recipes_need_their_tool() -> void:
	_sell("grind", [100], [0])
	_sell("make_mahwg", [50], [0]).needs = {"grind": 1}
	_progress.money = 1000
	is_true(not _progress.is_for_sale("make_mahwg", _content), "no mill, no spiced coffee")
	equal(_progress.missing_for("make_mahwg", _content), ["grind", 1])
	is_true(not _progress.buy("make_mahwg", _content), "however rich")
	is_true(_progress.buy("grind", _content), "the mill")
	is_true(_progress.buy("make_mahwg", _content), "and then the recipe")


func test_news_are_new_only_once() -> void:
	for id in _content.upgrades:
		_sell(id, [10], [5])
	_sell("slip", [10, 20], [0, 1])
	equal(_progress.news(_content), PackedStringArray(["slip"]))
	_progress.see_all(_content)
	equal(_progress.news(_content).size(), 0, "seen:")
	_progress.money = 100
	_progress.buy("slip", _content)
	equal(_progress.news(_content).size(), 0, "the next level is not there yet:")
	_progress.stars["cairo-01"] = 1
	equal(_progress.news(_content), PackedStringArray(["slip"]), "the next level:")
	_progress.save()
	_progress.restore()
	equal(_progress.seen.get("slip"), 1, "after a restart:")


func test_every_few_nights_bring_something() -> void:
	_content.upgrades["far"] = {"nights": [3, 30]}
	is_true(_content.arrivals(3).has("far") and _content.arrivals(30).has("far") and not _content.arrivals(4).has("far"), "both levels arrive")
	equal(_content.all_nights().slice(10, 13), PackedStringArray(["cairo-11", "cairo-12", "alex-01"]), "in order:")


func test_a_save_from_before_the_shop_had_news() -> void:
	FileAccess.open(FILE, FileAccess.WRITE).store_string(
		'{"money": 5, "fame": 1, "stars": {"cairo-01": 2}, "losses": {}, "upgrades": {"slip": 1}}')
	_progress.restore()
	equal(_progress.money, 5)
	equal(_progress.seen.size(), 0, "nothing seen:")
	is_true(_progress.news(_content).size() > 0, "so there are news")
	equal(_progress.upgrades.get("cafe"), 2, "the café keeps the look it had:")


func test_a_new_player_starts_with_the_first_cafe() -> void:
	_progress.save()
	_progress.restore()
	is_true(not _progress.upgrades.has("cafe"), "a few crates on a corner")


func test_what_is_put_away_and_the_name_are_kept() -> void:
	_progress.show_thing("zeer", false)
	_progress.show_thing("oud", false)
	_progress.show_thing("oud", true)
	_progress.name_cafe(" قهوة\nالأصحاب الجديدة في الحارة ")
	var again: Node = PROGRESS.new()
	again._file = FILE
	again.restore()
	equal(again.hidden, {"zeer": 1} as Dictionary[String, int])
	equal(again.cafe_name, "قهوةالأصحاب الجديدة في الحارة".left(again.LONGEST_NAME))
	again.free()


func test_a_name_that_is_not_text_is_no_name() -> void:
	for wrong in ["null", "5", "{\"a\": 1}", "[]"]:
		FileAccess.open(FILE, FileAccess.WRITE).store_string('{"money": 5, "hidden": 3, "cafe_name": %s}' % wrong)
		_progress.restore()
		equal(_progress.cafe_name, "", wrong + ":")
