class_name StreetScenery
## What stands around the two cafés: the houses they are in, the pavement, and the old street
## behind them that goes on up to a minaret.

const HOUSE := Vector3(4.5, 6.4, 1.0)
const HOUSE_FRONT := -0.18
const WINDOWS_AT := Vector2(1.25, 4.75)
const PAVEMENT := Vector3(5.6, 0.12, 4.4)

static var _far := _paint(Color("8d6f5c"))
static var _farther := _paint(Color("a98468"))
static var _pavement := _paint(Color("9a8a74"))


## The house and the pavement of one café. [param side] is 1 on the right and -1 on the left.
static func house(side: float) -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.box(_pavement, PAVEMENT, Vector3(0, -0.06, PAVEMENT.z / 2.0 - 0.7))
	# The kerb ends where it meets the other one.
	shapes.box(CafePaint.marble, Vector3(4.5, 0.13, 0.1), Vector3(0.55 * side, -0.06, 3.72))
	shapes.box(CafePaint.plaster if side > 0.0 else CafePaint.blue_plaster, HOUSE, Vector3(0, HOUSE.y / 2.0, HOUSE_FRONT - HOUSE.z / 2.0))
	for x: float in [-WINDOWS_AT.x, WINDOWS_AT.x]:
		_add_window(shapes, Vector3(x, WINDOWS_AT.y, HOUSE_FRONT))
	return shapes.build()


static func beyond() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.box(CafePaint.asphalt, Vector3(60, 0.1, 40), Vector3(0, -0.13, 0))
	shapes.box(_far, Vector3(3, 4.6, 2), Vector3(-2.6, 2.3, -6))
	shapes.box(_farther, Vector3(2.6, 3.6, 2), Vector3(2.4, 1.8, -7))
	shapes.box(_far, Vector3(2, 3, 2), Vector3(1, 1.5, -11))
	shapes.box(_farther, Vector3(2, 2.6, 2), Vector3(-1.2, 1.3, -12))
	_add_minaret(shapes, Vector3(0.12, 0, -14))
	_add_lamp(shapes, Vector3(-1, 0, -4), 1.0)
	_add_lamp(shapes, Vector3(1.05, 0, -5.5), -1.0)
	return shapes.build()


## The street in front of the player's café alone.
static func home_ground() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.box(CafePaint.asphalt, Vector3(60, 0.1, 40), Vector3(0, -0.08, 0))
	shapes.box(_pavement, Vector3(60, 0.12, 5.6), Vector3(0, -0.04, 2.1))
	shapes.box(CafePaint.marble, Vector3(60, 0.14, 0.12), Vector3(0, -0.04, 4.95))
	return shapes.build()


## The house over the player's café, with room for the name of the game.
static func tall_front() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.box(CafePaint.plaster, Vector3(4.7, 7.6, 1), Vector3(0, 3.8, -0.68))
	shapes.box(CafePaint.wood, Vector3(4.9, 0.14, 1.3), Vector3(0, 7.6, -0.6))
	return shapes.build()


## A small table with a white cloth.
static func radio_table() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.box(CafePaint.dark_wood, Vector3(0.94, 0.04, 0.5), Vector3(0, 0.45, 0))
	shapes.box(CafePaint.cream, Vector3(0.7, 0.01, 0.52), Vector3(0, 0.472, 0))
	for x: float in [-0.41, 0.41]:
		for z: float in [-0.19, 0.19]:
			shapes.cylinder(CafePaint.dark_wood, 0.022, 0.016, 0.45, Vector3(x, 0.225, z), Vector3.ZERO, 8)
	return shapes.build()


static func _add_window(shapes: Shapes, at: Vector3) -> void:
	shapes.box(CafePaint.dark_wood, Vector3(0.74, 1.1, 0.05), at + Vector3(0, 0, 0.02))
	shapes.box(CafePaint.glass_gold, Vector3(0.5, 0.9, 0.02), at + Vector3(0, 0, 0.05))
	shapes.box(CafePaint.wood, Vector3(1.1, 0.07, 0.22), at + Vector3(0, -0.6, 0.06))
	for side: float in [-1.0, 1.0]:
		shapes.box(CafePaint.enamel_green, Vector3(0.3, 1.04, 0.05), at + Vector3(0.5 * side, 0, 0.08), Vector3(0, -0.3 * side, 0))


static func _add_minaret(shapes: Shapes, foot: Vector3) -> void:
	shapes.cylinder(_farther, 0.34, 0.4, 5.2, foot + Vector3(0, 2.6, 0))
	shapes.cylinder(_far, 0.56, 0.5, 0.2, foot + Vector3(0, 4.3, 0))
	shapes.cylinder(_farther, 0.24, 0.26, 1.3, foot + Vector3(0, 5.4, 0))
	shapes.ball(_far, 0.3, foot + Vector3(0, 6.2, 0), Vector3(1, 1.35, 1))


## [param way] is where its arm points to.
static func _add_lamp(shapes: Shapes, foot: Vector3, way: float) -> void:
	shapes.cylinder(CafePaint.iron, 0.04, 0.07, 3.1, foot + Vector3(0, 1.55, 0), Vector3.ZERO, 8)
	shapes.box(CafePaint.iron, Vector3(0.5, 0.04, 0.04), foot + Vector3(0.2 * way, 3.1, 0))
	shapes.ball(CafePaint.lamp, 0.12, foot + Vector3(0.42 * way, 2.98, 0))


static func _paint(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 1.0
	return paint
