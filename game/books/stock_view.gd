class_name StockView
extends CloseUp
## The shelves of the store room.

const EYE := Vector3(0, 1.5, 6.4)
const LOOK_AT := Vector3(0, 1.06, 0)
const SEEN_WIDTH := 42.0
const ROOM := 3.5
## So many goods still fit in two, or in three, on a shelf.
const MOST_IN_PAIRS := 4
const MOST_IN_THREES := 6

var _things := Node3D.new()


func _ready() -> void:
	super()
	_world.add_child(StreetLight.new(false, 14.0))
	_put(_world, StockThings.shelves(), Vector3.ZERO)
	_world.add_child(_things)
	_look(EYE, LOOK_AT, SEEN_WIDTH)


## [param parts] is how full each of them is, from 0 to 1: good to part. [param goods] is from the packs.
func show_goods(parts: Dictionary[String, float], goods: Dictionary) -> void:
	for thing in _things.get_children():
		_things.remove_child(thing)
		thing.queue_free()
	var columns := 2 if parts.size() <= MOST_IN_PAIRS else 3 if parts.size() <= MOST_IN_THREES else 4
	var ids := parts.keys()
	for i in ids.size():
		var is_up := i < columns
		var in_row := columns if is_up else ids.size() - columns
		# The first one stands on the right.
		var x := ((in_row - 1) / 2.0 - i % columns) * ROOM / columns
		var at := Vector3(x, 0.04 + (StockThings.RISE if is_up else 0.0), 0)
		_put(_things, StockThings.holder(goods[ids[i]], parts[ids[i]]), at, 0.0, 0.92 if columns > 3 else 1.1)
