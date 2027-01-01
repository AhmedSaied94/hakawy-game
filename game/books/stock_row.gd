class_name StockRow
extends PanelContainer
## One good in the store room: how much is left, and what it costs to fill it up.

signal bought


func _ready() -> void:
	%Buy.pressed.connect(bought.emit)


## [param night] is how much of it a night uses, and [param price] what the missing part costs, or nothing.
func show_good(good: Dictionary, amount: int, room: int, night: int, price: int) -> void:
	var is_short := amount < night
	theme_type_variation = &"PickedRow" if is_short else &"BoardRow"
	%Name.text = good.name
	%Note.text = "%sفاضل %d من %d، والليلة بتاخد %d" % ["ناقص! " if is_short else "", amount, room, night]
	%Buy.text = "زوّد، %d ج" % price if price else "كفاية"
	%Buy.disabled = price == 0 or price > Progress.money
