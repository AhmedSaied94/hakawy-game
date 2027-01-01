class_name Recipe
## Furniture that is written down in a pack instead of in the game: a list of simple pieces.
##
## Each piece has a "shape", a "paint" from [CafePaint], and its sizes in metres:
##   box       size, at, turn
##   cylinder  radius [top, bottom], height, at, turn, sides
##   ball      radius, at, stretch
##   lathe     line of [radius, height], at, sides
##   pipe      line of [x, y, z], radius, at, turn
##   picture   picture from the pack instead of a paint, size [width, height], at, turn
## Two more put other pieces in place:
##   both      parts: on this side and, mirrored, on the other
##   ring      parts, count, from: around the middle, starting at an angle

const SIDES := 18
## Nobody sees how round a bead is: the smaller a piece, the fewer sides it gets.
const BALL_SIDES := Vector2i(6, 12)
const SIDES_BY_SIZE := 40.0
const PIPE_SIDES := 6
const WIRE_SIDES := 4
const WIRE := 0.0145


static func mesh(parts: Array) -> ArrayMesh:
	var shapes := Shapes.new()
	add(shapes, parts)
	return shapes.build()


static func add(shapes: Shapes, parts: Array) -> void:
	for part: Dictionary in parts:
		match part.shape:
			"both":
				add(shapes, part.parts)
				add(shapes, part.parts.map(_mirrored))
			"ring":
				var frame := shapes.frame
				for i in int(part.count):
					shapes.frame = frame * Transform3D(Basis(Vector3.UP, part.get("from", 0.0) + TAU * i / part.count), Vector3.ZERO)
					add(shapes, part.parts)
				shapes.frame = frame
			"picture":
				var sheet := QuadMesh.new()
				sheet.size = Vector2(part.size[0], part.size[1])
				var paint := CafePaint.cover(Content.thing_picture(part.picture))
				shapes.add(paint, sheet, _point(part.get("at", [0, 0, 0])), _point(part.get("turn", [0, 0, 0])))
			_:
				_add_piece(shapes, part, CafePaint.named(part.paint))


static func _add_piece(shapes: Shapes, part: Dictionary, paint: Material) -> void:
	var at := _point(part.get("at", [0, 0, 0]))
	var turn := _point(part.get("turn", [0, 0, 0]))
	var sides := int(part.get("sides", SIDES))
	match part.shape:
		"box":
			shapes.box(paint, _point(part.size), at, turn)
		"cylinder":
			shapes.cylinder(paint, part.radius[0], part.radius[1], part.height, at, turn, sides)
		"ball":
			shapes.ball(paint, part.radius, at, _point(part.get("stretch", [1, 1, 1])), _sides_of_ball(part.radius))
		"lathe":
			shapes.lathe(paint, PackedVector2Array(part.line.map(func(at_line: Array) -> Vector2: return Vector2(at_line[0], at_line[1]))),
				at, 1.0, sides)
		"pipe":
			shapes.pipe(paint, PackedVector3Array(part.line.map(_point)), part.radius, at, turn,
				WIRE_SIDES if part.radius < WIRE else PIPE_SIDES)


static func _sides_of_ball(radius: float) -> int:
	return clampi(roundi(sqrt(radius) * SIDES_BY_SIZE), BALL_SIDES.x, BALL_SIDES.y)


## The same piece on the other side. Every shape looks the same from the left and the right, so
## moving and turning it is enough.
static func _mirrored(part: Dictionary) -> Dictionary:
	var twin := part.duplicate()
	if part.has("at"):
		twin.at = [-part.at[0], part.at[1], part.at[2]]
	if part.has("turn"):
		twin.turn = [part.turn[0], -part.turn[1], -part.turn[2]]
	if part.shape == "pipe":
		twin.line = part.line.map(func(at: Array) -> Array: return [-at[0], at[1], at[2]])
	return twin


static func _point(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])
