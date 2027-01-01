extends Node
## What the player chose for sound and touch. Autoloaded as Settings.

const FILE := "user://settings.json"
## A setting to the audio bus it silences.
const BUSES: Dictionary[String, StringName] = {"sounds": &"Sounds", "music": &"Music", "voices": &"Voices"}

## What is on. Use [method is_on] and [method turn].
var _on: Dictionary[String, bool] = {"sounds": true, "music": true, "voices": true, "vibration": true}
var _file := FILE


func _ready() -> void:
	restore()


func is_on(setting: String) -> bool:
	return _on[setting]


func turn(setting: String, on: bool) -> void:
	_on[setting] = on
	_apply()
	save()


## A short buzz in the hand, on phones.
func buzz(milliseconds: int) -> void:
	if _on.vibration:
		Input.vibrate_handheld(milliseconds)


func save() -> void:
	var file := FileAccess.open(_file, FileAccess.WRITE)
	if file == null:
		push_error("Cannot save the settings: " + error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(_on))


func restore() -> void:
	if FileAccess.file_exists(_file):
		var data: Variant = PackFiles.parse(FileAccess.get_file_as_bytes(_file))
		for setting in _on:
			if data is Dictionary and data.get(setting) is bool:
				_on[setting] = data[setting]
	_apply()


func _apply() -> void:
	for setting in BUSES:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(BUSES[setting]), not _on[setting])
