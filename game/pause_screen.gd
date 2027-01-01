class_name PauseScreen
extends Control
## Lies over everything: the settings and, during a night, the way out of it.

signal resumed
signal again
signal left
signal radio_opened

## What the night asks for. Without it this is just the settings.
var goal := ""
## At somebody's big night their song is heard and not the radio.
var has_radio := true


func _ready() -> void:
	%Resume.pressed.connect(resumed.emit)
	%Again.pressed.connect(again.emit)
	%Leave.pressed.connect(left.emit)
	%Radio.pressed.connect(radio_opened.emit)
	%Radio.visible = has_radio
	for row: WallSwitch in %Switches.get_children():
		row.button_pressed = Settings.is_on(row.name)
		row.toggled.connect(func(on: bool) -> void: Settings.turn(row.name, on))
	%Again.visible = goal != ""
	%Leave.visible = goal != ""
	%Goal.visible = goal != ""
	%Goal.text = goal
	if goal.is_empty():
		%Title.text = "الإعدادات"
		%Resume.text = "تمام"
