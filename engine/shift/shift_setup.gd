class_name ShiftSetup
extends RefCounted
## Everything a shift needs to know before the door opens.
##
## Comes from a night in a pack, the player's choice, and how often the night was lost.

## Losing a night makes it a little easier, up to this many times.
const MAX_HELP := 4
## Part of the goal for each kind that gets smaller when a night was lost.
const HELP_STEP := 0.1
## The same for the drum: beginners lose those nights the most.
const DRUM_HELP_STEP := 0.2

## Effects that are multiplied. All others are added.
const TIMES: Array[String] = ["patience", "gap", "tips", "young_tips", "brewing"]

## The newest night that was won is what a party is like, but longer and with calmer guests.
const PARTY_SECONDS := 100.0
const PARTY_PATIENCE := 1.35
const PARTY_GROUPS := 0.85
## The stage needs room.
const PARTY_TABLES := 6

var seconds := 80.0
var tables := 3
## Average seconds between two parties.
var gap := 4.6
## Times the usual patience.
var patience := 1.0
## How often people come with friends, from 0 to 1.
var groups := 0.6
## Two busy stretches during the shift.
var rush := false
## Orders on the stove at one time.
var stoves := 1
## Orders the waiter can carry.
var tray := 2
## Times the usual time on the stove.
var brewing := 1.0
## How often a party orders again, from 0 to 1.
var rounds := 0.35
## How often an order must be poured by hand.
var perfect := 0.0
## The best run of orders and the joy that earn a star each.
var combo := 8
var happy := 80
var tips := 1.0
var young_tips := 1.0
## The second waiter and the cashier, from 0 to 3. See [Shift].
var helper := 0
var cashier := 0
## Added to the waiter's speed: 0.15 is 15% faster.
var speed := 0.0
## A power cut is easier to bear.
var torch := false
## Money that goes out or comes in when the night ends.
var cost := 0
var bonus := 0
var fame := 0

var goal_kind := "serve"
var goal_count := 1
## The most guests that may walk out, or -1 if it does not matter.
var lost_max := -1
var goal_text := ""
## What a "sell" goal counts.
var goal_drink := ""

var menu: PackedStringArray = []
## What the player learned to make, and offers everywhere beside the menu of the night.
var recipes: PackedStringArray = []
var people: PackedStringArray = []
## Who is on the stage of a big night or performs tonight, and so is at no table.
var on_stage: PackedStringArray = []
## Who performs on an ordinary night, in front of the counter: [{act, at}], earliest first.
var shows: Array = []
## What guests say to each other meanwhile: [{at, talk}], earliest first. See [SmallTalk].
var chats: Array = []
## [{kind, at}], earliest first.
var events: Array = []
var vip: Dictionary = {}
## What the player bought and can see in the café: its look to its level.
var looks: Dictionary[String, int] = {}
## Decoration the player bought, as named in the packs.
var things: Array[String] = []


## The number of the player's answer before the night.
var choice := 0
## What was agreed on with whoever booked the café for a big night, or null.
var plan: PartyPlan
## What the drinks are made of, or null as long as the player does not buy it.
var pantry: Pantry
## What the drinks cost here, or null as long as they cost what the packs say.
var prices: PriceList
## The bills were not paid: the lamps are weak.
var is_dim := false
## The guests pay nothing for what they drink.
var is_on_the_house := false
## Facts about the drinks and the people, from the packs.
var content: PackContent

## Everything from the shop that helps, to its level.
var _bought: Dictionary[String, int] = {}


## [param choice] is the number of the player's answer, [param losses] how often in a row
## this night was lost, [param owned] the level of everything bought in the shop.
static func from_night(night: Dictionary, choice: int, from: PackContent, losses := 0, owned: Dictionary[String, int] = {}) -> ShiftSetup:
	var setup := ShiftSetup.new()
	setup.content = from
	setup.choice = choice
	setup._read_shift(night.shift)
	setup._keep_from_tables(setup.shows.map(func(show: Dictionary) -> String: return show.act))
	setup._read_goal(night.goal)
	setup._use_upgrades(owned)
	setup._apply(night.choices[choice].effect)
	setup._help(mini(losses, MAX_HELP))
	return setup


## A big night. [param night] says how busy the café is: the newest one that was won.
static func from_party(agreed: PartyPlan, night: Dictionary, from: PackContent, owned: Dictionary[String, int] = {}) -> ShiftSetup:
	var setup := ShiftSetup.new()
	setup.content = from
	setup.plan = agreed
	setup.is_on_the_house = true
	setup._read_shift(night.shift)
	setup.seconds = PARTY_SECONDS
	setup.patience *= PARTY_PATIENCE
	setup.groups = PARTY_GROUPS
	setup.perfect = 0.0
	setup.rush = false
	setup.vip = {}
	setup.events = []
	setup.shows = []
	setup.chats = []
	setup.goal_kind = "party"
	setup.goal_count = Party.STARS[0]
	setup.goal_text = "وصّل الهيصة لـ {n} قبل ما الليلة تخلص"
	setup._use_upgrades(owned)
	setup.tables = mini(setup.tables, PARTY_TABLES)
	setup._send_to_stage(from.parties[agreed.id])
	return setup


## The café without a night, for whoever only wants to look at it.
static func of_cafe(from: PackContent, owned: Dictionary[String, int]) -> ShiftSetup:
	var setup := ShiftSetup.new()
	setup.content = from
	setup._use_upgrades(owned)
	return setup


## What the books say: what is on the shelves, what the drinks cost, what is broken, and who was not
## paid. At a big night the owner brings the drinks.
func use_accounts(accounts: Accounts, known := 0) -> void:
	_apply(accounts.trouble(content.accounts))
	_send_home(accounts.late)
	for id in accounts.repairs.broken:
		if content.upgrades.has(id) and _bought.has(id):
			_take_back(content.upgrades[id].effect)
	if accounts.counts(Accounts.PRICES) and plan == null:
		prices = accounts.prices
		_apply(PriceList.effect(too_dear(prices, known)))
	is_dim = accounts.late.has(Accounts.BILLS)
	if accounts.counts(Accounts.STOCK) and plan == null:
		pantry = Pantry.new(content.accounts.goods, accounts.stock, StockRoom.room(looks.get("stage", 0)))


## How much more this list asks for the drinks of the night than the guests put up with.
func too_dear(list: PriceList, known: int) -> float:
	var asked := list.average(Array(menu) + Array(recipes), content.drinks, content.accounts.kinds)
	return asked - PriceList.bearable(looks.get("stage", 0), known)


## What one drink costs tonight.
func price_of(drink: String) -> int:
	var facts: Dictionary = content.drinks[drink]
	return prices.price_of(facts, content.accounts.kinds) if prices else int(facts.price)


## Who was hired and not paid does not come.
func _send_home(late: Dictionary[String, int]) -> void:
	var workers: Dictionary = content.accounts.get("workers", {})
	for id: String in workers:
		if late.has(id) and workers[id].has("job"):
			set(workers[id].job, 0)
			looks.erase(workers[id].job)


## Undoes one level of something that is broken.
func _take_back(effect: Dictionary) -> void:
	var undone := {}
	for key: String in effect:
		undone[key] = 1.0 / effect[key] if key in TIMES else -effect[key]
	_apply(undone)


## Leaves out how some of what the player bought looks. It helps all the same.
func put_away(upgrades: Array) -> void:
	for id: String in upgrades:
		var upgrade: Dictionary = content.upgrades.get(id, {})
		looks.erase(upgrade.get("look", ""))
		things.erase(upgrade.get("thing", ""))


## The goal in words, with the present numbers.
func goal_sentence() -> String:
	return goal_text.format({
		"n": goal_count,
		"orders": ArabicCount.of(goal_count, "طلب", "طلبين", "طلبات"),
		"drink": content.drinks.get(goal_drink, {}).get("name", ""),
		"guests": ArabicCount.of(goal_count, "زبون", "زبونين", "زباين"),
		"tables": ArabicCount.of(goal_count, "ترابيزة", "ترابيزتين", "ترابيزات"),
		"hits": ArabicCount.of(goal_count, "ضربة", "ضربتين", "ضربات"),
		"drinks": ArabicCount.of(goal_count, "مشروب", "مشروبين", "مشاريب"),
	})


func _send_to_stage(party: Dictionary) -> void:
	for host: Dictionary in party.hosts:
		on_stage.append(host.who)
	_keep_from_tables(plan.picks)
	if party.has("match"):
		for at in Party.QUARRELS_AT:
			events.append({"kind": "quarrel", "at": at * seconds})


## Nobody is at a table and performs at the same time.
func _keep_from_tables(performing: Array) -> void:
	for id: String in performing:
		on_stage.append_array(content.people_of_act(id))
	var others := Array(people).filter(func(name: String) -> bool: return not on_stage.has(name))
	# They may be the only ones who come to this place.
	if others:
		people = PackedStringArray(others)


func _read_shift(shift: Dictionary) -> void:
	for key in ["seconds", "gap", "patience", "groups", "rush", "perfect"]:
		set(key, shift[key])
	for key in ["tables", "stoves", "combo", "happy"]:
		set(key, int(shift[key]))
	menu = PackedStringArray(shift.menu)
	people = PackedStringArray(shift.people)
	events = shift.events.duplicate(true)
	shows = shift.get("shows", []).duplicate(true)
	chats = shift.get("chats", []).duplicate(true)
	for list: Array in [events, shows, chats]:
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	vip = shift.get("vip", {})


func _read_goal(goal: Dictionary) -> void:
	goal_kind = goal.kind
	goal_count = int(goal.count)
	goal_text = goal.text
	goal_drink = goal.get("drink", "")
	lost_max = int(goal.get("lost_max", -1))


func _use_upgrades(owned: Dictionary[String, int]) -> void:
	for id in owned:
		# The pack that sold it may be gone, or may sell fewer levels now.
		var upgrade: Dictionary = content.upgrades.get(id, {})
		var level := mini(owned[id], upgrade.get("prices", []).size())
		for i in level:
			_apply(upgrade.effect)
		if level == 0:
			continue
		_bought[id] = level
		if upgrade.has("look"):
			looks[upgrade.look] = level
		if upgrade.has("thing") and upgrade.thing not in things:
			things.append(upgrade.thing)
		if upgrade.has("adds"):
			recipes.append(upgrade.adds)


## What the player's choice changes, or one level of something bought.
func _apply(effect: Dictionary) -> void:
	for key in TIMES:
		set(key, get(key) * effect.get(key, 1.0))
	for key in ["seconds", "speed", "rounds"]:
		set(key, get(key) + effect.get(key, 0.0))
	for key in ["cost", "bonus", "fame", "stoves", "tables", "tray", "helper", "cashier"]:
		set(key, get(key) + int(effect.get(key, 0)))
	torch = torch or effect.get("torch", 0) > 0
	goal_count = maxi(1, roundi(_eased(effect.get("goal", 1.0))))


## The goal when it is [param part] as hard. More guests may leave, or they may wait longer.
func _eased(part: float) -> float:
	return goal_count / part if goal_kind in ["vip", "lost"] else goal_count * part


func _help(losses: int) -> void:
	patience *= 1.0 + 0.1 * losses
	match goal_kind:
		"vip":
			goal_count += 3 * losses
		"lost":
			goal_count += ceili(losses / 2.0)
		"perfect":
			goal_count = maxi(mini(2, goal_count), goal_count - losses)
		"drum":
			goal_count = maxi(1, roundi(goal_count * (1.0 - DRUM_HELP_STEP * losses)))
		_:
			goal_count = maxi(1, roundi(goal_count * (1.0 - HELP_STEP * losses)))
