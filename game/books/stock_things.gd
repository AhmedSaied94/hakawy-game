class_name StockThings
## What stands on the shelves of the store room: jars, crates and trays. Each shows how much is left.

const LABEL := Vector2(0.46, 0.23)
const WIDTH := 3.9
## Between the two shelves.
const RISE := 1.32
const LUMPS := 16
const CUTS := 6


## Two shelves in front of an old wall.
static func shelves() -> Node3D:
	var shapes := Shapes.new()
	for y: float in [0.6, 1.96]:
		shapes.plane(BookPaint.wall, Vector2(WIDTH * 2.0, 1.36), Vector3(0, y, -0.57), Vector3(PI / 2.0, 0, 0))
	for y: float in [0.0, RISE]:
		shapes.box(CafePaint.wood, Vector3(WIDTH, 0.09, 1.0), Vector3(0, y - 0.045, 0))
	for side: float in [-1.0, 1.0]:
		shapes.box(CafePaint.dark_wood, Vector3(0.1, 3.2, 1.02), Vector3(WIDTH / 2.0 * side, 1.0, 0))
	shapes.box(CafePaint.dark_wood, Vector3(4.0, 0.14, 1.04), Vector3(0, 2.5, 0))
	shapes.box(CafePaint.dark_wood, Vector3(4.0, 0.3, 1.0), Vector3(0, -0.26, 0))
	return BookPaint.solid(shapes)


## [param good] is what the packs say about it, and [param full] goes from 0 to 1.
static func holder(good: Dictionary, full: float) -> Node3D:
	var paint := CafePaint.plain(Color(String(good.color)))
	var label: String = good.label
	match good.holder:
		"crate":
			return _crate(label, paint, full)
		"tray":
			return _tray(label, paint, full)
	return _jar(label, paint, full)


static func _jar(label: String, paint: Material, full: float) -> Node3D:
	var shapes := Shapes.new()
	if full > 0.02:
		var high := 0.72 * full
		shapes.cylinder(paint, 0.335, 0.335, high, Vector3(0, 0.03 + high / 2.0, 0), Vector3.ZERO, 20)
	shapes.cylinder(CafePaint.brass, 0.3, 0.3, 0.1, Vector3(0, 0.86, 0), Vector3.ZERO, 20)
	shapes.ball(CafePaint.brass, 0.06, Vector3(0, 0.94, 0), Vector3.ONE, 8)
	shapes.cylinder(CafePaint.glass, 0.36, 0.36, 0.8, Vector3(0, 0.41, 0), Vector3.ZERO, 20)
	return _labelled(shapes, label, LABEL, Vector3(0, 0.34, 0.37))


static func _crate(label: String, paint: Material, full: float) -> Node3D:
	var shapes := Shapes.new()
	shapes.box(CafePaint.crate, Vector3(0.9, 0.05, 0.66), Vector3(0, 0.03, 0))
	for y: float in [0.1, 0.25]:
		for side: float in [-1.0, 1.0]:
			shapes.box(CafePaint.crate, Vector3(0.9, 0.1, 0.03), Vector3(0, y, 0.32 * side))
			shapes.box(CafePaint.crate, Vector3(0.03, 0.1, 0.66), Vector3(0.44 * side, y, 0))
	for i in ceili(LUMPS * full):
		var at := Vector3((i % 4 - 1.5) * 0.185 + 0.03 * sin(i * 5), 0.2 + (i / 8) * 0.17, ((i >> 2) % 2 - 0.5) * 0.3 + 0.03 * cos(i * 3))
		shapes.ball(paint, 0.12, at, Vector3.ONE, 9)
	return _labelled(shapes, label, Vector2(0.44, 0.2), Vector3(0, 0.17, 0.346))


static func _tray(label: String, paint: Material, full: float) -> Node3D:
	var shapes := Shapes.new()
	shapes.box(CafePaint.tin, Vector3(0.9, 0.05, 0.62), Vector3(0, 0.03, 0))
	for i in ceili(CUTS * full):
		shapes.box(paint, Vector3(0.24, 0.15, 0.22), Vector3((i % 3 - 1) * 0.28, 0.13, (i / 3 - 0.5) * 0.28))
	shapes.box(CafePaint.glass, Vector3(0.9, 0.36, 0.62), Vector3(0, 0.23, 0))
	return _labelled(shapes, label, Vector2(0.44, 0.2), Vector3(0, 0.17, 0.326))


static func _labelled(shapes: Shapes, words: String, size: Vector2, at: Vector3) -> Node3D:
	shapes.box(CafePaint.red, Vector3(size.x, size.y, 0.006), at)
	shapes.box(BookPaint.paper, Vector3(size.x - 0.035, size.y - 0.035, 0.008), at + Vector3(0, 0, 0.001))
	var thing := BookPaint.solid(shapes)
	BookPaint.write(thing, words, Vector2(size.x - 0.07, size.y * 0.72), at + Vector3(0, 0, 0.008))
	return thing
