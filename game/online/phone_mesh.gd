class_name PhoneMesh
## The parts of the telephone: black bakelite, a steel wheel with ten holes, and a cord covered with
## cloth, as it stood beside the till of every café. In metres.

const DIAL := 0.0455
const HIGH := 0.0022
const INNER := 0.0195
const MIDDLE := 0.0335
const HOLE := 0.0074
## A twelfth of the wheel belongs to every hole. Two of them have none.
const PARTS := 12
const SOLID := 2
const ROUND := 36
const CORNER := 6
## Rows of a body: how high, half as wide, half as deep, where its middle is, and how round its corners are.
const BODY: Array[Array] = [[0, 0.1, 0.096, 0, 0.02], [0.006, 0.107, 0.102, 0, 0.022], [0.03, 0.106, 0.1, -0.001, 0.022],
	[0.04, 0.099, 0.092, -0.006, 0.022], [0.07, 0.08, 0.069, -0.021, 0.02], [0.1, 0.066, 0.049, -0.036, 0.018],
	[0.116, 0.062, 0.041, -0.042, 0.016], [0.121, 0.056, 0.035, -0.042, 0.014]]
const POST: Array[Array] = [[0, 0.011, 0.03, 0, 0.008], [0.02, 0.009, 0.03, 0, 0.008], [0.03, 0.008, 0.026, 0, 0.007]]
const HANDLE: PackedVector3Array = [Vector3(-0.03, 0.118, -0.07), Vector3(-0.031, 0.136, -0.071), Vector3(-0.027, 0.146, -0.072),
	Vector3(0, 0.148, -0.072), Vector3(0.027, 0.146, -0.072), Vector3(0.031, 0.136, -0.071), Vector3(0.03, 0.118, -0.07)]
const GRIP: PackedVector3Array = [Vector3(-0.088, 0.02, 0), Vector3(-0.07, 0.033, 0), Vector3(-0.035, 0.041, 0), Vector3(0, 0.043, 0),
	Vector3(0.035, 0.041, 0), Vector3(0.07, 0.033, 0), Vector3(0.088, 0.02, 0)]
const EAR: PackedVector2Array = [Vector2(0.001, -0.016), Vector2(0.026, -0.017), Vector2(0.03, -0.012), Vector2(0.029, 0),
	Vector2(0.024, 0.016), Vector2(0.016, 0.028), Vector2(0.001, 0.03)]
const MOUTH: PackedVector2Array = [Vector2(0.001, -0.014), Vector2(0.028, -0.021), Vector2(0.034, -0.014), Vector2(0.031, 0),
	Vector2(0.023, 0.016), Vector2(0.016, 0.028), Vector2(0.001, 0.03)]
const SIDEWAYS := Vector3(0, 0, PI / 2.0)
const CORD_STEPS := 6

static var bakelite := _shiny(Color("1f1815"), 0.16, 0.05)
static var dull_bakelite := _shiny(Color("15100e"), 0.5, 0.0)
static var chrome := _shiny(Color("c9c8bf"), 0.22, 0.6)
static var old_chrome := _shiny(Color("a9a59a"), 0.36, 0.5)
static var cord_cloth := _shiny(Color("2a1d17"), 0.95, 0.0)
static var pencil_paint := _shiny(Color("c9912f"), 0.5, 0.0)


static func body() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.add(bakelite, _loft(BODY), Vector3.ZERO)
	shapes.box(dull_bakelite, Vector3(0.066, 0.026, 0.006), Vector3(0, 0.0175, 0.1))
	shapes.box(old_chrome, Vector3(0.06, 0.0215, 0.006), Vector3(0, 0.0175, 0.1012))
	for side: int in [-1, 1]:
		var x := side * 0.048
		shapes.add(bakelite, _loft(POST), Vector3(x, 0.114, -0.042))
		shapes.box(bakelite, Vector3(0.014, 0.02, 0.009), Vector3(x, 0.152, -0.068))
		shapes.box(bakelite, Vector3(0.014, 0.02, 0.009), Vector3(x, 0.152, -0.016))
		shapes.ball(chrome, 0.0042, Vector3(x, 0.146, -0.042), Vector3(1.1, 1, 1.5), 10)
	shapes.pipe(chrome, HANDLE, 0.0028, Vector3.ZERO, Vector3.ZERO, 8)
	return shapes.build()


## Along the x axis. Both ends look down.
static func handset() -> ArrayMesh:
	var shapes := Shapes.new().pipe(bakelite, GRIP, 0.0125, Vector3.ZERO, Vector3.ZERO, 14)
	shapes.lathe(bakelite, EAR, Vector3(-0.09, 0, 0), 1.0, 26)
	shapes.lathe(bakelite, MOUTH, Vector3(0.09, 0, 0), 1.0, 26)
	for x: float in [-0.09, 0.09]:
		shapes.cylinder(old_chrome, 0.0305, 0.0305, 0.0022, Vector3(x, -0.006, 0), Vector3.ZERO, 26)
	return shapes.build()


## What does not turn when somebody dials: the plate with the numbers, and the stop for the finger.
static func dial_plate(paint: TablePaint) -> ArrayMesh:
	var shapes := Shapes.new().cylinder(old_chrome, DIAL + 0.004, DIAL + 0.006, 0.005, Vector3(0, 0.0015, 0), Vector3.ZERO, 40)
	shapes.add(paint.of("dial_face"), disc(DIAL), Vector3(0, 0.0044, 0))
	shapes.box(chrome, Vector3(0.016, 0.003, 0.0045), Vector3(DIAL - 0.004, 0.0098, 0.0055), Vector3(0, 0.25, 0.12))
	shapes.cylinder(chrome, 0.0028, 0.0028, 0.009, Vector3(DIAL + 0.004, 0.006, 0.007), Vector3.ZERO, 10)
	return shapes.build()


static func dial_wheel(paint: TablePaint) -> ArrayMesh:
	var shapes := Shapes.new().add(chrome, _wheel(DIAL - 0.0005), Vector3(0, 0.0052, 0))
	shapes.cylinder(old_chrome, 0.0205, 0.0205, 0.003, Vector3(0, 0.0068, 0), Vector3.ZERO, 32)
	shapes.add(paint.of("dial_card"), disc(0.018), Vector3(0, 0.0085, 0))
	return shapes.build()


## A cord that curls [param turns] times on its way.
static func cord(way: PackedVector3Array, turns: int, curl := 0.0042, thick := 0.0017) -> ArrayMesh:
	var line := Curve3D.new()
	for i in way.size():
		var slope := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) / 6.0
		line.add_point(way[i], -slope, slope)
	line.bake_interval = 0.005
	var points: PackedVector3Array = []
	var steps := turns * CORD_STEPS
	for i in steps + 1:
		var place := line.sample_baked_with_rotation(line.get_baked_length() * i / steps, true)
		var angle := TAU * i / CORD_STEPS
		points.append(place * Vector3(cos(angle) * curl, sin(angle) * curl, 0))
	return Shapes.new().pipe(cord_cloth, points, thick, Vector3.ZERO, Vector3.ZERO, 5).build()


static func pencil() -> ArrayMesh:
	var shapes := Shapes.new().cylinder(pencil_paint, 0.0042, 0.0042, 0.13, Vector3(0, 0.0045, 0), SIDEWAYS, 6)
	shapes.cylinder(CafePaint.cream, 0.0008, 0.0042, 0.014, Vector3(-0.072, 0.0045, 0), SIDEWAYS, 6)
	shapes.cylinder(CafePaint.coal, 0.0002, 0.0012, 0.004, Vector3(-0.08, 0.0045, 0), SIDEWAYS, 6)
	return shapes.cylinder(CafePaint.red, 0.0042, 0.0042, 0.008, Vector3(0.069, 0.0045, 0), SIDEWAYS, 6).build()


## A round picture that lies on its back. Its top points to -z.
static func disc(radius: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_color(Color.WHITE)
	for i in ROUND:
		for point: Vector2 in [Vector2.ZERO, Vector2.from_angle(TAU * i / ROUND), Vector2.from_angle(TAU * (i + 1) / ROUND)]:
			tool.set_uv(Vector2(0.5, 0.5) + point * 0.5)
			tool.add_vertex(Vector3(point.x, 0, point.y) * radius)
	return tool.commit()


## A body through rounded rows, closed on top.
static func _loft(rows: Array[Array]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := (CORNER + 1) * 4
	var smooth := _between(rows)
	for row in smooth:
		for i in around + 1:
			tool.add_vertex(_on_row(row, i % around))
	for row in smooth.size() - 1:
		for i in around:
			var here := row * (around + 1) + i
			var above := here + around + 1
			for index: int in [here, here + 1, above, here + 1, above + 1, above]:
				tool.add_index(index)
	var top := (smooth.size() - 1) * (around + 1)
	tool.add_vertex(Vector3(0, smooth[-1][0], smooth[-1][3]))
	for i in around:
		for index: int in [top + i, top + i + 1, top + around + 1]:
			tool.add_index(index)
	tool.generate_normals()
	return tool.commit()


## Rows between the given ones, so that the outline is soft.
static func _between(rows: Array[Array]) -> Array[Array]:
	var smooth: Array[Array] = []
	for i in rows.size() - 1:
		for step in 4:
			var row := []
			for what in rows[i].size():
				row.append(cubic_interpolate(rows[i][what], rows[i + 1][what], rows[maxi(i - 1, 0)][what], rows[mini(i + 2, rows.size() - 1)][what],
					step / 4.0))
			smooth.append(row)
	smooth.append(rows[-1])
	return smooth


static func _on_row(row: Array, place: int) -> Vector3:
	@warning_ignore("integer_division")
	var corner := place / (CORNER + 1)
	var angle := (corner + float(place % (CORNER + 1)) / CORNER) * PI / 2.0
	var bend: float = row[4]
	var middle := Vector2(1 if corner in [0, 3] else -1, 1 if corner < 2 else -1) * (Vector2(row[1], row[2]) - Vector2.ONE * bend)
	var at := middle + Vector2.from_angle(angle) * bend
	return Vector3(at.x, row[0], row[3] + at.y)


## A flat ring with holes for the finger. The two parts without one are between 0 and 1.
static func _wheel(outer: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in PARTS:
		var turn := TAU * part / PARTS
		var half := PI / PARTS
		if part < SOLID:
			for i in 6:
				var a := turn - half + i * half / 3.0
				_face(tool, [_flat(INNER, a), _flat(outer, a), _flat(outer, a + half / 3.0), _flat(INNER, a + half / 3.0)], Vector3.UP)
			continue
		var rim := _around_hole(outer, half)
		for i in rim.size():
			var a := rim[i]
			var b := rim[(i + 1) % rim.size()]
			_face(tool, [_beside(a.x, HOLE, turn), _beside(a.x, a.y, turn), _beside(b.x, b.y, turn), _beside(b.x, HOLE, turn)], Vector3.UP)
			var down := Vector3.DOWN * HIGH
			var inwards := (_beside(a.x, 0.0, turn) - _beside(a.x, HOLE, turn)).normalized()
			_face(tool, [_beside(a.x, HOLE, turn) + down, _beside(a.x, HOLE, turn), _beside(b.x, HOLE, turn),
					_beside(b.x, HOLE, turn) + down], inwards)
	for i in ROUND * 2:
		var a := _flat(outer, TAU * i / ROUND / 2.0)
		var b := _flat(outer, TAU * (i + 1) / ROUND / 2.0)
		_face(tool, [a + Vector3.DOWN * HIGH, a, b, b + Vector3.DOWN * HIGH], Vector3(a.x, 0, a.z).normalized())
	return tool.commit()


## Angles around a hole, and how far the steel goes there.
static func _around_hole(outer: float, half: float) -> PackedVector2Array:
	var angles: Array[float] = []
	for corner: Vector2 in [Vector2(INNER, -half), Vector2(INNER, half), Vector2(outer, -half), Vector2(outer, half)]:
		angles.append((Vector2.from_angle(corner.y) * corner.x - Vector2(MIDDLE, 0)).angle())
	for i in ROUND:
		angles.append(TAU * i / ROUND - PI)
	angles.sort()
	var rim: PackedVector2Array = []
	for angle in angles:
		var near := HOLE
		var far := outer
		for i in 20:
			var middle := (near + far) / 2.0
			var point := Vector2(MIDDLE, 0) + Vector2.from_angle(angle) * middle
			if point.length() > INNER and point.length() < outer and absf(point.angle()) < half:
				near = middle
			else:
				far = middle
		rim.append(Vector2(angle, near))
	return rim


static func _flat(radius: float, angle: float) -> Vector3:
	return Vector3(cos(angle) * radius, HIGH, -sin(angle) * radius)


## A point as seen from the middle of a hole.
static func _beside(angle: float, away: float, turn: float) -> Vector3:
	var point := (Vector2(MIDDLE, 0) + Vector2.from_angle(angle) * away).rotated(turn)
	return Vector3(point.x, HIGH, -point.y)


static func _face(tool: SurfaceTool, corners: Array[Vector3], normal: Vector3) -> void:
	var order := [0, 1, 2, 0, 2, 3]
	if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0.0:
		order.reverse()
	tool.set_normal(normal)
	for corner: int in order:
		tool.add_vertex(corners[corner])


static func _shiny(color: Color, roughness: float, metal: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = roughness
	paint.metallic = metal
	paint.metallic_specular = 0.7
	return paint
