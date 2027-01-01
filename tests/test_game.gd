extends TestCase
## The way between the screens, and back.

const GAME := preload("res://game/game.tscn")

var _game: Control


func _enter_tree() -> void:
	# The shutter is up already.
	HomeScreen._was_opened = true
	_game = GAME.instantiate()
	add_child(_game)


func _settings_are_open() -> bool:
	return _game._settings != null


func test_back_closes_the_settings_first() -> void:
	_game._screen.settings_opened.emit()
	is_true(_settings_are_open(), "the gear opens the settings")
	_game.show_settings()
	_game.go_back()
	is_true(not _settings_are_open(), "back closes them")
	is_true(_game._screen is HomeScreen, "the home screen is still there")


func test_settings_have_no_way_out_of_a_night() -> void:
	_game.show_settings()
	for hidden: String in ["%Again", "%Leave", "%Goal"]:
		is_true(not _game._settings.get_node(hidden).visible, hidden)


func test_back_goes_to_where_the_player_was() -> void:
	_game._screen.night_chosen.emit("cairo-01")
	is_true(_game._screen is StoryScreen, "a story")
	_game.go_back()
	is_true(_game._screen is HomeScreen, "home")
	_game._screen.map_opened.emit()
	_game._screen.shop_opened.emit()
	_game._screen.left.emit()
	is_true(_game._screen is MapScreen, "from the shop to the map")
	_game.go_back()
	is_true(_game._screen is HomeScreen, "and home")


func test_only_rooms_have_the_old_wall() -> void:
	for place: Array in [[_game.show_home, false], [_game.show_map, false], [_game.show_shop, true],
			[_game.show_story.bind("cairo-01"), true]]:
		place[0].call()
		equal(_game._wall.visible, place[1], String(_game._screen.name))


func test_the_radio_lies_over_everything() -> void:
	_game.show_settings()
	_game._settings.radio_opened.emit()
	equal(Sounds._place, "radio")
	var radio: RadioScreen = _game._radio
	_game.show_radio()
	is_true(_game._radio == radio, "only one")
	_game.go_back()
	is_true(_game._radio == null and _settings_are_open(), "back to the settings")
	equal(Sounds._place, "map")


func test_back_stops_a_night_and_then_goes_on() -> void:
	_game.show_shift(0, "cairo-01")
	var screen: ShiftScreen = _game._screen
	_game.go_back()
	is_true(screen._pause != null and _game._screen == screen, "the night waits")
	_game.go_back()
	is_true(screen._pause == null, "and goes on")


func test_the_radio_in_the_cafe_stops_the_night() -> void:
	_game.show_shift(0, "cairo-01")
	var screen: ShiftScreen = _game._screen
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	await get_tree().process_frame
	tap.position = screen._cafe.to_view(CafeRoom.RADIO_AT)
	screen._cafe._gui_input(tap)
	is_true(screen._radio != null and screen._pause != null, "it opens, and the night waits")
	screen._radio.left.emit()
	is_true(screen._radio == null and screen._pause == null, "the night goes on")
	equal(Sounds._place, "shift")
	screen._cafe._gui_input(tap)
	_game.go_back()
	is_true(screen._radio == null and screen._pause == null, "also with the back button")
	screen.pause()
	screen._pause.radio_opened.emit()
	_game.go_back()
	is_true(screen._radio == null and screen._pause != null, "from the pause back to the pause")


func test_a_phone_call_stops_the_night() -> void:
	_game.show_shift(0, "cairo-01")
	_game._notification(NOTIFICATION_APPLICATION_PAUSED)
	is_true(_game._screen._pause != null, "the night waits")
