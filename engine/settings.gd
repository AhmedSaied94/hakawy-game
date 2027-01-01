extends Node
## What the player chose for sound, touch and the radio. Autoloaded as Settings.

const FILE := "user://settings.json"
## A setting to the audio bus it silences.
const BUSES: Dictionary[String, StringName] = {"sounds": &"Sounds", "music": &"Music", "voices": &"Voices"}
## The knob of the radio, where its sound is as loud as it was made to be.
const RADIO_VOLUME := 0.7

var has_radio := true
## The id of a [Programme], or nothing to leave it to the café.
var radio_choice := ""
## From 0 to 1.
var radio_volume := RADIO_VOLUME

## What is on. Use [method is_on] and [method turn].
var _on: Dictionary[String, bool] = {"sounds": true, "music": true, "voices": true, "vibration": true}
var _file := FILE
var _pushes: Tween


func _ready() -> void:
	restore()


func is_on(setting: String) -> bool:
	return _on[setting]


func turn(setting: String, on: bool) -> void:
	_on[setting] = on
	_apply()
	save()


func choose_radio(is_on: bool, choice: String) -> void:
	has_radio = is_on
	radio_choice = choice
	# Whoever turns on the radio wants to hear it.
	if is_on and not _on.music:
		_on.music = true
		_apply()
	save()


## Something to feel in the hand, on phones. [param pattern] is milliseconds: a push, a rest, a
## push, and so on. It takes the place of the one before.
func buzz(pattern: PackedInt32Array) -> void:
	if not _on.vibration:
		return
	if _pushes:
		_pushes.kill()
	_pushes = create_tween()
	for i in pattern.size():
		if i % 2 == 0:
			_pushes.tween_callback(Input.vibrate_handheld.bind(pattern[i], 1.0))
		_pushes.tween_interval(pattern[i] / 1000.0)


func save() -> void:
	var file := FileAccess.open(_file, FileAccess.WRITE)
	if file == null:
		push_error("Cannot save the settings: " + error_string(FileAccess.get_open_error()))
		return
	var data: Dictionary = {"radio": has_radio, "radio_choice": radio_choice, "radio_volume": radio_volume}
	data.merge(_on)
	file.store_string(JSON.stringify(data))


func restore() -> void:
	if FileAccess.file_exists(_file):
		var data: Variant = PackFiles.parse(FileAccess.get_file_as_bytes(_file))
		if data is Dictionary:
			_read(data)
	_apply()


func _read(data: Dictionary) -> void:
	for setting in _on:
		if data.get(setting) is bool:
			_on[setting] = data[setting]
	if data.get("radio") is bool:
		has_radio = data.radio
	if data.get("radio_choice") is String:
		radio_choice = data.radio_choice
	if data.get("radio_volume") is float:
		radio_volume = clampf(data.radio_volume, 0.0, 1.0)


func _apply() -> void:
	for setting in BUSES:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(BUSES[setting]), not _on[setting])
