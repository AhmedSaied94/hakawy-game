extends TestCase

const FILE := "user://test_settings.json"
const SETTINGS := preload("res://engine/settings.gd")

var _settings: Node = SETTINGS.new()


func _init() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
	_settings._file = FILE


func _exit_tree() -> void:
	for setting in ["sounds", "music", "voices", "vibration"]:
		_settings._on[setting] = true
	_settings._apply()
	_settings.free()


func _is_mute(bus: StringName) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))


func test_each_switch_silences_only_its_own_sounds() -> void:
	_settings.turn("music", false)
	is_true(_is_mute(&"Music") and not _is_mute(&"Sounds"), "only the music is off")
	_settings.turn("sounds", false)
	is_true(_is_mute(&"Sounds"), "now the sounds too")
	_settings.turn("music", true)
	is_true(not _is_mute(&"Music"), "and the music is back")


func test_a_pattern_takes_the_place_of_the_one_before() -> void:
	add_child(_settings)
	_settings.buzz(Feel.WIN)
	var first: Tween = _settings._pushes
	_settings.buzz(Feel.TAP)
	is_true(not first.is_valid() and _settings._pushes.is_valid(), "only the new one goes on")
	_settings.turn("vibration", false)
	var last: Tween = _settings._pushes
	_settings.buzz(Feel.CRASH)
	is_true(_settings._pushes == last, "nothing when it is turned off")
	remove_child(_settings)


func test_settings_survive_a_restart() -> void:
	_settings.turn("vibration", false)
	var again: Node = SETTINGS.new()
	again._file = FILE
	again.restore()
	is_true(not again.is_on("vibration") and again.is_on("sounds"), "only vibration is off")
	again.free()


func test_a_damaged_file_leaves_everything_on() -> void:
	expects_errors = true
	for text: String in ["", "{", "[]", '{"music": "no", "sounds": 0}']:
		FileAccess.open(FILE, FileAccess.WRITE).store_string(text)
		_settings.restore()
		is_true(_settings.is_on("music") and _settings.is_on("sounds"), text)
