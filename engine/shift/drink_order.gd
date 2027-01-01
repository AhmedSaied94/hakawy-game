class_name DrinkOrder
extends RefCounted
## The drinks of one party on their way from the stove to the table.

var guest_id := 0
var drinks: PackedStringArray = []
## Poured by the player: see [method Shift.pour].
var wants_perfect := false
var is_perfect := false
var time_left := 0.0
var time_total := 0.0


func progress() -> float:
	return 1.0 - time_left / time_total if time_total > 0.0 else 0.0


func copy() -> DrinkOrder:
	var twin := DrinkOrder.new()
	twin.guest_id = guest_id
	twin.drinks = drinks.duplicate()
	twin.wants_perfect = wants_perfect
	return twin
