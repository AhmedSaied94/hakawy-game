class_name PartyPlan
extends RefCounted
## A big night that somebody booked: what they pay, and what the player prepared for them.
##
## The party itself and its acts come from the packs: "parties" and "acts" in [PackContent].

const ROUNDED_TO := 5.0
## Half of the price is paid at once. The acts are paid out of it.
const DEPOSIT := 0.5
const MOST_ACTS := 2
## What is added to the rest of the price for a night nobody will forget, and the part of the
## deposit that goes back after a bad one.
const PRAISE := 0.15
const PAID_BACK := 0.4

var id := ""
var price := 0
## Ids of the acts and the extras, in the order they were chosen.
var picks: Array[String] = []
## Did the player finish choosing?
var is_ready := false


static func rounded(amount: float) -> int:
	return int(maxf(ROUNDED_TO, snappedf(amount, ROUNDED_TO)))


func deposit() -> int:
	return rounded(price * DEPOSIT)


## What the host pays at the end of a night with this many stars. It is less than nothing when
## they want some of their money back.
func rest(stars: int) -> int:
	if stars == 0:
		return -rounded(deposit() * PAID_BACK)
	return price - deposit() + (rounded(price * PRAISE) if stars == 3 else 0)


func cost_of(act: Dictionary) -> int:
	return rounded(price * act.part)


## What the player keeps of the deposit.
func left(acts: Dictionary) -> int:
	var spent := 0
	for pick in picks:
		spent += cost_of(acts.get(pick, {"part": 0.0}))
	return deposit() - spent


func can_add(pick: String, acts: Dictionary) -> bool:
	if picks.has(pick) or cost_of(acts[pick]) > left(acts):
		return false
	return not _needs_place(acts[pick]) or picks.filter(func(other: String) -> bool:
		return _needs_place(acts.get(other, {"is_extra": true}))).size() < MOST_ACTS


## There is room for one on each side of the stage. An extra without people is on the stage itself
## or all over the café.
func _needs_place(act: Dictionary) -> bool:
	return act.has("people") or not act.get("is_extra", false)


## Chosen acts that come one after the other. The extras are there the whole night.
func performers(acts: Dictionary) -> Array[String]:
	return picks.filter(func(pick: String) -> bool: return acts.has(pick) and not acts[pick].get("is_extra", false))


func to_json() -> Dictionary:
	return {"id": id, "price": price, "picks": picks, "is_ready": is_ready}


## Null if nothing that makes sense was saved.
static func from_json(data: Variant) -> PartyPlan:
	if data is not Dictionary or data.get("id") is not String or data.get("price") is not float or data.price < 0:
		return null
	var plan := PartyPlan.new()
	plan.id = data.id
	plan.price = int(data.price)
	plan.is_ready = data.get("is_ready") is bool and data.is_ready
	var picks: Variant = data.get("picks")
	for pick: Variant in (picks if picks is Array else []):
		if pick is String and not plan.picks.has(pick):
			plan.picks.append(pick)
	return plan
