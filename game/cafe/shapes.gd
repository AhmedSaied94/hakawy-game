class_name Shapes
extends RefCounted
## Builds furniture out of simple pieces. All pieces of one material end up in one surface,
## so a whole room is drawn in a few steps.

const SMOOTH := 18
const BALL_SIDES := Vector2i(6, 12)
const SIDES_BY_SIZE := 40.0

## Everything added from now on is moved and turned by this.
var frame := Transform3D.IDENTITY

var _tools: Dictionary[Material, SurfaceTool] = {}


func box(material: Material, size: Vector3, at: Vector3, turn := Vector3.ZERO) -> Shapes:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(material, mesh, at, turn)


func cylinder(material: Material, top: float, bottom: float, height: float, at: Vector3, turn := Vector3.ZERO, sides := SMOOTH) -> Shapes:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	return add(material, mesh, at, turn)


## Nobody sees how round a bead is: the smaller a ball, the fewer sides it gets.
static func sides_of_ball(radius: float) -> int:
	return clampi(roundi(sqrt(radius) * SIDES_BY_SIZE), BALL_SIDES.x, BALL_SIDES.y)


func ball(material: Material, radius: float, at: Vector3, stretch := Vector3.ONE, sides := 12) -> Shapes:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = sides
	mesh.rings = sides / 2
	return add(material, mesh, at, Vector3.ZERO, stretch)


func plane(material: Material, size: Vector2, at: Vector3, turn := Vector3.ZERO) -> Shapes:
	var mesh := PlaneMesh.new()
	mesh.size = size
	return add(material, mesh, at, turn)


## The soft line that [method lathe] makes out of a few points.
static func turned_line(profile: PackedVector2Array) -> PackedVector2Array:
	var curve := Curve2D.new()
	for i in profile.size():
		var slope := (profile[mini(i + 1, profile.size() - 1)] - profile[maxi(i - 1, 0)]) / 6.0
		curve.add_point(profile[i], -slope, slope)
	return curve.tessellate(3, 10)


## The same for [method pipe].
static func bent_line(points: PackedVector3Array) -> PackedVector3Array:
	var curve := Curve3D.new()
	for i in points.size():
		var slope := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -slope, slope)
	return curve.tessellate(2, 12)


## Turns a profile of (radius, height) points around the upright axis, like a potter does.
func lathe(material: Material, profile: PackedVector2Array, at := Vector3.ZERO, zoom := 1.0, sides := SMOOTH) -> Shapes:
	var line := turned_line(profile)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size():
		var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		for side in sides + 1:
			var angle := TAU * side / sides
			var out := Vector3(cos(angle), 0, -sin(angle))
			tool.set_normal(out * along.y + Vector3.DOWN * along.x)
			tool.set_uv(Vector2(float(side) / sides, float(i) / line.size()))
			tool.add_vertex(out * line[i].x + Vector3.UP * line[i].y)
	_weave(tool, line.size(), sides)
	return add(material, tool.commit(), at, Vector3.ZERO, Vector3.ONE * zoom)


## A bent pipe through some points.
func pipe(material: Material, points: PackedVector3Array, radius: float, at := Vector3.ZERO, turn := Vector3.ZERO, sides := 6) -> Shapes:
	var line := bent_line(points)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side_way := Vector3.RIGHT
	for i in line.size():
		var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var up := along.cross(side_way if absf(along.dot(side_way)) < 0.95 else Vector3.UP).normalized()
		side_way = up.cross(along).normalized()
		for side in sides + 1:
			var angle := TAU * side / sides
			var out := side_way * cos(angle) + up * sin(angle)
			tool.set_normal(out)
			tool.set_uv(Vector2(float(side) / sides, float(i) / line.size()))
			tool.add_vertex(line[i] + out * radius)
	_weave(tool, line.size(), sides)
	return add(material, tool.commit(), at, turn)


func add(material: Material, mesh: Mesh, at: Vector3, turn := Vector3.ZERO, stretch := Vector3.ONE) -> Shapes:
	_tool_of(material).append_from(mesh, 0, frame * Transform3D(Basis.from_euler(turn) * Basis.from_scale(stretch), at))
	return self


## Takes in something that is built already, such as one palm of many.
func add_built(built: ArrayMesh, place: Transform3D) -> void:
	for surface in built.get_surface_count():
		_tool_of(built.surface_get_material(surface)).append_from(built, surface, frame * place)


func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for material in _tools:
		_tools[material].set_material(material)
		_tools[material].commit(mesh)
	return mesh


func _tool_of(material: Material) -> SurfaceTool:
	if not _tools.has(material):
		_tools[material] = SurfaceTool.new()
		_tools[material].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _tools[material]


## Joins rows of points into a skin.
func _weave(tool: SurfaceTool, rows: int, sides: int) -> void:
	for row in rows - 1:
		for side in sides:
			var a := row * (sides + 1) + side
			var b := a + sides + 1
			for index: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(index)
