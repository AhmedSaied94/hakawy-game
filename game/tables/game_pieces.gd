class_name GamePieces
extends RefCounted
## Everything that is played with, as it lay in every café of the seventies: bone and ebony dominoes
## with a brass pin, an inlaid tawla board, and cards printed in three colours. In metres.

const TILE := 0.055
const THICK := 0.022
const PIECE := 0.0375
const PIECE_HIGH := 0.0205
const DIE := 0.046
const CARD := Vector2(0.105, 0.147)
## One half of the open board, its rim, and how high that is.
const HALF := Vector2(0.47, 0.8)
const RIM := 0.026
const RIM_HIGH := 0.05
const FLOOR := 0.013
const COLUMNS := 6

const SHEET := Vector2(0.25, 0.25)
const DIE_PICTURES := 6
const BONE := 13
const EBONY := 14
const BLANK := 15
const CARDS := Vector2(0.125, 292.0 / 2048.0)
const CARD_BACK := 52
const BRASS := Color("c79a45")
const GROOVE := Color("6b5230")
const OLD_BONE := Color("dccbaa")
const WHITE_PIECE: PackedColorArray = [Color("efe2c2"), Color("b99a64")]
const BLACK_PIECE: PackedColorArray = [Color("35211b"), Color("8d452e")]
## The line a piece is turned along, and which of its two colours each part has.
const PIECE_LINE: PackedVector2Array = [Vector2(0.92, 0), Vector2(1, 0.006), Vector2(1, 0.014), Vector2(0.92, 0.02),
	Vector2(0.76, 0.0188), Vector2(0.7, 0.0172), Vector2(0.58, 0.0172), Vector2(0.53, 0.0188), Vector2(0.22, 0.0178), Vector2(0.16, 0.0192),
	Vector2(0, 0.0194)]
const PIECE_DYES: PackedInt32Array = [0, 0, 0, 0, 1, 1, 1, 0, 0, 1]
const LAID := Vector3(-PI / 2.0, 0, 0)

var paint := TablePaint.new()

var _made: Dictionary[String, ArrayMesh] = {}


## A domino on its dark back. Its first number points to -z.
func tile(numbers: Vector2i) -> ArrayMesh:
	return _once("tile %s" % numbers, func() -> ArrayMesh:
		var mesh := _tile_body(EBONY, BONE)
		for end: int in [-1, 1]:
			mesh.picture(numbers.x if end < 0 else numbers.y, Vector2(0.9, 0.93) * TILE,
				Transform3D(Basis.IDENTITY, Vector3(0, THICK * 1.005, end * TILE * 0.485)))
		mesh.slab(Vector3(TILE * 0.84, 0.0008, 0.0024), Vector3(0, THICK * 1.01, 0), 0.0002, BLANK, GROOVE)
		return _pin(mesh).build(paint.of("pieces")))


## The same with its face down.
func hidden_tile() -> ArrayMesh:
	return _once("hidden tile", func() -> ArrayMesh: return _pin(_tile_body(BONE, EBONY)).build(paint.of("pieces")))


func piece(is_white: bool) -> ArrayMesh:
	return _once("piece %s" % is_white, func() -> ArrayMesh:
		var line: PackedVector2Array = []
		for point in PIECE_LINE:
			line.append(Vector2(point.x * PIECE, point.y))
		var dyes: PackedColorArray = []
		for dye in PIECE_DYES:
			dyes.append((WHITE_PIECE if is_white else BLACK_PIECE)[dye])
		return PieceMesh.new(SHEET, 4).turned(line, dyes, BLANK).build(paint.of("pieces")))


## Turn it with [method die_showing].
func die() -> ArrayMesh:
	return _once("die", func() -> ArrayMesh:
		var mesh := PieceMesh.new(SHEET, 4).slab(Vector3.ONE * DIE, Vector3.ZERO, DIE * 0.12, BONE)
		for number in range(1, 7):
			var turn := die_showing(number).inverse()
			mesh.picture(DIE_PICTURES + number, Vector2.ONE * DIE * 0.76, Transform3D(turn, turn.y * DIE * 0.503))
		return mesh.build(paint.of("pieces")))


## How a die lies with this number on top. Opposite sides add up to seven.
static func die_showing(number: int) -> Basis:
	match number:
		6:
			return Basis(Vector3.RIGHT, PI)
		2:
			return Basis(Vector3.RIGHT, -PI / 2.0)
		5:
			return Basis(Vector3.RIGHT, PI / 2.0)
		3:
			return Basis(Vector3.BACK, PI / 2.0)
		4:
			return Basis(Vector3.BACK, -PI / 2.0)
	return Basis.IDENTITY


## A card face up, or the back of one without a number. Both sides are printed.
func card(number := CARD_BACK) -> ArrayMesh:
	return _once("card %d" % number, func() -> ArrayMesh:
		var mesh := PieceMesh.new(CARDS, 8)
		mesh.picture(number, CARD, Transform3D(Basis.IDENTITY, Vector3(0, 0.0016, 0)))
		mesh.picture(CARD_BACK, CARD, Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO))
		return mesh.build(paint.of("cards")))


## The open board. Its middle is at the hinges.
func board() -> ArrayMesh:
	return _once("board", func() -> ArrayMesh:
		var shapes := Shapes.new()
		for side: int in [-1, 1]:
			var x := side * (HALF.x / 2.0 + RIM)
			shapes.box(CafePaint.walnut, Vector3(HALF.x + RIM * 2, 0.012, HALF.y + RIM * 2), Vector3(x, 0.006, 0))
			var half := PieceMesh.new(Vector2(0.5, 1), 2).picture(0 if side < 0 else 1, HALF, Transform3D.IDENTITY)
			shapes.add(paint.of("board"), half.build(null), Vector3(x, 0.0125, 0))
			for edge: int in [-1, 1]:
				_rim(shapes, Vector3(x + edge * (HALF.x + RIM) / 2.0, 0, 0), HALF.y + RIM * 2, PI / 2.0)
				_rim(shapes, Vector3(x, 0, edge * (HALF.y + RIM) / 2.0), HALF.x, 0.0)
		for z: float in [-0.22, 0.22]:
			shapes.cylinder(CafePaint.brass, 0.007, 0.007, 0.09, Vector3(0, RIM_HIGH + 0.002, z), Vector3(PI / 2.0, 0, 0), 10)
			shapes.box(CafePaint.brass, Vector3(0.05, 0.002, 0.07), Vector3(0, RIM_HIGH + 0.001, z))
		return shapes.build())


## Where piece number [param place] of a point lies. The points are counted like those of the player:
## 1 is near and on the right, 24 far and on the right too.
static func point(number: int, place: int) -> Vector3:
	var is_far := number > 12
	var column := number - 13 if is_far else 12 - number
	var side := -1 if column < COLUMNS else 1
	var x := side * (HALF.x / 2.0 + RIM) + (column % COLUMNS - 2.5) * HALF.x / COLUMNS
	@warning_ignore("integer_division")
	var layer := place / 5
	var z := HALF.y / 2.0 - PIECE - 0.003 - (place % 5) * PIECE * 1.94 - (PIECE * 0.9 if layer % 2 else 0.0)
	return Vector3(x, FLOOR + layer * PIECE_HIGH, -z if is_far else z)


func domino_box() -> ArrayMesh:
	return _once("box", func() -> ArrayMesh:
		var wood := CafePaint.crate
		var shapes := Shapes.new().box(wood, Vector3(0.3, 0.008, 0.125), Vector3(0, 0.004, 0))
		for side: int in [-1, 1]:
			shapes.box(wood, Vector3(0.3, 0.06, 0.008), Vector3(0, 0.03, side * 0.06))
			shapes.box(wood, Vector3(0.008, 0.06, 0.125), Vector3(side * 0.148, 0.03, 0))
		shapes.box(CafePaint.walnut, Vector3(0.24, 0.006, 0.112), Vector3(0.07, 0.057, 0))
		shapes.plane(paint.of("box_lid"), Vector2(0.24, 0.11), Vector3(0.07, 0.0606, 0))
		return shapes.build())


## The cup of a place, on its wooden foot.
static func cup() -> ArrayMesh:
	var shapes := Shapes.new().box(CafePaint.dark_wood, Vector3(0.16, 0.05, 0.16), Vector3(0, 0.025, 0))
	shapes.box(CafePaint.brass, Vector3(0.1, 0.03, 0.004), Vector3(0, 0.025, 0.081))
	shapes.lathe(CafePaint.gilt, [Vector2(0.001, 0.05), Vector2(0.055, 0.05), Vector2(0.045, 0.065), Vector2(0.014, 0.085),
		Vector2(0.014, 0.125), Vector2(0.05, 0.15), Vector2(0.082, 0.2), Vector2(0.09, 0.27), Vector2(0.096, 0.29), Vector2(0.088, 0.285),
		Vector2(0.001, 0.18)], Vector3.ZERO, 1.0, 26)
	for side: int in [-1, 1]:
		shapes.pipe(CafePaint.gilt, [Vector3(side * 0.078, 0.185, 0), Vector3(side * 0.125, 0.2, 0), Vector3(side * 0.135, 0.245, 0),
			Vector3(side * 0.088, 0.265, 0)], 0.007)
	return shapes.build()


static func tea() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.lathe(CafePaint.tin, [Vector2(0.001, 0), Vector2(0.05, 0), Vector2(0.06, 0.006), Vector2(0.001, 0.006)], Vector3.ZERO, 1.0, 22)
	shapes.cylinder(CafePaint.drink(Color("8e2f14")), 0.026, 0.022, 0.066, Vector3(0, 0.042, 0))
	shapes.cylinder(CafePaint.glass, 0.03, 0.024, 0.088, Vector3(0, 0.052, 0))
	return shapes.build()


func _once(name: String, make: Callable) -> ArrayMesh:
	if not _made.has(name):
		_made[name] = make.call()
	return _made[name]


static func _tile_body(below: int, above: int) -> PieceMesh:
	var mesh := PieceMesh.new(SHEET, 4)
	var half := Vector3(TILE * 0.97, THICK * 0.5, TILE * 1.97)
	mesh.slab(half, Vector3(0, THICK * 0.25, 0), 0.0018, below)
	mesh.slab(half, Vector3(0, THICK * 0.75, 0), 0.0026, above, OLD_BONE if above == BONE else Color.WHITE)
	return mesh


static func _pin(mesh: PieceMesh) -> PieceMesh:
	return mesh.slab(Vector3(0.0088, 0.0036, 0.0088), Vector3(0, THICK, 0), 0.0017, BLANK, BRASS)


## A wooden edge with a strip of inlay on it.
func _rim(shapes: Shapes, at: Vector3, length: float, turn: float) -> void:
	shapes.box(CafePaint.walnut, Vector3(length, RIM_HIGH, RIM), at + Vector3.UP * RIM_HIGH / 2.0, Vector3(0, turn, 0))
	shapes.plane(paint.of("inlay"), Vector2(length - RIM * 0.4, RIM * 0.62), at + Vector3.UP * (RIM_HIGH + 0.0008), Vector3(0, turn, 0))
