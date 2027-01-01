extends TestCase
## The way between the screens, and back.

const GAME := preload("res://game/game.tscn")

var _game: Control


func _enter_tree() -> void:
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
	is_true(_game._screen is MapScreen, "the map is still there")


func test_settings_have_no_way_out_of_a_night() -> void:
	_game.show_settings()
	for hidden: String in ["%Again", "%Leave", "%Goal"]:
		is_true(not _game._settings.get_node(hidden).visible, hidden)


func test_back_goes_from_a_story_to_the_map() -> void:
	_game.show_story("cairo-01")
	_game.go_back()
	is_true(_game._screen is MapScreen, "the map")


func test_back_stops_a_night_and_then_goes_on() -> void:
	_game.show_shift(0, "cairo-01")
	var screen: ShiftScreen = _game._screen
	_game.go_back()
	is_true(screen._pause != null and _game._screen == screen, "the night waits")
	_game.go_back()
	is_true(screen._pause == null, "and goes on")


func test_a_phone_call_stops_the_night() -> void:
	_game.show_shift(0, "cairo-01")
	_game._notification(NOTIFICATION_APPLICATION_PAUSED)
	is_true(_game._screen._pause != null, "the night waits")
