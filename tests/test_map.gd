extends TestCase

var _map: MapScreen


func _enter_tree() -> void:
	Progress._file = "user://test_map.json"
	Progress.stars.clear()
	Progress.seen.clear()
	Progress.upgrades.clear()
	_map = load("res://game/map_screen.tscn").instantiate()
	add_child(_map)


func test_nights_show_what_they_bring() -> void:
	for i in _map._nights.get_child_count():
		var row: NightRow = _map._nights.get_child(i)
		equal(row._prizes.get_child_count(), Content.all.arrivals(i + 1).size(), "prizes of night %d:" % (i + 1))


func test_a_won_night_has_nothing_more_to_give() -> void:
	Progress.stars["cairo-02"] = 2
	_map._refresh()
	await get_tree().process_frame
	is_true(not (_map._nights.get_child(1) as NightRow)._prizes.visible, "its prizes are in the shop")


func test_news_hang_on_the_shop() -> void:
	is_true(_map.get_node("%News").visible, "two things are for sale from the start")
	Progress.see_all(Content.all)
	_map._refresh()
	is_true(not _map.get_node("%News").visible, "seen")
