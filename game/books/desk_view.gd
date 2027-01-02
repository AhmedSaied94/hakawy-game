class_name DeskView
extends CloseUp
## The desk where the accounts of the café are kept: the ledger, the cash box, and the envelopes.

const EYE := Vector3(0, 3.15, 5.6)
const LOOK_AT := Vector3(0, 0.76, -0.12)
const SEEN_WIDTH := 40.0
const PAYDAY_EYE := Vector3(0, 2.7, 5.5)
const PAYDAY_LOOK_AT := Vector3(0, 0.78, -0.1)
const LAMP_AT := Vector3(0.28, 0, -1.0)
## A cash box with this much money in it is full.
const FULL_BOX := 5000.0
const BILLS_A_NIGHT := 2
const PEOPLE_GAP := 0.82
## The stamp comes down on an envelope.
const STAMP_FROM := 2.4
const STAMP_TIME := 0.16

var _things := Node3D.new()
var _lamp := DeskThings.lamp()
var _paid: PackedStringArray = []


func _ready() -> void:
	super()
	var is_night := StreetLight.is_night_now()
	var light := StreetLight.new(is_night, 14.0)
	light.rotation.y = -0.4
	_world.add_child(light)
	_world.add_child(_glow(is_night))
	_put(_world, DeskThings.desk(), Vector3.ZERO)
	_put(_world, _lamp, LAMP_AT, -0.1, 0.95)
	_world.add_child(_things)


## An ordinary evening. The ledger is open at [param book], or at the week of today.
func show_evening(accounts: Accounts, facts: Dictionary, money: int, book := accounts.book) -> void:
	_clear()
	_look(EYE, LOOK_AT, SEEN_WIDTH)
	_put(_things, OpenLedger.new(book), Vector3(0, 0.012, 0.58), 0.0, 1.06)
	_put(_things, MoneyThings.cash_box(fullness(money)), Vector3(1.22, 0, -0.62), -0.16, 0.98)
	_put(_things, DeskThings.calendar(accounts.nights_to_payday()), Vector3(-1.14, 0.84, -1.4), 0.0, 0.94)
	if accounts.counts(Accounts.RENT):
		_put(_things, _rent(accounts, facts), Vector3(-1.26, 0, -0.5), 0.26)
	if accounts.counts(Accounts.BILLS):
		_put(_things, DeskThings.spike(accounts.days * BILLS_A_NIGHT), Vector3(-0.34, 0, -0.72), 0.2, 0.95)
	_put(_things, DeskThings.ink_pad(), Vector3(1.72, 0, 0.28), -0.4, 0.8)
	_put(_things, DeskThings.stamp(), Vector3(1.5, 0, 0.62), 0.0, 0.9)
	_put(_things, DeskThings.inkwell(), Vector3(-1.5, 0, 0.22), 0.2, 0.85)
	_put(_things, DeskThings.pen(), Vector3(-1.5, 0, 0.82), -0.4, 0.9)
	_put(_things, Furniture.tray_of_tea(1), Vector3(1.62, 0.02, 1.02), 2.4, 0.85)


## The evening everybody is paid. [param paid] has the ids of what the player is going to pay.
func show_payday(list: Array[Payday.Due], paid: PackedStringArray, accounts: Accounts, facts: Dictionary, money: int) -> void:
	_clear()
	_look(PAYDAY_EYE, PAYDAY_LOOK_AT, SEEN_WIDTH)
	_put(_things, DeskThings.calendar(0), Vector3(-1.14, 0.84, -1.4), 0.0, 0.94)
	_put(_things, MoneyThings.cash_box(fullness(money)), Vector3(1.2, 0, -0.5), -0.16, 1.1)
	_put(_things, DeskThings.ink_pad(), Vector3(1.56, 0, 0.84), -0.4, 0.85)
	_put(_things, DeskThings.stamp(), Vector3(1.36, 0, 1.2))
	var workers := list.filter(func(due: Payday.Due) -> bool: return facts.workers.has(due.id))
	for i in workers.size():
		var place: float = i - (workers.size() - 1) / 2.0
		# The first one stands on the right, like the first line of the list.
		var at := Vector3(-place * PEOPLE_GAP - 0.1, 0, 0.78)
		_put(_things, _wage(workers[i], paid.has(workers[i].id)), at, -0.05 * place, 1.22)
	for due in list:
		if due.id == Accounts.RENT:
			var envelope := MoneyThings.rent(1.0, _landlord(facts)) if paid.has(due.id) else _rent(accounts, facts)
			_put(_things, envelope, Vector3(-1.22, 0, -0.28), 0.22, 1.05)
		elif due.id == Accounts.BILLS:
			_put(_things, DeskThings.spike(8 if paid.has(due.id) else 2), Vector3(-0.34, 0, -0.5), 0.2)
		elif due.id == Accounts.CLUB:
			_put(_things, TradeThings.club_tin(0.5 if paid.has(due.id) else 0.0), Vector3(0.42, 0, -0.35), 0.1, 0.62)
	_paid = paid


## One of the later pages of the ledger.
func show_scene(scene: TradeDesk.Scene) -> void:
	_clear()
	_look(scene.eye, scene.look_at, scene.width)
	_lamp.position = scene.lamp_at
	_lamp.visible = scene.has_lamp
	for entry in scene.things:
		_put(_things, entry[0], entry[1], entry[2], entry[3])


## How full the cash box looks, from 0 to 1.
static func fullness(money: int) -> float:
	return sqrt(clampf(money / FULL_BOX, 0.0, 1.0))


func _clear() -> void:
	_lamp.position = LAMP_AT
	_lamp.visible = true
	for thing in _things.get_children():
		_things.remove_child(thing)
		thing.queue_free()


func _rent(accounts: Accounts, facts: Dictionary) -> Node3D:
	return MoneyThings.rent(float(accounts.saved) / maxi(1, accounts.rent(facts)), _landlord(facts))


func _landlord(facts: Dictionary) -> String:
	return Content.person_name(facts.rent.who)


func _wage(due: Payday.Due, is_paid: bool) -> Node3D:
	var thing := MoneyThings.wage(due.name, is_paid)
	if is_paid and not _paid.has(due.id):
		var seal: Node3D = thing.get_node("Seal")
		seal.scale = Vector3.ONE * STAMP_FROM
		create_tween().tween_property(seal, "scale", Vector3.ONE, STAMP_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	return thing


## What the lamp on the desk shines on.
func _glow(is_night: bool) -> OmniLight3D:
	var glow := OmniLight3D.new()
	glow.position = LAMP_AT + Vector3(0, 0.8, 0.6)
	glow.light_color = Color("ffc98a")
	glow.light_energy = 1.3 if is_night else 0.5
	glow.omni_range = 4.0
	return glow
