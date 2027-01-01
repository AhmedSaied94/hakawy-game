class_name Furniture
## The things people sit at, drink from and smoke. Sizes are in metres.

const TABLE_HEIGHT := 0.86
const TABLE_RADIUS := 0.56
const SEAT_HEIGHT := 0.55
## What a drink is served in, if the pack does not say.
const USUAL_CUP := "glass"
const HOT_CUPS: PackedStringArray = ["glass", "cup", "mug", "plate"]

static var _cups: Dictionary[String, Mesh] = {}


## A round marble top on one iron leg with three feet.
static func table() -> Mesh:
	var shapes := Shapes.new()
	shapes.cylinder(CafePaint.marble, TABLE_RADIUS, TABLE_RADIUS, 0.035, Vector3(0, TABLE_HEIGHT - 0.017, 0), Vector3.ZERO, 32)
	shapes.cylinder(CafePaint.maroon, TABLE_RADIUS + 0.02, TABLE_RADIUS - 0.01, 0.05, Vector3(0, TABLE_HEIGHT - 0.045, 0), Vector3.ZERO, 32)
	shapes.lathe(CafePaint.iron, [Vector2(0.16, 0.8), Vector2(0.05, 0.74), Vector2(0.035, 0.6), Vector2(0.075, 0.5),
		Vector2(0.035, 0.4), Vector2(0.045, 0.22), Vector2(0.09, 0.14)], Vector3.ZERO, 1.0, 12)
	# A sugar bowl and an ashtray live on every table.
	shapes.lathe(CafePaint.china, [Vector2(0.001, 0), Vector2(0.05, 0), Vector2(0.065, 0.05), Vector2(0.05, 0.08),
		Vector2(0.001, 0.09)], Vector3(0.06, TABLE_HEIGHT, 0.02), 1.0, 10)
	shapes.cylinder(CafePaint.brass, 0.06, 0.05, 0.025, Vector3(-0.09, TABLE_HEIGHT + 0.012, -0.04), Vector3.ZERO, 10)
	for i in 3:
		var turn := Vector3(0, TAU * i / 3.0 + 0.5, 0)
		shapes.pipe(CafePaint.iron, [Vector3(0, 0.2, 0), Vector3(0.18, 0.17, 0), Vector3(0.3, 0.05, 0),
			Vector3(0.36, 0.03, 0)], 0.03, Vector3.ZERO, turn)
	return shapes.build()


## A bentwood chair with a straw seat. It faces +z.
static func chair() -> Mesh:
	var shapes := Shapes.new()
	shapes.cylinder(CafePaint.straw, 0.25, 0.25, 0.03, Vector3(0, SEAT_HEIGHT - 0.01, 0.02))
	shapes.cylinder(CafePaint.wood, 0.28, 0.27, 0.05, Vector3(0, SEAT_HEIGHT - 0.04, 0.02))
	for side: float in [-1.0, 1.0]:
		shapes.cylinder(CafePaint.wood, 0.026, 0.02, 0.52, Vector3(0.2 * side, 0.26, 0.2), Vector3(-0.08, 0, 0.06 * side), 8)
		shapes.cylinder(CafePaint.wood, 0.026, 0.02, 0.54, Vector3(0.18 * side, 0.26, -0.21), Vector3(0.12, 0, 0.06 * side), 8)
	var back: PackedVector3Array = [Vector3(-0.2, 0.52, -0.18), Vector3(-0.24, 0.85, -0.25), Vector3(-0.14, 1.09, -0.3),
		Vector3(0.14, 1.09, -0.3), Vector3(0.24, 0.85, -0.25), Vector3(0.2, 0.52, -0.18)]
	shapes.pipe(CafePaint.wood, back, 0.026)
	shapes.pipe(CafePaint.wood, [Vector3(-0.09, 0.53, -0.2), Vector3(-0.1, 0.8, -0.26), Vector3(0, 0.96, -0.29),
		Vector3(0.1, 0.8, -0.26), Vector3(0.09, 0.53, -0.2)], 0.018)
	return shapes.build()


static func tray() -> Mesh:
	var shapes := Shapes.new()
	shapes.cylinder(CafePaint.brass, 0.34, 0.31, 0.03, Vector3.ZERO, Vector3.ZERO, 26)
	shapes.lathe(CafePaint.copper, [Vector2(0.33, 0.01), Vector2(0.36, 0.045), Vector2(0.34, 0.045), Vector2(0.32, 0.016)],
		Vector3.ZERO, 1.0, 26)
	return shapes.build()


## Steam or smoke that rises from a point. [param size] is the width of a puff in metres.
static func steam(size: float, strength := 1.0) -> CPUParticles3D:
	var steam := CPUParticles3D.new()
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * size
	puff.material = CafePaint.steam
	steam.mesh = puff
	steam.amount = 7
	steam.lifetime = 1.8
	steam.preprocess = 1.0
	steam.direction = Vector3.UP
	steam.spread = 12.0
	steam.gravity = Vector3.ZERO
	steam.initial_velocity_min = 0.22
	steam.initial_velocity_max = 0.4
	steam.scale_amount_min = 0.6
	steam.scale_amount_max = 1.2
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.25, 1.0]
	fade.colors = [Color(1, 1, 1, 0), Color(1, 1, 1, strength), Color(1, 1, 1, 0)]
	steam.color_ramp = fade
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return steam


## A served drink or dish. [param cup] is "glass", "tall", "cup", "mug", "shisha", "plate",
## "slice" or "bowl".
static func drink(cup: String, color: Color) -> Mesh:
	var key := cup + color.to_html()
	if not _cups.has(key):
		_cups[key] = _make_drink(cup, CafePaint.drink(color))
	return _cups[key]


static func _add_plate(shapes: Shapes) -> void:
	shapes.cylinder(CafePaint.china, 0.13, 0.09, 0.02, Vector3(0, 0.014, 0), Vector3.ZERO, 20)
	shapes.lathe(CafePaint.china, [Vector2(0.12, 0.014), Vector2(0.175, 0.036), Vector2(0.165, 0.04),
		Vector2(0.12, 0.025)], Vector3.ZERO, 1.0, 20)


static func shisha(glass: Material, zoom := 1.15) -> Shapes:
	var shapes := Shapes.new()
	shapes.lathe(glass, [Vector2(0.001, 0), Vector2(0.13, 0), Vector2(0.16, 0.06), Vector2(0.15, 0.14),
		Vector2(0.06, 0.25), Vector2(0.045, 0.3), Vector2(0.07, 0.34), Vector2(0.04, 0.38)], Vector3.ZERO, zoom)
	shapes.lathe(CafePaint.brass, [Vector2(0.03, 0.36), Vector2(0.05, 0.44), Vector2(0.025, 0.5), Vector2(0.045, 0.6),
		Vector2(0.022, 0.66), Vector2(0.04, 0.76), Vector2(0.11, 0.79), Vector2(0.02, 0.81)], Vector3.ZERO, zoom, 12)
	shapes.lathe(CafePaint.clay, [Vector2(0.02, 0.81), Vector2(0.05, 0.86), Vector2(0.075, 0.93), Vector2(0.05, 0.93)], Vector3.ZERO, zoom, 12)
	shapes.ball(CafePaint.fire, 0.05 * zoom, Vector3(0, 0.94 * zoom, 0), Vector3(1, 0.6, 1), 8)
	shapes.pipe(CafePaint.red, [Vector3(0.05, 0.3, 0) * zoom, Vector3(0.2, 0.42, 0.05) * zoom,
		Vector3(0.24, 0.2, 0.12) * zoom, Vector3(0.12, 0.06, 0.22) * zoom], 0.016 * zoom)
	return shapes


static func _make_drink(cup: String, liquid: Material) -> Mesh:
	var shapes := Shapes.new()
	match cup:
		"shisha":
			return shisha(CafePaint.teal).build()
		"cup":
			shapes.cylinder(CafePaint.china, 0.14, 0.11, 0.02, Vector3(0, 0.01, 0))
			shapes.lathe(CafePaint.china, [Vector2(0.001, 0.015), Vector2(0.045, 0.015), Vector2(0.075, 0.11)], Vector3.ZERO, 1.0, 14)
			shapes.cylinder(liquid, 0.066, 0.066, 0.006, Vector3(0, 0.095, 0))
		"mug":
			shapes.lathe(CafePaint.china, [Vector2(0.001, 0), Vector2(0.07, 0), Vector2(0.08, 0.05), Vector2(0.08, 0.17)], Vector3.ZERO, 1.0, 14)
			shapes.cylinder(liquid, 0.074, 0.074, 0.006, Vector3(0, 0.155, 0))
			shapes.pipe(CafePaint.china, [Vector3(0.07, 0.14, 0), Vector3(0.13, 0.12, 0), Vector3(0.13, 0.06, 0), Vector3(0.07, 0.04, 0)], 0.013)
		"plate":
			_add_plate(shapes)
			for i in 3:
				shapes.cylinder(liquid, 0.032, 0.032, 0.17, Vector3(0.056 * (i - 1), 0.05, 0), Vector3(PI / 2, 0, 0), 10)
				for end: float in [-0.085, 0.085]:
					shapes.ball(liquid, 0.032, Vector3(0.056 * (i - 1), 0.05, end), Vector3.ONE, 8)
			shapes.ball(CafePaint.leaf, 0.026, Vector3(0.115, 0.045, 0.04), Vector3(1.4, 0.6, 1), 6)
			shapes.ball(CafePaint.red, 0.024, Vector3(0.11, 0.05, -0.05), Vector3.ONE, 8)
		"slice":
			_add_plate(shapes)
			shapes.box(liquid, Vector3(0.18, 0.05, 0.13), Vector3(0, 0.05, 0), Vector3(0, 0.35, 0))
			shapes.box(CafePaint.cream, Vector3(0.182, 0.012, 0.132), Vector3(0, 0.08, 0), Vector3(0, 0.35, 0))
			shapes.box(liquid, Vector3(0.18, 0.03, 0.13), Vector3(0, 0.1, 0), Vector3(0, 0.35, 0))
			shapes.ball(CafePaint.red, 0.024, Vector3(0, 0.13, 0), Vector3.ONE, 10)
		"bowl":
			shapes.lathe(CafePaint.teal, [Vector2(0.001, 0), Vector2(0.05, 0), Vector2(0.06, 0.02), Vector2(0.115, 0.095),
				Vector2(0.105, 0.095)], Vector3.ZERO, 1.0, 16)
			shapes.cylinder(CafePaint.brass, 0.112, 0.105, 0.012, Vector3(0, 0.08, 0), Vector3.ZERO, 16)
			shapes.ball(liquid, 0.1, Vector3(0, 0.088, 0), Vector3(1, 0.42, 1), 14)
			for i in 5:
				shapes.ball(liquid, 0.022, Vector3(0.05, 0.125, 0).rotated(Vector3.UP, TAU * i / 5.0), Vector3.ONE, 6)
		"tall":
			shapes.cylinder(liquid, 0.07, 0.05, 0.24, Vector3(0, 0.13, 0), Vector3.ZERO, 12)
			shapes.cylinder(CafePaint.glass, 0.08, 0.058, 0.3, Vector3(0, 0.15, 0), Vector3.ZERO, 12)
		_:
			shapes.cylinder(CafePaint.steel, 0.13, 0.11, 0.018, Vector3(0, 0.009, 0))
			shapes.cylinder(liquid, 0.066, 0.054, 0.15, Vector3(0, 0.095, 0), Vector3.ZERO, 12)
			shapes.cylinder(CafePaint.glass, 0.075, 0.06, 0.21, Vector3(0, 0.12, 0), Vector3.ZERO, 12)
	return shapes.build()
