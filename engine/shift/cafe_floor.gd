class_name CafeFloor
extends RefCounted
## Where everything stands in the café, and how the waiter gets around it.
##
## 100 units are one metre. The middle of the room is x = 0. The door is at the top, the
## counter at the bottom.

const MAX_TABLES := 8
const LEFT := -460.0
const TOP := 60.0
const CELL := 20.0
const COLUMNS := 46
const CENTER_Y := 900.0
## Chairs around a table.
const CHAIRS: PackedVector2Array = [Vector2(-100, 0), Vector2(100, 0), Vector2(0, -100), Vector2(0, 100)]
## Distances of the rows from the middle, for one to four rows. Leave the inner type out:
## Godot does not convert lists inside a constant list, and would read zeros.
const ROWS: Array[Array] = [[-150], [-320, 40], [-390, -75, 240], [-430, -160, 110, 380]]
## Four rows need a deeper room.
const EXTRA_DEPTH := 140.0
## At a party there is a stage between the last tables and the counter. It faces the guests and the
## door, and its acts stand on both sides of it, with room for the waiter in between.
const STAGE_DEPTH := 200.0
const STAGE_MIDDLE := Vector2(0, 1400)
const STAGE_HALF := Vector2(160, 120)
const ACT_SIDE := 340.0
const ACT_HALF := Vector2(80, 100)
## Chairs taken by one to four people. The first one faces the viewer. Left and right are
## swapped at the tables on the right, so that nobody sits with their back to the aisle first.
const SEATS: Array[Array] = [[2], [2, 0], [2, 0, 1], [2, 0, 1, 3]]
## From where people come in, on the pavement and beside the café.
const STREET := Vector2(560, 120)
const ENTRANCE := Vector2(0, 150)
const GUEST_SPEED := 260.0
## Friends walk in one behind the other.
const FILE_GAP := 75.0
const SITTING_DOWN := 0.75
## How far beside a chair someone stands before sitting down.
const BESIDE := 52.0
## How far the waiter stands from the middle of a table.
const REACH := Vector2(97, 82)

var tables: PackedVector2Array = []
var depth := 0.0
var has_stage := false

var _grid := AStarGrid2D.new()


func _init(table_count: int, for_party := false) -> void:
	has_stage = for_party
	_place_tables(clampi(table_count, 2, MAX_TABLES))
	if has_stage:
		depth += STAGE_DEPTH
	_grid.region = Rect2i(0, 0, COLUMNS, ceili((1700.0 + depth - TOP) / CELL))
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = Vector2(LEFT, TOP) + _grid.cell_size / 2.0
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_block_furniture()
	if has_stage:
		_block(STAGE_MIDDLE, STAGE_HALF)
		for side: float in [-1.0, 1.0]:
			_block(STAGE_MIDDLE + Vector2(ACT_SIDE * side, 0), ACT_HALF)


## Where the waiter picks up orders and rests.
func counter_spot() -> Vector2:
	return Vector2(-160, 1430 + depth)


## Where the waiter stands to talk to a table: on the side of the aisle.
func table_spot(table: int) -> Vector2:
	var at := tables[table]
	return at + Vector2(-REACH.x if at.x > 0 else REACH.x, REACH.y)


## The chairs that a party of [param count] takes at a table.
func seats(table: int, count: int) -> PackedInt32Array:
	var chosen: PackedInt32Array = []
	for chair: int in SEATS[clampi(count, 1, SEATS.size()) - 1]:
		chosen.append(1 - chair if chair < 2 and tables[table].x > 0 else chair)
	return chosen


func chair_spot(table: int, chair: int) -> Vector2:
	return tables[table] + CHAIRS[chair]


## Where someone stands before sitting down on a chair: beside it, on the side that is free.
func beside_chair(table: int, chair: int) -> Vector2:
	var across := CHAIRS[chair].orthogonal().normalized() * BESIDE
	var spot := chair_spot(table, chair)
	# The aisle is in the middle of the room, the door at the top.
	if absf(across.x) > 0.5:
		across.x = -absf(across.x) * signf(spot.x)
	else:
		across.y = -absf(across.y)
	return spot - across if is_blocked(spot + across) else spot + across


## The way from the pavement to a chair. [param side] is -1 or 1: the side they come from.
func way_in(table: int, chair: int, side: float) -> PackedVector2Array:
	var way: PackedVector2Array = [Vector2(STREET.x * side, STREET.y), ENTRANCE]
	way.append_array(walk(ENTRANCE, beside_chair(table, chair)))
	return way


## Seconds until a party of [param count] has come in and sat down.
func arrival_time(table: int, count: int) -> float:
	var longest := 0.0
	var chosen := seats(table, count)
	for i in chosen.size():
		var way := way_in(table, chosen[i], 1.0)
		var length := i * FILE_GAP
		for step in range(1, way.size()):
			length += way[step].distance_to(way[step - 1])
		longest = maxf(longest, length)
	return longest / GUEST_SPEED + SITTING_DOWN


## The shortest walk between two points, with the needless corners taken out.
func walk(from: Vector2, to: Vector2) -> PackedVector2Array:
	var steps := _grid.get_point_path(_free_cell(from), _free_cell(to))
	if steps.is_empty():
		return [to]
	var path: PackedVector2Array = []
	var at := 0
	while at < steps.size() - 1:
		var next := steps.size() - 1
		while next > at + 1 and not _sees(steps[at], steps[next]):
			next -= 1
		path.append(steps[next])
		at = next
	if path and not is_blocked(to):
		path[-1] = to
	else:
		path.append(to)
	return path


func is_blocked(point: Vector2) -> bool:
	return _grid.is_point_solid(_cell(point))


func _place_tables(count: int) -> void:
	var row_count := ceili(count / 2.0)
	depth = EXTRA_DEPTH if row_count == ROWS.size() else 0.0
	for row in row_count:
		var y: float = CENTER_Y + ROWS[row_count - 1][row]
		if count - row * 2 > 1:
			tables.append(Vector2(-250, y))
			tables.append(Vector2(250, y))
		else:
			tables.append(Vector2(250 if row % 2 else -250, y))


func _block_furniture() -> void:
	for table in tables:
		_block(table, Vector2(83, 83))
		for chair in CHAIRS:
			_block(table + chair, Vector2(36, 36))
	# Counter, coal corner and pillar at the back; walls and plants at the door.
	_block(Vector2(-285, 1460 + depth), Vector2(104, 179))
	_block(Vector2(375, 1510 + depth), Vector2(74, 149))
	_block(Vector2(230, 1420 + depth), Vector2(56, 56))
	for side: float in [-1.0, 1.0]:
		_block(Vector2(335 * side, 240), Vector2(165, 34))
		_block(Vector2(175 * side, 180), Vector2(28, 28))
	_block(Vector2(405, 325), Vector2(66, 73))
	_block(Vector2(-420, 330), Vector2(32, 32))


func _block(center: Vector2, half: Vector2) -> void:
	for y in _grid.region.size.y:
		for x in COLUMNS:
			var away := (_grid.get_point_position(Vector2i(x, y)) - center).abs()
			if away.x < half.x and away.y < half.y:
				_grid.set_point_solid(Vector2i(x, y))


func _cell(point: Vector2) -> Vector2i:
	var cell := Vector2i(((point - Vector2(LEFT, TOP)) / CELL).floor())
	return cell.clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)


## The cell of a point, or the nearest one that is free.
func _free_cell(point: Vector2) -> Vector2i:
	var cell := _cell(point)
	if not _grid.is_point_solid(cell):
		return cell
	var best := cell
	var best_distance := INF
	for y in _grid.region.size.y:
		for x in COLUMNS:
			var distance := _grid.get_point_position(Vector2i(x, y)).distance_squared_to(point)
			if distance < best_distance and not _grid.is_point_solid(Vector2i(x, y)):
				best = Vector2i(x, y)
				best_distance = distance
	return best


func _sees(from: Vector2, to: Vector2) -> bool:
	var checks := ceili(from.distance_to(to) / 7.0)
	for i in range(1, checks):
		if is_blocked(from.lerp(to, float(i) / checks)):
			return false
	return true
