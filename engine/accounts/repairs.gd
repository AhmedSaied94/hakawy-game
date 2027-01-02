class_name Repairs
extends RefCounted
## Things from the shop break now and then. Until somebody mends them they are one level worse.

const REST := 9
const CHANCE := 0.3

## Ids of the shop that are broken, each with a 1.
var broken: Dictionary[String, int] = {}
var last := 0


## What breaks after this evening: an id of [param devices] of the packs, or nothing. One broken thing
## at a time is enough.
func next(devices: Dictionary, upgrades: Dictionary, evenings: int, luck: RandomNumberGenerator) -> String:
	if broken or evenings - last < REST or luck.randf() > CHANCE:
		return ""
	var here := devices.keys().filter(func(id: String) -> bool: return upgrades.get(id, 0) > 0)
	return here[luck.randi_range(0, here.size() - 1)] if here else ""


func to_json() -> Dictionary:
	return {"broken": broken, "last": last}


func read(data: Dictionary) -> void:
	SavedNumbers.take(data.get("broken"), broken, 1, 1)
	last = SavedNumbers.one(data, "last")
