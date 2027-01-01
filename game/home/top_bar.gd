class_name TopBar
extends HBoxContainer
## The player's money and stars, and the way to the settings.

signal settings_opened


func _ready() -> void:
	%Settings.pressed.connect(settings_opened.emit)
	Progress.changed.connect(refresh)
	refresh()


func refresh() -> void:
	%Money.text = "%d ج" % Progress.money
	%Stars.text = str(Progress.all_stars())
