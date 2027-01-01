extends TestCase

const STEP := 0.05

var _map: MapScreen


func _enter_tree() -> void:
	Progress._file = "user://test_map.json"
	Progress.stars.clear()
	Progress.seen.clear()
	Progress.upgrades.clear()
	MapScreen._place = ""
	MapScreen._next_before = ""
	_open()


func _exit_tree() -> void:
	Content.all.places.erase("far")
	Content.all.places.erase("gap")
	Content.all.nights.erase("far-01")


func _open() -> void:
	if _map:
		_map.free()
	_map = load("res://game/map_screen.tscn").instantiate()
	add_child(_map)


func _win(count: int) -> void:
	for id in Content.all.all_nights().slice(0, count):
		Progress.stars[id] = 2


## A place after Cairo, with one night.
func _add_place(id: String, order: float) -> void:
	Content.all.places[id] = {"name": id, "area": "", "order": order}
	Content.all.nights["far-01"] = Content.night("cairo-01").merged({"id": "far-01", "place": id}, true)


func test_the_card_shows_what_the_next_night_brings() -> void:
	for won in [0, 3]:
		_win(won)
		_open()
		equal(_map._chosen, won, "the next night:")
		equal(_map._card._prizes.get_child_count(), Content.all.arrivals(won + 1).size(), "its prizes after %d:" % won)
		is_true(not _map._card._play.visible, "the button hangs over the stop instead")
		is_true(_map._play.visible or _map.is_open(), "there is one")


func test_a_won_night_has_nothing_more_to_give() -> void:
	_win(2)
	_open()
	_map._view.tapped.emit(1)
	is_true(not _map._card._prizes.visible, "its prizes are in the shop")
	equal(_map._play.text, "تاني")
	_map._view.tapped.emit(2)
	equal(_map._play.text, "العب")


func test_what_is_shut_can_be_looked_at_but_not_played() -> void:
	_map._view.tapped.emit(5)
	equal(_map._card._title.text, Content.night(_map._nights[5]).title)
	var chosen := [""]
	_map.night_chosen.connect(func(id: String) -> void: chosen[0] = id)
	_map._play.pressed.emit()
	equal(chosen[0], _map._nights[0], "the button still opens the first one:")


func test_news_hang_on_the_shop() -> void:
	var news: Label = _map.get_node("%Shop").get_child(0)
	is_true(news.visible, "two things are for sale from the start")
	Progress.see_all(Content.all)
	news.refresh()
	is_true(not news.visible, "seen")


func test_the_way_to_the_next_place() -> void:
	_add_place("far", 2.0)
	_open()
	is_true(_map._previous.disabled and not _map._next.disabled, "Cairo is the first one")
	_map._view.swiped.emit(1)
	equal(_map._place, "far")
	is_true(_map.get_node("%Locked").visible and not _map._card.visible, "it is shut")
	is_true(_map.get_node("%Key").text.contains(Content.all.places.cairo.name), "and says what opens it")
	_map._process(STEP)
	is_true(not _map._play.visible, "nothing to play")
	_map._turn(1)
	equal(_map._place, "far", "there is nothing behind it:")
	_win(Content.all.nights_of("cairo").size())
	_open()
	equal(_map._place, "far", "after all of Cairo the map opens there:")
	is_true(_map.is_open(), "and it is open")


func test_a_place_that_is_still_on_its_way() -> void:
	_add_place("gap", 3.0)
	_open()
	_map._turn(1)
	is_true(not _map.get_node("%Key").text.contains(Content.all.places.cairo.name), "Cairo alone does not open it")


func test_the_waiter_walks_on_after_a_won_night() -> void:
	equal([_map._view._waiter_stop, _map._view._waiter_from], [0, -1])
	_win(1)
	_open()
	equal([_map._view._waiter_stop, _map._view._waiter_from], [1, 0])
	_open()
	equal([_map._view._waiter_stop, _map._view._waiter_from], [1, -1], "only once:")


func test_a_new_pack_leaves_the_view_alone() -> void:
	_map._view.tapped.emit(4)
	_map._view._at = 4.0
	var land := _map._view._land
	_add_place("far", 2.0)
	Content.changed.emit()
	is_true(_map._view._land == land and _map._view._at == 4.0, "nothing moves")
	is_true(not _map._next.disabled, "but there is a way on")


func test_a_download_is_shown_while_it_lasts() -> void:
	Content.downloader.progressed.emit(pack("far", 1), 0.5)
	is_true(_map._download.visible and _map._status.visible, "on its way")
	equal(_map._download.value, 0.5)
	Content.downloader.rested.emit(true)
	is_true(not _map._download.visible and not _map._status.visible, "done")
