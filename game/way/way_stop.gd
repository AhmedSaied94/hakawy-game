class_name WayStop
## One night on the way: a brass tray on a stone foot, and the number on an enamel plate, like
## the ones on old houses.

enum Kind { WON, NOW, SHUT }

const PLATE := 0.55
const STARS := 3
const PLATES: Dictionary[Kind, Color] = {Kind.WON: Color("22655c"), Kind.NOW: Color("a5301f"), Kind.SHUT: Color("5d5a52")}
const LETTERS := 120
const NUMBER_SIZE := 0.0044
const INK := Color("f6ecd2")


static func add(shapes: Shapes, at: Vector3, kind: Kind, stars := 0) -> void:
	shapes.frame = Transform3D(Basis.IDENTITY, at)
	var is_shut := kind == Kind.SHUT
	shapes.lathe(CafePaint.dark_cobble if is_shut else CafePaint.stone,
		[Vector2(0.001, 0.16), Vector2(0.6, 0.16), Vector2(0.7, 0.12), Vector2(0.74, 0)], Vector3.ZERO, 1.0, 26)
	shapes.lathe(CafePaint.tin if is_shut else CafePaint.brass, [Vector2(0.5, 0.17), Vector2(0.56, 0.175), Vector2(0.64, 0.25),
		Vector2(0.67, 0.26), Vector2(0.64, 0.22), Vector2(0.58, 0.15)], Vector3.ZERO, 1.0, 26)
	shapes.cylinder(CafePaint.plain(PLATES[kind]), PLATE, PLATE, 0.03, Vector3(0, 0.18, 0), Vector3.ZERO, 30)
	var ring := TorusMesh.new()
	ring.inner_radius = PLATE - 0.12
	ring.outer_radius = PLATE - 0.085
	ring.rings = 30
	ring.ring_segments = 4
	shapes.add(CafePaint.china, ring, Vector3(0, 0.19, 0))
	if is_shut:
		add_padlock(shapes, Vector3(0.5, 0.36, 0.34))
	elif kind == Kind.WON:
		for i in STARS:
			_add_star(shapes, CafePaint.gilt if i < stars else CafePaint.dark_cobble, Vector3((i - 1) * 0.42, 0.44 - absi(i - 1) * 0.05, -0.54))
	shapes.frame = Transform3D.IDENTITY


## The number, lying on the plate.
static func number(at: Vector3, text: String) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = SignLetters.FONT
	label.font_size = LETTERS
	label.outline_size = 0
	label.pixel_size = NUMBER_SIZE
	label.modulate = INK
	label.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), at + Vector3(0, 0.205, 0.02))
	return label


static func add_padlock(shapes: Shapes, at: Vector3) -> void:
	shapes.box(CafePaint.brass, Vector3(0.3, 0.24, 0.1), at)
	shapes.pipe(CafePaint.tin, [Vector3(-0.1, 0.1, 0), Vector3(-0.1, 0.24, 0), Vector3(0, 0.31, 0), Vector3(0.1, 0.24, 0),
		Vector3(0.1, 0.1, 0)], 0.025, at)
	shapes.cylinder(CafePaint.coal, 0.03, 0.03, 0.02, at + Vector3(0, 0.02, 0.05), Vector3(PI / 2.0, 0, 0), 10)
	shapes.box(CafePaint.coal, Vector3(0.02, 0.07, 0.02), at + Vector3(0, -0.03, 0.05))


static func _add_star(shapes: Shapes, paint: Material, at: Vector3) -> void:
	for i in 5:
		var angle := i * TAU / 5.0
		shapes.cylinder(paint, 0.0, 0.085, 0.2, at + Vector3(-sin(angle), cos(angle), 0) * 0.1, Vector3(0, 0, angle), 4)
	shapes.ball(paint, 0.07, at, Vector3(1, 1, 0.6), 8)
