class_name TrickRow
extends PanelContainer
## Something the player can pay for to win guests back from the rival.

signal played

var _trick: Dictionary


func _ready() -> void:
	%Play.pressed.connect(played.emit)
	Progress.changed.connect(_refresh)


func show_trick(trick: Dictionary) -> void:
	_trick = trick
	%Title.text = trick.name
	%Note.text = trick.note
	_refresh()


func _refresh() -> void:
	var price := Street.price_of(_trick, Progress.stars.size())
	%Play.text = "%d ج" % price
	%Play.disabled = price > Progress.money or not Progress.street.can_play_trick()
