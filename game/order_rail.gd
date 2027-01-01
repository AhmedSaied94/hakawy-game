class_name OrderRail
extends HBoxContainer
## The slips of everything the kitchen has to make, the oldest first.

var shift: Shift

## What the slips show now, to notice when they must change.
var _shown := ""


func _process(_delta: float) -> void:
	if shift == null:
		return
	var orders := shift.stove + shift.queue
	var wanted := ",".join(orders.map(func(order: DrinkOrder) -> String: return "%d:%s" % [order.guest_id, "+".join(order.drinks)]))
	if wanted != _shown or get_child_count() == 0:
		_shown = wanted
		_make_slips(orders)
	for slip: OrderTicket in get_children():
		var order: DrinkOrder = slip.get_meta(&"order", null)
		if order and not slip.is_queued_for_deletion():
			slip.is_brewing = shift.stove.has(order)
			slip.progress = order.progress()


func _make_slips(orders: Array) -> void:
	for slip in get_children():
		remove_child(slip)
		slip.queue_free()
	for order: DrinkOrder in orders:
		var counts: Dictionary[String, int] = {}
		for drink in order.drinks:
			counts[drink] = counts.get(drink, 0) + 1
		for drink in counts:
			var slip := OrderTicket.new()
			slip.drink = drink
			slip.count = counts[drink]
			slip.set_meta(&"order", order)
			add_child(slip)
