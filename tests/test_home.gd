extends TestCase
## The start of the game: the shutter, the people, and the next night.

const HOME := preload("res://game/home/home_screen.tscn")
const STEP := 0.05

var _home: HomeScreen


func _enter_tree() -> void:
	Progress._file = "user://test_home.json"
	Progress.stars.clear()
	Progress.seen.clear()
	Progress.bookings.plan = null
	Settings._file = "user://test_home_settings.json"
	Settings.radio_choice = ""


func _open(is_first: bool) -> void:
	HomeScreen._was_opened = not is_first
	_home = HOME.instantiate()
	add_child(_home)


func _wait_for(what: Callable, seconds := 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not what.call():
		await get_tree().process_frame
	return what.call()


func test_the_shutter_rolls_up_only_once() -> void:
	_open(true)
	is_true(_home.is_opening() and not _home._frame.visible, "it is down")
	equal(_home._view._shutter.lifted, 0.0)
	is_true(await _wait_for(func() -> bool: return not _home.is_opening()), "it goes up")
	is_true(_home._frame.visible, "then the signs are there")
	equal(_home._view._back, 1.0)
	_home.free()
	_open(HomeScreen._was_opened == false)
	is_true(not _home.is_opening() and _home._frame.visible, "the next time it is up already")


func test_a_tap_opens_at_once() -> void:
	_open(true)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	_home._view._gui_input(tap)
	is_true(not _home.is_opening() and _home._frame.visible, "open")
	var radio := [false]
	_home.radio_opened.connect(func() -> void: radio[0] = true)
	await get_tree().process_frame
	tap.position = _home._view._on_screen(_home._view._radio.global_position)
	_home._view._gui_input(tap)
	is_true(radio[0], "and the radio can be tapped")


func test_everybody_comes() -> void:
	_open(false)
	var view := _home._view
	is_true(await _wait_for(func() -> bool: return view._people.size() == view._names.size()), "all are there")
	for i in view._names.size():
		is_true(view._people[view._names[i]].position.is_equal_approx(HomeView._spot(i)), view._names[i])


func test_nobody_stays_behind_after_a_tap() -> void:
	for after: float in [0.2, 1.0]:
		_open(true)
		var view := _home._view
		await _wait_for(func() -> bool: return view._people.size() == view._names.size())
		await get_tree().create_timer(after).timeout
		view.skip()
		for i in view._names.size():
			is_true(view._people[view._names[i]].position.is_equal_approx(HomeView._spot(i)), "%s after %s" % [view._names[i], after])
		is_true(view._people.waiter.carried.visible, "with the tray")
		_home.free()


func test_everybody_comes_only_once() -> void:
	var guests: Array = Content.all.street.guests
	Content.all.street.guests = ["waiter", "regular", "regular", "boss"]
	_open(false)
	var view := _home._view
	equal(view._names, PackedStringArray(["waiter", "boss", "regular"]))
	await _wait_for(func() -> bool: return view._people.size() == 3)
	var before := view.get_child_count()
	for i in 5:
		await get_tree().process_frame
	equal(view.get_child_count(), before, "and nobody comes again:")
	Content.all.street.guests = guests


func test_it_leads_to_the_next_night() -> void:
	_open(false)
	var chosen := [""]
	_home.night_chosen.connect(func(id: String) -> void: chosen[0] = id)
	_home.get_node("%Play").pressed.emit()
	equal(chosen[0], "cairo-01")
	for id in Content.all.all_nights():
		Progress.stars[id] = 1
	_home.refresh()
	_home.get_node("%Play").pressed.emit()
	equal(chosen[0], "cairo-12", "after the last one it stays there:")
	equal(_home.get_node("%Play").text, "تاني")


func test_journey() -> void:
	equal(Journey.next_night(), "cairo-01")
	equal(Journey.newest_won_night(), "cairo-01")
	Progress.stars["cairo-01"] = 1
	Progress.stars["cairo-02"] = 1
	equal(Journey.next_night(), "cairo-03")
	equal(Journey.newest_won_night(), "cairo-02")
	equal(Journey.newest_place(), "cairo")
	equal(Journey.place_before("cairo"), "")


func test_the_picture_before_the_game_is_the_shutter() -> void:
	var path: String = ProjectSettings.get_setting("application/boot_splash/image")
	_open(true)
	equal(_home.get_node("%Splash").texture.resource_path, path)
	equal(ProjectSettings.get_setting("application/boot_splash/stretch_mode"), 4, "it covers the screen like the view does:")
