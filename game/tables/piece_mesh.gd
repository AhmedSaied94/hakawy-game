class_name PieceMesh
extends RefCounted
## Builds a small thing in one piece, so that it is drawn in one step: soft-edged slabs, round parts,
## and pictures out of one sheet.

const ROUND := 26

var _tool := SurfaceTool.new()
## The size of one picture in the sheet, in parts of it, and how many are beside each other.
var _cell: Vector2
var _columns: int


func _init(cell := Vector2.ONE, columns := 1) -> void:
	_cell = cell
	_columns = columns
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## A block whose edges are cut off by [param cut]. It takes its colour from the middle of a picture.
func slab(size: Vector3, at: Vector3, cut: float, picture: int, dye := Color.WHITE) -> PieceMesh:
	var corners: Array[PackedVector3Array] = []
	for number in 8:
		var side := Vector3(1 if number & 1 else -1, 1 if number & 2 else -1, 1 if number & 4 else -1)
		var points: PackedVector3Array = []
		for axis in 3:
			var inset := Vector3.ONE * cut
			inset[axis] = 0.0
			points.append((size / 2.0 - inset) * side)
		corners.append(points)
	_tool.set_color(dye)
	_tool.set_uv(_place(picture, Vector2(0.5, 0.5)))
	for number in 8:
		_polygon([corners[number][0], corners[number][1], corners[number][2]], [Vector3.RIGHT, Vector3.UP, Vector3.BACK], at, number)
		for axis in 3:
			var next := number | 1 << axis
			if next == number:
				continue
			# An edge runs along one axis, between the two sides of the others.
			var a := (axis + 1) % 3
			var b := (axis + 2) % 3
			_polygon([corners[number][a], corners[next][a], corners[next][b], corners[number][b]],
				[_axis(a), _axis(a), _axis(b), _axis(b)], at, number)
	for axis in 3:
		for number: int in [0, 1 << axis]:
			var a := 1 << (axis + 1) % 3
			var b := 1 << (axis + 2) % 3
			var around: Array = [number, number | a, number | a | b, number | b].map(
				func(corner: int) -> Vector3: return corners[corner][axis])
			_polygon(around, [_axis(axis), _axis(axis), _axis(axis), _axis(axis)], at, number)
	return self


## A picture that lies at [param place], face up. Its top points to -z.
func picture(number: int, size: Vector2, place: Transform3D) -> PieceMesh:
	_tool.set_color(Color.WHITE)
	_tool.set_normal(place.basis.y.normalized())
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		_tool.set_uv(_place(number, corner))
		_tool.add_vertex(place * Vector3((corner.x - 0.5) * size.x, 0, (corner.y - 0.5) * size.y))
	return self


## Turns a line of (radius, height) around the upright axis. Every part of it has a colour of its own.
func turned(line: PackedVector2Array, dyes: PackedColorArray, blank: int) -> PieceMesh:
	_tool.set_uv(_place(blank, Vector2(0.5, 0.5)))
	for i in line.size() - 1:
		var along := (line[i + 1] - line[i]).normalized()
		_tool.set_color(dyes[i])
		for side in ROUND:
			var a := Vector3(cos(TAU * side / ROUND), 0, sin(TAU * side / ROUND))
			var b := Vector3(cos(TAU * (side + 1) / ROUND), 0, sin(TAU * (side + 1) / ROUND))
			for corner: Array in [[a, i], [b, i + 1], [a, i + 1], [a, i], [b, i], [b, i + 1]]:
				var out: Vector3 = corner[0]
				var point := line[corner[1]]
				_tool.set_normal(out * along.y - Vector3.UP * along.x)
				_tool.add_vertex(out * point.x + Vector3.UP * point.y)
	return self


func build(paint: Material) -> ArrayMesh:
	_tool.set_material(paint)
	return _tool.commit()


func _place(number: int, part: Vector2) -> Vector2:
	@warning_ignore("integer_division")
	return (Vector2(number % _columns, number / _columns) + part) * _cell


static func _axis(number: int) -> Vector3:
	var axis := Vector3.ZERO
	axis[number] = 1.0
	return axis


## Some corners around a middle. Their normals point away from the block, on the side of its corner
## [param number].
func _polygon(points: Array, normals: Array, at: Vector3, number: int) -> void:
	var side := Vector3(1 if number & 1 else -1, 1 if number & 2 else -1, 1 if number & 4 else -1)
	var outwards := Vector3.ZERO
	for normal: Vector3 in normals:
		outwards += normal * side
	for i in range(1, points.size() - 1):
		var order := [0, i, i + 1]
		var turn: Vector3 = (points[i] - points[0]).cross(points[i + 1] - points[0])
		if turn.dot(outwards) > 0.0:
			order.reverse()
		for corner: int in order:
			_tool.set_normal(normals[corner] * side)
			_tool.add_vertex(points[corner] + at)
