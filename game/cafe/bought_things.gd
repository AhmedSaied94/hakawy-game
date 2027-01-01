class_name BoughtThings
extends Node3D
## What the player bought in the shop, where it can be seen in the café.
##
## More levels bring more of the same thing, as far as there is room.

const WALL := CafeRoom.WIDTH / 2.0
const FAN_SPEED := 5.0
const LANTERN_LIGHT := Color("ffb45e")
const TV_FLICKER := 0.18
const TV_TURN := 0.55
## Where the fans hang on a big night: behind the banner and near the door, so that they hide
## neither the stage nor its banner from there.
const FANS_AT_PARTY: PackedFloat32Array = [8.2, -2.6, -4.9]

var _floor: CafeFloor
var _depth := 0.0
var _fans: Array[Node3D] = []
var _screens: Array[StandardMaterial3D] = []
var _time := 0.0


## [param looks] maps a look, as in "look.fan" of [EngineInfo], to its level.
func _init(cafe_floor: CafeFloor, looks: Dictionary[String, int], stage: Dictionary) -> void:
	_floor = cafe_floor
	_depth = cafe_floor.depth / 100.0
	for look in looks:
		match look:
			"stove":
				_place_stoves(looks[look])
			"grinder":
				_place_grinder(looks[look])
			"till":
				_place_till(looks[look])
			"fan":
				_hang_fans(looks[look])
			"tv":
				_place_tvs(looks[look])
			"lanterns":
				_hang_lanterns()
			"cushions":
				_lay_cushions(looks[look], stage.get("backs", true))


func _process(delta: float) -> void:
	_time += delta
	for fan in _fans:
		fan.rotation.y += delta * FAN_SPEED
	for i in _screens.size():
		var light := 0.82 + TV_FLICKER * sin(_time * 7.0 + i) * sin(_time * 2.3)
		_screens[i].albedo_color = Color(0.78, 0.86, 0.95) * light


## The top of the counter. Its middle is at x 0, the end near the door at z -1.4.
func _on_counter(x: float, z: float) -> Vector3:
	return Vector3(-2.85 + x, 1.1, 5.6 + _depth + z)


## Brass paraffin stoves with a coffee pot each.
func _place_stoves(count: int) -> void:
	var shapes := Shapes.new()
	for i in mini(count, 3):
		var foot: Vector3 = [_on_counter(-0.12, 0.88), _on_counter(-0.12, 1.27), _on_counter(0.45, -1.2)][i]
		shapes.lathe(CafePaint.brass, [Vector2(0.001, 0), Vector2(0.15, 0), Vector2(0.17, 0.05), Vector2(0.14, 0.13),
			Vector2(0.03, 0.15)], foot, 1.0, 16)
		shapes.cylinder(CafePaint.iron, 0.07, 0.05, 0.05, foot + Vector3(0, 0.2, 0), Vector3.ZERO, 12)
		shapes.cylinder(CafePaint.fire, 0.06, 0.07, 0.05, foot + Vector3(0, 0.25, 0), Vector3.ZERO, 10)
		for leg in 3:
			var out := Vector3(0.13, 0, 0).rotated(Vector3.UP, TAU * leg / 3.0)
			shapes.cylinder(CafePaint.iron, 0.01, 0.01, 0.28, foot + out + Vector3(0, 0.18, 0), Vector3.ZERO, 5)
		shapes.cylinder(CafePaint.iron, 0.14, 0.14, 0.012, foot + Vector3(0, 0.31, 0), Vector3.ZERO, 14)
		shapes.lathe(CafePaint.copper, [Vector2(0.001, 0), Vector2(0.11, 0), Vector2(0.115, 0.06), Vector2(0.07, 0.15),
			Vector2(0.085, 0.21)], foot + Vector3(0, 0.32, 0), 1.0, 14)
		shapes.cylinder(CafePaint.dark_wood, 0.014, 0.018, 0.32, foot + Vector3(0.19, 0.52, 0), Vector3(0, 0, -1.2), 6)
	_add(shapes)


## A coffee mill with a crank. Better ones are bigger.
func _place_grinder(level: int) -> void:
	var shapes := Shapes.new()
	var foot := _on_counter(-0.45, 0.25)
	var zoom := 0.85 + 0.15 * level
	shapes.box(CafePaint.wood, Vector3(0.26, 0.22, 0.26) * zoom, foot + Vector3(0, 0.11, 0) * zoom)
	shapes.box(CafePaint.dark_wood, Vector3(0.3, 0.03, 0.3) * zoom, foot + Vector3(0, 0.23, 0) * zoom)
	shapes.box(CafePaint.dark_wood, Vector3(0.02, 0.1, 0.16) * zoom, foot + Vector3(0.135, 0.1, 0) * zoom)
	shapes.lathe(CafePaint.brass, [Vector2(0.05, 0.24), Vector2(0.07, 0.3), Vector2(0.14, 0.42), Vector2(0.13, 0.42)], foot, zoom, 16)
	shapes.pipe(CafePaint.steel, [Vector3(0, 0.36, 0) * zoom, Vector3(0, 0.5, 0) * zoom, Vector3(0.18, 0.54, 0.05) * zoom,
		Vector3(0.2, 0.55, 0.06) * zoom], 0.012, foot)
	shapes.ball(CafePaint.red, 0.035 * zoom, foot + Vector3(0.2, 0.59, 0.06) * zoom, Vector3.ONE, 10)
	_add(shapes)


## A brass cash register at the end of the counter, facing the guests.
func _place_till(level: int) -> void:
	var shapes := Shapes.new()
	var foot := _on_counter(0.3, 0.42)
	var body := CafePaint.brass if level > 1 else CafePaint.copper
	shapes.box(CafePaint.dark_wood, Vector3(0.5, 0.13, 0.5), foot + Vector3(0, 0.065, 0))
	shapes.box(CafePaint.brass, Vector3(0.02, 0.03, 0.1), foot + Vector3(0.26, 0.07, 0))
	shapes.box(body, Vector3(0.4, 0.2, 0.46), foot + Vector3(-0.03, 0.23, 0))
	shapes.box(body, Vector3(0.3, 0.16, 0.46), foot + Vector3(-0.06, 0.36, 0), Vector3(0, 0, -0.35))
	shapes.box(body, Vector3(0.12, 0.17, 0.4), foot + Vector3(-0.14, 0.52, 0))
	shapes.box(CafePaint.china, Vector3(0.02, 0.09, 0.28), foot + Vector3(-0.07, 0.53, 0))
	for i in 8:
		shapes.cylinder(CafePaint.china, 0.022, 0.022, 0.03,
			foot + Vector3(0.06 - (i / 4) * 0.09, 0.4 + (i / 4) * 0.035, (i % 4) * 0.1 - 0.15), Vector3(0, 0, -0.35), 8)
	shapes.pipe(CafePaint.steel, [Vector3(0, 0.25, -0.24), Vector3(0.03, 0.4, -0.29), Vector3(0.12, 0.5, -0.29)], 0.014, foot)
	shapes.ball(CafePaint.red, 0.035, foot + Vector3(0.13, 0.52, -0.29), Vector3.ONE, 8)
	_add(shapes)


## They hang from a thin pipe across the room, over the walkway and clear of the tables.
func _hang_fans(count: int) -> void:
	var along: PackedFloat32Array = [3.9 + _depth, -2.6, 0.7 + _depth / 2.0]
	if _floor.has_stage:
		along = FANS_AT_PARTY
	for i in mini(count, along.size()):
		var top := Vector3(0, 3.3, along[i])
		var pipe := Shapes.new()
		pipe.cylinder(CafePaint.brass, 0.05, 0.09, 0.08, top - Vector3(0, 0.09, 0), Vector3.ZERO, 12)
		pipe.cylinder(CafePaint.iron, 0.02, 0.02, 0.4, top - Vector3(0, 0.22, 0), Vector3.ZERO, 6)
		_add(pipe)
		var fan := Shapes.new()
		fan.lathe(CafePaint.brass, [Vector2(0.001, -0.07), Vector2(0.09, -0.05), Vector2(0.1, 0.03), Vector2(0.03, 0.08)], Vector3.ZERO, 1.0, 14)
		for blade in 5:
			var turn := TAU * blade / 5.0
			var out := Vector3(cos(turn), 0, -sin(turn))
			fan.box(CafePaint.brass, Vector3(0.16, 0.012, 0.05), out * 0.15, Vector3(0, turn, 0))
			fan.box(CafePaint.wood, Vector3(0.42, 0.015, 0.16), out * 0.4, Vector3(0.2, turn, 0))
			fan.cylinder(CafePaint.wood, 0.08, 0.08, 0.015, out * 0.61, Vector3(0.2, turn, 0), 12)
		var node := _add(fan)
		node.position = top - Vector3(0, 0.45, 0)
		_fans.append(node)


## A black and white set on a shelf, high on the wall where everyone can see it.
func _place_tvs(count: int) -> void:
	for i in mini(count, 2):
		var side := 1.0 if i == 0 else -1.0
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(0.78, 0.86, 0.95)
		_screens.append(glow)
		var shapes := Shapes.new()
		shapes.box(CafePaint.wood, Vector3(0.62, 0.05, 0.9), Vector3(0, -0.33, 0))
		for bracket: float in [-0.3, 0.3]:
			shapes.box(CafePaint.iron, Vector3(0.5, 0.03, 0.03), Vector3(-0.06, -0.45, bracket), Vector3(0, 0, -0.45))
		shapes.box(CafePaint.dark_wood, Vector3(0.46, 0.58, 0.8), Vector3.ZERO)
		shapes.box(CafePaint.iron, Vector3(0.03, 0.46, 0.54), Vector3(0.23, 0.01, 0.08))
		shapes.ball(glow, 0.25, Vector3(0.225, 0.01, 0.08), Vector3(0.18, 0.8, 0.95), 16)
		for knob: float in [0.12, -0.02]:
			shapes.cylinder(CafePaint.brass, 0.035, 0.035, 0.05, Vector3(0.24, knob, -0.3), Vector3(0, 0, PI / 2), 10)
		for lean: float in [-0.6, 0.6]:
			shapes.cylinder(CafePaint.steel, 0.006, 0.01, 0.55, Vector3(0, 0.53, lean * 0.42), Vector3(lean, 0, 0), 5)
		var node := _add(shapes)
		node.position = Vector3((WALL - 0.32) * side, 2.35, -1.4 if i == 0 else 0.9)
		# The screen looks into the room and a little towards the viewer, who is at the door on a
		# big night.
		var turn := -TV_TURN if _floor.has_stage else TV_TURN
		node.rotation.y = PI + turn if side > 0.0 else -turn


## Brass lanterns with coloured glass. They burn oil, so a blown fuse does not matter.
func _hang_lanterns() -> void:
	var shapes := Shapes.new()
	for side: float in [-1.0, 1.0]:
		for z: float in [-5.0, -0.4 + _depth / 2.0, 4.4 + _depth]:
			var at := Vector3((WALL - 0.28) * side, 2.5, z)
			shapes.pipe(CafePaint.iron, [Vector3(0.28 * side, 0.42, 0), Vector3(0.1 * side, 0.5, 0), Vector3(0, 0.36, 0)], 0.015, at)
			shapes.cylinder(CafePaint.brass, 0.02, 0.15, 0.14, at + Vector3(0, 0.27, 0), Vector3.ZERO, 6)
			shapes.cylinder(CafePaint.lamp, 0.12, 0.08, 0.32, at + Vector3(0, 0.04, 0), Vector3.ZERO, 6)
			shapes.cylinder(CafePaint.brass, 0.1, 0.05, 0.08, at - Vector3(0, 0.16, 0), Vector3.ZERO, 6)
			for bar in 6:
				var out := Vector3(0.105, 0, 0).rotated(Vector3.UP, TAU * bar / 6.0)
				shapes.cylinder(CafePaint.brass, 0.01, 0.008, 0.32, at + out + Vector3(0, 0.04, 0), Vector3.ZERO, 4)
	_add(shapes)
	for z: float in [-3.4, 3.4 + _depth]:
		var light := OmniLight3D.new()
		light.position = Vector3(0, 2.6, z)
		light.light_color = LANTERN_LIGHT
		light.light_energy = 0.45
		light.omni_range = 8.0
		add_child(light)


## A cushion on every chair, and from the second level one for the back too.
func _lay_cushions(level: int, has_backs: bool) -> void:
	var shapes := Shapes.new()
	var cloth := CafePaint.maroon if level < 3 else CafePaint.teal
	shapes.ball(cloth, 0.26, Vector3(0, Furniture.SEAT_HEIGHT + 0.02, 0.02), Vector3(1, 0.2, 1), 16)
	shapes.ball(CafePaint.brass, 0.022, Vector3(0, Furniture.SEAT_HEIGHT + 0.07, 0.02), Vector3(1, 0.5, 1), 8)
	if level > 1 and has_backs:
		shapes.ball(cloth, 0.2, Vector3(0, 0.84, -0.22), Vector3(1, 1.05, 0.28), 14)
	var places: Array[Transform3D] = []
	for table in _floor.tables:
		for chair in CafeFloor.CHAIRS:
			places.append(Transform3D(Basis(Vector3.UP, atan2(-chair.x, -chair.y)), CafeRoom.at(table + chair)))
	add_child(CafeRoom.many(shapes.build(), places))


func _add(shapes: Shapes) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shapes.build()
	add_child(node)
	return node
