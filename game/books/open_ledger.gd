class_name OpenLedger
extends Node3D
## The ledger of the café: green cloth, a calf spine, and the week as it was written down by hand.
## What came in stands on the right page, what went out on the left.

const PAGE := Vector2(0.965, 1.21)
const TOP := 0.1335
const LINES := 9
const FIRST_LINE := -0.397
const LINE_STEP := 0.109
## The red lines, from the middle of a page.
const RED_LINES: PackedFloat32Array = [-0.158, -0.143, 0.392]
const NAME_X := 0.11
const SUM_X := -0.31
const LETTERS := 0.085
const TEA_RING := 0.095


func _init(book: WeekBook) -> void:
	var shapes := Shapes.new()
	_add_cover(shapes)
	for side: float in [-1.0, 1.0]:
		_add_page(shapes, side)
	_add_tea_ring(shapes)
	add_child(BookPaint.solid(shapes))
	_write_page(1.0, "داخل", book.came_in(), BookPaint.INK)
	_write_page(-1.0, "خارج", book.went_out(), BookPaint.RED_INK)


func _add_cover(shapes: Shapes) -> void:
	for x: float in [-0.54, 0.54]:
		shapes.box(BookPaint.cloth, Vector3(1.08, 0.035, 1.36), Vector3(x, 0.018, 0))
		for z: float in [-0.59, 0.59]:
			shapes.box(CafePaint.leather, Vector3(0.2, 0.04, 0.2), Vector3(signf(x) * 0.99, 0.019, z))
	shapes.box(CafePaint.leather, Vector3(0.2, 0.05, 1.37), Vector3(0, 0.022, 0))
	# A ribbon keeps the page.
	shapes.box(CafePaint.red, Vector3(0.035, 0.012, 0.5), Vector3(0.02, 0.15, 0.82), Vector3(0.12, 0.08, 0))


func _add_page(shapes: Shapes, side: float) -> void:
	var x := 0.5 * side
	shapes.box(BookPaint.old_paper, Vector3(1.0, 0.05, 1.26), Vector3(x, 0.06, 0))
	shapes.box(BookPaint.paper, Vector3(0.985, 0.03, 1.24), Vector3(x - side * 0.006, 0.1, 0))
	shapes.box(BookPaint.old_paper, Vector3(0.97, 0.018, 1.22), Vector3(x - side * 0.012, 0.123, 0))
	var middle := _middle_of(side)
	shapes.plane(BookPaint.sheet, PAGE, middle)
	for i in LINES:
		shapes.box(CafePaint.plain(Color("a9b2a4")), Vector3(PAGE.x, 0.001, 0.005), middle + Vector3(0, 0.001, FIRST_LINE + i * LINE_STEP))
	for red in RED_LINES:
		shapes.box(CafePaint.plain(Color("b8584c")), Vector3(0.006, 0.001, PAGE.y), middle + Vector3(red, 0.0015, 0))


## Somebody put a glass on it, long ago.
func _add_tea_ring(shapes: Shapes) -> void:
	var ring: PackedVector3Array = []
	for i in 14:
		ring.append(Vector3(TEA_RING, 0, 0).rotated(Vector3.UP, 0.4 + i * 0.42))
	shapes.pipe(CafePaint.plain(Color("c9a972")), ring, 0.006, _middle_of(-1.0) + Vector3(0.24, -0.003, 0.42))


func _write_page(side: float, heading: String, lines: Array, ink: Color) -> void:
	var middle := _middle_of(side) + Vector3(0, 0.004, 0)
	BookPaint.write(self, heading, Vector2(0.45, 0.13), middle + Vector3(NAME_X, 0, -0.49), BookPaint.RED_INK, BookPaint.FLAT)
	for i in mini(lines.size(), LINES - 1):
		var down := FIRST_LINE + (i + 0.45) * LINE_STEP
		BookPaint.write(self, lines[i][0], Vector2(0.48, LETTERS), middle + Vector3(NAME_X, 0, down), ink, BookPaint.FLAT)
		BookPaint.write(self, BookPaint.in_old_digits(lines[i][1]), Vector2(0.28, LETTERS), middle + Vector3(SUM_X, 0, down), ink, BookPaint.FLAT)


static func _middle_of(side: float) -> Vector3:
	return Vector3(side * 0.488, TOP, 0)
