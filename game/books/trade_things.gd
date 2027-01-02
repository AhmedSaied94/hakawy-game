class_name TradeThings
## What the later chapters of the books bring along: a glass for everybody's mood, the board with the
## prices, the tin of the savings club, the notebook of debts, and the keys of the branches.

const PLATE_INK := Color("1f3358")
const GOLD_INK := Color("f2cf7c")
const CREAM_INK := Color("f6e7c6")
const TEA := Color("8f3f20")
const MINT := Color("3f7a35")
const OURS := Color("9db487")
const NAME_PLATE := Vector2(0.62, 0.31)
## The place of the knob for the cheapest price, and the step to the next dearer one.
const RAIL_BEGINS := 0.38
const RAIL_STEP := -0.48
const ROW_STEP := 0.29
const CLUB_ENVELOPE := Vector2(0.56, 0.36)
const LEANING := -0.18
const NOTE_STEP := 0.3
const HOOK_STEP := 0.53
const HOOK_ROWS := 0.82
const CHIPS := 7
const FEW_HOOKS := 12
## There are never more hooks than this. That is a row more than there are provinces.
const MANY_IN_A_ROW := 9

static var rust := CafePaint.plain(Color("7a3e1e"))
static var tea := CafePaint.drink(TEA)
static var mint := CafePaint.plain(MINT)
static var ours := CafePaint.plain(OURS)
static var pencil_wood := CafePaint.plain(Color("c8902c"))


## Tea up to where the mood is, from 0 to 100, and mint on top of a very good one.
static func mood_glass(who: String, mood: int) -> Node3D:
	var full := mood / 100.0
	var high := 0.05 + 0.46 * full
	var shapes := Shapes.new()
	shapes.lathe(CafePaint.tin, [Vector2(0.001, 0), Vector2(0.27, 0), Vector2(0.34, 0.05), Vector2(0.33, 0.06),
		Vector2(0.25, 0.022), Vector2(0.001, 0.022)])
	shapes.cylinder(tea, 0.122 + 0.034 * full, 0.12, high, Vector3(0, 0.045 + high / 2.0, 0))
	if mood >= Crew.HAPPY:
		for i in 5:
			shapes.ball(mint, 0.06, Vector3(0.07 * sin(i * 2.4), high + 0.062, 0.07 * cos(i * 2.4)), Vector3(1.1, 0.28, 0.6), 8)
	shapes.cylinder(CafePaint.steel, 0.011, 0.011, 0.62, Vector3(0.07, 0.4, -0.02), Vector3(0.1, 0, -0.22), 6)
	shapes.ball(CafePaint.steel, 0.035, Vector3(0.14, 0.72, -0.05), Vector3(1, 1.5, 0.5), 8)
	shapes.lathe(CafePaint.glass, [Vector2(0.001, 0.024), Vector2(0.14, 0.024), Vector2(0.145, 0.12), Vector2(0.155, 0.3),
		Vector2(0.185, 0.56), Vector2(0.19, 0.6), Vector2(0.175, 0.6)])
	var thing := BookPaint.solid(shapes)
	var plate := _plate(who, NAME_PLATE, CafePaint.china, PLATE_INK)
	plate.position = Vector3(0, NAME_PLATE.y / 2.0, 0.4)
	plate.rotation.x = LEANING
	thing.add_child(plate)
	return thing


## The board on the wall: a plate for each kind of drink, and a knob on a rail from cheap to dear.
## [param rows] is [[name of the kind, its level], ...].
static func price_board(rows: Array) -> Node3D:
	var shapes := _board(Vector2(3.0, 2.1))
	for i in rows.size():
		var y := 1.38 - i * ROW_STEP
		shapes.cylinder(CafePaint.brass, 0.016, 0.016, 1.56, Vector3(RAIL_BEGINS + 1.5 * RAIL_STEP, y, 0.075), Vector3(0, 0, PI / 2.0), 8)
		for level in PriceList.LEVELS.size():
			shapes.cylinder(CafePaint.brass, 0.034, 0.034, 0.05, Vector3(RAIL_BEGINS + level * RAIL_STEP, y, 0.065), Vector3(PI / 2.0, 0, 0), 10)
		var knob := Vector3(RAIL_BEGINS + rows[i][1] * RAIL_STEP, y, 0.115)
		shapes.cylinder(CafePaint.red_lac, 0.085, 0.085, 0.06, knob, Vector3(PI / 2.0, 0, 0), 18)
		shapes.cylinder(CafePaint.brass, 0.045, 0.045, 0.075, knob, Vector3(PI / 2.0, 0, 0), 14)
	var board := BookPaint.solid(shapes)
	_title(board, "أسعار الليلة", CafePaint.red_lac)
	for level in PriceList.NAMES.size():
		BookPaint.write(board, PriceList.NAMES[level], Vector2(0.44, 0.14), Vector3(RAIL_BEGINS + level * RAIL_STEP, 1.63, 0.05), GOLD_INK)
	for i in rows.size():
		var plate := _plate(rows[i][0], Vector2(0.72, 0.25), CafePaint.china, PLATE_INK)
		plate.position = Vector3(1.05, 1.38 - i * ROW_STEP, 0.055)
		board.add_child(plate)
	return board


## An old biscuit tin with the money of the savings club. [param full] goes from 0 to 1.
static func club_tin(full: float) -> Node3D:
	var shapes := Shapes.new()
	shapes.box(CafePaint.red_lac, Vector3(0.94, 0.6, 0.7), Vector3(0, 0.31, 0))
	shapes.box(CafePaint.gilt, Vector3(0.98, 0.04, 0.74), Vector3(0, 0.6, 0))
	for y: float in [0.08, 0.52]:
		shapes.box(CafePaint.gilt, Vector3(0.95, 0.03, 0.71), Vector3(0, y, 0))
	shapes.box(CafePaint.red_lac, Vector3(0.98, 0.08, 0.74), Vector3(0, 0.98, -0.52), Vector3(1.15, 0, 0))
	shapes.box(CafePaint.gilt, Vector3(0.8, 0.05, 0.56), Vector3(0, 1.0, -0.48), Vector3(1.15, 0, 0))
	var notes := [BookPaint.green_note, BookPaint.brown_note, BookPaint.blue_note]
	for i in ceili(full * 6):
		shapes.box(notes[i % 3], Vector3(0.62, 0.3, 0.014), Vector3(0.05 * sin(i * 2), 0.68 + 0.03 * cos(i * 3), 0.2 - i * 0.075),
			Vector3(0.12 * sin(i), 0, 0.1 * sin(i * 1.7)))
	var tin := BookPaint.solid(shapes)
	BookPaint.write(tin, "الجمعية", Vector2(0.72, 0.3), Vector3(0, 0.31, 0.356), GOLD_INK)
	return tin


static func brass_tray() -> Node3D:
	var shapes := Shapes.new()
	shapes.lathe(CafePaint.brass, [Vector2(0.001, 0), Vector2(0.92, 0), Vector2(1.0, 0.07), Vector2(0.985, 0.075),
		Vector2(0.9, 0.025), Vector2(0.001, 0.025)])
	return BookPaint.solid(shapes)


## Everybody in the club has one. Whoever had the pot already has a stamp on it, and before the next
## one lie some coins.
static func club_envelope(who: String, is_ours: bool, had_it: bool, is_next: bool) -> Node3D:
	var shapes := Shapes.new()
	var leaning := Vector3(LEANING, 0, 0)
	var middle := Vector3(0, CLUB_ENVELOPE.y / 2.0, 0)
	shapes.box(BookPaint.dark_manila, Vector3(CLUB_ENVELOPE.x, CLUB_ENVELOPE.y, 0.03), middle, leaning)
	shapes.box(ours if is_ours else BookPaint.manila, Vector3(CLUB_ENVELOPE.x - 0.02, CLUB_ENVELOPE.y - 0.02, 0.034), middle, leaning)
	if is_next:
		for i in 3:
			var coin := Vector3(0.01 * i, 0.02 + 0.016 * i, 0.2)
			shapes.cylinder(CafePaint.steel if i == 2 else CafePaint.brass, 0.07, 0.07, 0.016, coin, Vector3.ZERO, 14)
	var envelope := BookPaint.solid(shapes)
	var at := Vector3(0, 0.25, 0.006) if had_it else Vector3(0, 0.19, 0.02)
	BookPaint.write(envelope, who, Vector2(0.46, 0.15), at, BookPaint.PENCIL, leaning)
	if had_it:
		var seal := BookPaint.seal(0.085)
		seal.position = Vector3(0, 0.1, 0.038)
		seal.rotation = Vector3(LEANING, 0, 0.12)
		envelope.add_child(seal)
	return envelope


## The notebook that hangs beside the till, with what people owe: [[name, sum, when, is late], ...].
static func notebook(debts: Array) -> Node3D:
	var shapes := Shapes.new()
	shapes.box(CafePaint.leather, Vector3(1.86, 0.05, 1.4), Vector3(0, 0.025, 0))
	shapes.box(BookPaint.old_paper, Vector3(1.78, 0.06, 1.32), Vector3(0, 0.07, 0.01))
	shapes.plane(BookPaint.sheet, Vector2(1.76, 1.3), Vector3(0, 0.1015, 0.01))
	shapes.box(BookPaint.old_paper, Vector3(1.76, 0.012, 0.5), Vector3(0, 0.17, -0.9), Vector3(0.35, 0, 0))
	for i in 11:
		shapes.cylinder(CafePaint.steel, 0.045, 0.045, 0.02, Vector3((i - 5) * 0.16, 0.1, -0.66), Vector3(0, 0, PI / 2.0), 12)
	for i in debts.size():
		if debts[i][3]:
			shapes.box(CafePaint.red_lac, Vector3(0.42, 0.002, 0.014), Vector3(-0.52, 0.103, -0.14 + i * NOTE_STEP), Vector3(0, 0.03, 0))
	var book := BookPaint.solid(shapes)
	_on_page(book, "لينا عند الناس", Vector2(1.1, 0.17), Vector2(0.1, -0.5), BookPaint.RED_INK)
	for i in debts.size():
		var z := -0.24 + i * NOTE_STEP
		var ink: Color = BookPaint.RED_INK if debts[i][3] else BookPaint.PENCIL
		_on_page(book, debts[i][0], Vector2(0.9, 0.16), Vector2(0.34, z), BookPaint.PENCIL)
		_on_page(book, BookPaint.in_old_digits(debts[i][1]), Vector2(0.5, 0.17), Vector2(-0.52, z), ink)
		_on_page(book, debts[i][2], Vector2(0.9, 0.09), Vector2(0.34, z + 0.13), ink)
	if debts.is_empty():
		_on_page(book, "محدش عليه حاجة", Vector2(1.3, 0.2), Vector2.ZERO, BookPaint.PENCIL)
	return book


static func pencil() -> Node3D:
	var shapes := Shapes.new()
	var lying := Vector3(0, 0, PI / 2.0)
	shapes.cylinder(pencil_wood, 0.026, 0.026, 0.8, Vector3(0, 0.03, 0), lying, 6)
	shapes.cylinder(CafePaint.crate, 0.026, 0.006, 0.09, Vector3(-0.445, 0.03, 0), lying, 6)
	shapes.cylinder(CafePaint.steel, 0.028, 0.028, 0.07, Vector3(0.42, 0.03, 0), lying, 8)
	return BookPaint.solid(shapes)


## The board with a hook for every branch there could be soon, and a key for each that is open.
static func key_board(towns: PackedStringArray) -> Node3D:
	var in_a_row := 6 if towns.size() <= FEW_HOOKS else MANY_IN_A_ROW
	var rows := 2 if towns.size() <= FEW_HOOKS else 3
	var zoom := 6.0 / in_a_row
	var shapes := _board(Vector2(3.3, 2.1))
	var board := Node3D.new()
	for i in in_a_row * rows:
		var at := Vector3(((in_a_row - 1) / 2.0 - i % in_a_row) * HOOK_STEP * zoom, 1.6 - floorf(float(i) / in_a_row) * HOOK_ROWS * zoom, 0)
		shapes.cylinder(CafePaint.brass, 0.05, 0.05, 0.02, at + Vector3(0, 0, 0.05), Vector3(PI / 2.0, 0, 0), 12)
		shapes.cylinder(CafePaint.brass, 0.014, 0.014, 0.12, at + Vector3(0, 0, 0.1), Vector3(PI / 2.0, 0, 0), 8)
		shapes.ball(CafePaint.brass, 0.024, at + Vector3(0, 0.01, 0.16), Vector3.ONE, 8)
		if i < towns.size():
			var key := _key(towns[i])
			key.position = at
			key.scale = Vector3.ONE * zoom
			board.add_child(key)
	board.add_child(BookPaint.solid(shapes))
	_title(board, "مفاتيح الفروع", CafePaint.enamel_green)
	return board


static func _key(town: String) -> Node3D:
	var shapes := Shapes.new()
	var hoop: PackedVector3Array = []
	for i in 13:
		hoop.append(Vector3(0.085 * cos(i * TAU / 12.0), 0.085 * sin(i * TAU / 12.0), 0))
	shapes.pipe(CafePaint.brass, hoop, 0.018, Vector3(0, -0.1, 0.09))
	shapes.cylinder(CafePaint.brass, 0.02, 0.02, 0.34, Vector3(0, -0.35, 0.09), Vector3.ZERO, 8)
	shapes.box(CafePaint.brass, Vector3(0.1, 0.035, 0.025), Vector3(0.05, -0.43, 0.09))
	shapes.box(CafePaint.brass, Vector3(0.075, 0.035, 0.025), Vector3(0.04, -0.49, 0.09))
	var key := BookPaint.solid(shapes)
	var tag := _plate(town, Vector2(0.47, 0.22), CafePaint.red_lac, CREAM_INK)
	tag.position = Vector3(0, -0.66, 0.075)
	key.add_child(tag)
	return key


## A piece of enamelled tin with a line around what is written on it.
static func _plate(words: String, size: Vector2, ground: Material, ink: Color) -> Node3D:
	var shapes := Shapes.new()
	shapes.box(ground, Vector3(size.x, size.y, 0.025), Vector3.ZERO)
	var line := CafePaint.plain(ink)
	var inside := size - Vector2.ONE * 0.06
	for side: float in [-0.5, 0.5]:
		shapes.box(line, Vector3(inside.x, 0.012, 0.028), Vector3(0, inside.y * side, 0))
		shapes.box(line, Vector3(0.012, inside.y, 0.028), Vector3(inside.x * side, 0, 0))
	_chip(shapes, size, hash(words))
	var plate := BookPaint.solid(shapes)
	BookPaint.write(plate, words, Vector2(inside.x * 0.86, inside.y * 0.84), Vector3(0, 0, 0.018), ink)
	return plate


## After so many years the enamel is off here and there, and the iron under it is rusty.
static func _chip(shapes: Shapes, size: Vector2, seed_number: int) -> void:
	var luck := Luck.from_seed(seed_number)
	for i in CHIPS:
		var along := luck.randf_range(-0.5, 0.5)
		var at := Vector2(along * size.x, signf(luck.randf() - 0.5) * size.y * 0.49)
		if i % 2:
			at = Vector2(signf(luck.randf() - 0.5) * size.x * 0.49, along * size.y)
		var radius := luck.randf_range(0.01, 0.022)
		shapes.ball(CafePaint.iron if i % 3 else rust, radius, Vector3(at.x, at.y, 0.013), Vector3(1.5, 1, 0.12), 7)


## Dark wood in a frame, to hang on the wall.
static func _board(size: Vector2) -> Shapes:
	var shapes := Shapes.new()
	var middle := size.y / 2.0
	shapes.box(CafePaint.dark_wood, Vector3(size.x, size.y, 0.08), Vector3(0, middle, 0))
	for side: float in [-1.0, 1.0]:
		shapes.box(CafePaint.wood, Vector3(size.x + 0.16, 0.12, 0.14), Vector3(0, middle * (1.0 + side), 0.02))
		shapes.box(CafePaint.wood, Vector3(0.12, size.y, 0.14), Vector3((size.x / 2.0 + 0.02) * side, middle, 0.02))
	return shapes


static func _title(board: Node3D, words: String, ground: Material) -> void:
	var title := _plate(words, Vector2(1.5, 0.28), ground, GOLD_INK)
	title.position = Vector3(0, 1.9, 0.06)
	board.add_child(title)


static func _on_page(book: Node3D, words: String, room: Vector2, at: Vector2, ink: Color) -> void:
	BookPaint.write(book, words, room, Vector3(at.x, 0.106, at.y), ink, BookPaint.FLAT)
