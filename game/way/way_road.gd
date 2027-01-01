class_name WayRoad
## Where the way through a place winds from night to night, and its old paving.

## Metres between two stops.
const GAP := 3.0
## How far each stop is from the middle. A place with more nights starts over.
const SWAY: Array[float] = [-0.95, 1.05, -1.1, 1.1, -1.05, 1.0, -0.95, 1.15, -1.15, 1.0, -0.9, 0.2]
const WIDTH := 1.5
const ROWS_PER_STOP := 10
const STONES := 4
## How much of the way goes on in front of the first stop and behind the last one.
const BEFORE := 1.2
const AFTER := 1.0


## Where a stop is. The first one is the nearest.
static func stop(index: int) -> Vector3:
	return Vector3(SWAY[posmod(index, SWAY.size())], 0, -index * GAP)


## A point of the way. [param part] counts in stops: 2.5 is between the third and the fourth of
## [param count].
static func point(part: float, count: int) -> Vector3:
	var from := floori(part)
	var start := _corner(from, count)
	var end := _corner(from + 1, count)
	var left := part - from
	return Vector3(lerpf(start.x, end.x, smoothstep(0.0, 1.0, left)), 0, lerpf(start.z, end.z, left))


static func add_paving(shapes: Shapes, count: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var stones: Array[Material] = [CafePaint.cobble, CafePaint.pale_cobble, CafePaint.dark_cobble]
	var rows := roundi((count - 1 + BEFORE + AFTER) * ROWS_PER_STOP)
	for row in rows:
		var part := -BEFORE + float(row) / ROWS_PER_STOP
		var at := point(part, count)
		var ahead := point(part + 0.05, count) - at
		var turn := atan2(-ahead.x, -ahead.z)
		var side := Vector3.RIGHT.rotated(Vector3.UP, turn)
		shapes.box(CafePaint.dark_cobble, Vector3(WIDTH + 0.16, 0.05, 0.36), at + Vector3.UP * 0.01, Vector3(0, turn, 0))
		for i in STONES:
			var aside := (i - (STONES - 1) / 2.0 + (0.25 if row % 2 else -0.25)) * WIDTH / STONES
			shapes.box(stones[dice.randi() % stones.size()], Vector3(WIDTH / STONES - 0.05, 0.05, 0.25),
				at + side * aside + Vector3.UP * dice.randf_range(0.03, 0.045), Vector3(0, turn + dice.randf_range(-0.05, 0.05), 0))


static func _corner(index: int, count: int) -> Vector3:
	return stop(index) if index >= 0 and index < count else Vector3(0, 0, -index * GAP)
