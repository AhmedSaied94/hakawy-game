class_name TradeDesk
## What lies on the desk, or hangs on the wall behind it, while one of the later pages of the ledger
## is open. See [DeskView] and [TradeThings].


class Scene:
	## [[thing, where, turned by, how large], ...]
	var things: Array[Array] = []
	var eye := Vector3(0, 2.15, 5.4)
	var look_at := Vector3(0, 0.6, -0.05)
	## Degrees from side to side.
	var width := 40.0
	var lamp_at := Vector3(0, 0, -1.02)
	## It would stand in front of whatever hangs on the wall.
	var has_lamp := true

	func put(thing: Node3D, at: Vector3, turn := 0.0, zoom := 1.0) -> void:
		things.append([thing, at, turn, zoom])


const ON_THE_WALL := Vector3(0, 0.62, -1.4)
const CALENDAR_AT := Vector3(-1.3, 0.84, -1.4)
const GAP := 0.98
const SMALL_GAP := 0.86
const CLUB_WIDTH := 1.5


## A glass of tea for everybody who works here: [[name, mood], ...].
static func crew(people: Array, nights: int, full: float) -> Scene:
	var scene := Scene.new()
	scene.width = 42.4
	scene.put(DeskThings.calendar(nights), CALENDAR_AT, 0.0, 0.86)
	scene.put(MoneyThings.cash_box(full), Vector3(1.45, 0, -0.72), -0.2, 0.86)
	var is_full := people.size() > 3
	for i in people.size():
		# The first one stands on the right, like the first line of the page.
		var x := ((people.size() - 1) / 2.0 - i) * (SMALL_GAP if is_full else GAP)
		scene.put(TradeThings.mood_glass(people[i][0], people[i][1]), Vector3(x, 0, 0.56), 0.0, 1.14 if is_full else 1.38)
	return scene


static func prices(rows: Array, full: float) -> Scene:
	var scene := _before_the_wall(full)
	scene.put(TradeThings.price_board(rows), ON_THE_WALL)
	return scene


static func branches(towns: PackedStringArray, full: float) -> Scene:
	var scene := _before_the_wall(full)
	scene.put(TradeThings.key_board(towns), ON_THE_WALL, 0.0, 0.98)
	return scene


## [param members] is [[name, is it us], ...] in the order in which they take the pot, and [param week]
## how many of them had it already.
static func club(members: Array, week: int, nights: int) -> Scene:
	var scene := Scene.new()
	scene.eye = Vector3(0, 2.7, 5.2)
	scene.look_at = Vector3(0, 0.5, -0.05)
	scene.width = 37.8
	scene.lamp_at = Vector3(1.35, 0, -1.02)
	scene.put(DeskThings.calendar(nights), Vector3(-1.5, 0.84, -1.4), 0.0, 0.8)
	scene.put(TradeThings.brass_tray(), Vector3(0, 0.01, -0.3), 0.0, 1.05)
	scene.put(TradeThings.club_tin(0.5 if members else 0.0), Vector3(0, 0.05, -0.34))
	var half := (members.size() - 1) / 2.0
	for i in members.size():
		var place := (half - i) / maxf(half, 1.0)
		var is_next := i == week
		var at := Vector3(place * CLUB_WIDTH, 0, 0.86 - 0.5 * place * place + (0.16 if is_next else 0.0))
		scene.put(TradeThings.club_envelope(members[i][0], members[i][1], i < week, is_next), at, place * 0.5, 1.12 if is_next else 0.94)
	return scene


## [param rows] as in [method TradeThings.notebook].
static func debts(rows: Array, nights: int, full: float) -> Scene:
	var scene := Scene.new()
	scene.eye = Vector3(0, 3.5, 4.6)
	scene.look_at = Vector3(0, 0.42, 0.06)
	scene.width = 36.7
	scene.put(TradeThings.notebook(rows), Vector3(0, 0.012, 0.46), 0.04, 1.18)
	scene.put(TradeThings.pencil(), Vector3(1.28, 0.012, 0.95), 1.5, 1.15)
	scene.put(MoneyThings.cash_box(full), Vector3(1.5, 0, -0.66), -0.2, 0.86)
	scene.put(Furniture.tray_of_tea(1), Vector3(-1.42, 0.02, 0.1), 0.0, 0.9)
	scene.put(DeskThings.calendar(nights), CALENDAR_AT, 0.0, 0.86)
	return scene


static func _before_the_wall(full: float) -> Scene:
	var scene := Scene.new()
	scene.eye = Vector3(0, 1.95, 5.2)
	scene.look_at = Vector3(0, 1.66, -1.2)
	scene.width = 34.4
	scene.has_lamp = false
	scene.put(MoneyThings.cash_box(full), Vector3(1.75, 0, 0.1), -0.3, 0.8)
	scene.put(Furniture.tray_of_tea(1), Vector3(-1.7, 0.02, 0.35), 0.0, 0.9)
	return scene
