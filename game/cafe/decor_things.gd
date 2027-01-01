class_name DecorThings
extends Node3D
## More of what the player bought: the food stations, the staff, and what makes the café pretty.
## See also [BoughtThings].

const RUG_WIDTH := 1.5
const WALL := CafeRoom.WIDTH / 2.0
const BULBS: Array[Color] = [Color("ff6a4a"), Color("ffd34d"), Color("5ad08a"), Color("5ab4ff"), Color("ff8ad0")]
## Who stands where: look to name, place, the way they face and what they do.
const STAFF: Dictionary[String, Array] = {
	"helper": ["samir", Vector3(-1.4, 0, -5.4), 0.35, PersonMoves.Act.WRITE],
	"cashier": ["awatef", Vector3(-1.6, 0, 6.6), -0.5, PersonMoves.Act.WRITE],
}

var _depth := 0.0
## On a big night everyone who works here looks towards the door, as the viewer is there.
var _is_party := false
var _staff: Array[Person3D] = []
var _record: Node3D


func _init(cafe_floor: CafeFloor, looks: Dictionary[String, int]) -> void:
	_depth = cafe_floor.depth / 100.0
	_is_party = cafe_floor.has_stage
	for look in looks:
		match look:
			"grill":
				_place_grill(looks[look])
			"case":
				_place_case(looks[look])
			"plants":
				_hang_plants()
			"lights":
				_hang_lights()
			"sign":
				_light_the_sign()
			"gramophone":
				_place_gramophone()
			"lamps":
				_place_lamps()
			"rug":
				_lay_rug()
			"fountain":
				_build_fountain()
			"helper", "cashier":
				_hire(look)


func _process(delta: float) -> void:
	for person in _staff:
		person.step(delta)
	if _record:
		_record.rotation.y += delta * 4.0


func _hire(look: String) -> void:
	var about: Array = STAFF[look]
	var model := Content.person_model(about[0])
	if model == null:
		return
	var person := Person3D.new(model)
	person.position = about[1] + (Vector3(0, 0, _depth) if about[1].z > 0.0 else Vector3.ZERO)
	person.facing = PI - about[2] if _is_party else about[2]
	person.rotation.y = person.facing
	person.act = about[3]
	add_child(person)
	_staff.append(person)


## A charcoal grill with skewers. Every level makes it longer.
func _place_grill(level: int) -> void:
	var shapes := Shapes.new()
	var foot := Vector3(2.5, 0, 6.9 + _depth)
	var length := 0.7 + 0.3 * level
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.17, 0.17]:
			shapes.cylinder(CafePaint.iron, 0.02, 0.025, 0.75, foot + Vector3(x * (length / 2.0 - 0.06), 0.37, z), Vector3.ZERO, 6)
	shapes.box(CafePaint.iron, Vector3(length, 0.2, 0.44), foot + Vector3(0, 0.82, 0))
	shapes.box(CafePaint.fire, Vector3(length - 0.08, 0.02, 0.34), foot + Vector3(0, 0.915, 0))
	for i in 3 + level * 3:
		var x := (float(i) / (2 + level * 3) - 0.5) * (length - 0.18)
		shapes.cylinder(CafePaint.steel, 0.007, 0.007, 0.62, foot + Vector3(x, 0.97, 0), Vector3(PI / 2, 0, 0), 4)
		shapes.cylinder(CafePaint.wood if i % 3 else CafePaint.leaf, 0.03, 0.03, 0.32, foot + Vector3(x, 0.975, 0), Vector3(PI / 2, 0, 0), 8)
	_add(shapes)
	var smoke := Furniture.steam(0.6, 0.6)
	smoke.position = foot + Vector3(0, 1.05, 0)
	add_child(smoke)


## A glass case with sweets, beside the door. Every level fills one more shelf.
func _place_case(level: int) -> void:
	var shapes := Shapes.new()
	var foot := Vector3(-3.0, 0, -5.95)
	shapes.box(CafePaint.dark_wood, Vector3(1.5, 0.45, 0.6), foot + Vector3(0, 0.225, 0))
	shapes.box(CafePaint.brass, Vector3(1.52, 0.03, 0.62), foot + Vector3(0, 0.46, 0))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		shapes.box(CafePaint.brass, Vector3(0.03, 1.0, 0.03), foot + Vector3(corner.x * 0.735, 0.97, corner.y * 0.285))
	shapes.box(CafePaint.awning, Vector3(1.6, 0.05, 0.7), foot + Vector3(0, 1.5, 0))
	var sweets: Array[Material] = [CafePaint.wood, CafePaint.cream, CafePaint.pink, CafePaint.ginger, CafePaint.red]
	for shelf in mini(level, 3):
		var y := 0.5 + shelf * 0.32
		shapes.box(CafePaint.china, Vector3(1.42, 0.02, 0.5), foot + Vector3(0, y, 0))
		for i in 10:
			var spot := foot + Vector3((i % 5 - 2) * 0.27, y + 0.05, (i / 5) * 0.24 - 0.1)
			shapes.ball(sweets[(i + shelf) % sweets.size()], 0.075, spot, Vector3(1.2, 0.7, 1), 8)
	shapes.box(CafePaint.glass, Vector3(1.45, 0.98, 0.01), foot + Vector3(0, 0.97, 0.3))
	_add(shapes)


## Baskets with trailing leaves along the walls.
func _hang_plants() -> void:
	var shapes := Shapes.new()
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var at := Vector3((WALL - 0.4) * side, 2.75, -4.9 + i * (3.1 + _depth / 3.0))
			shapes.pipe(CafePaint.iron, [Vector3(0.4 * side, 0.55, 0), Vector3(0.1 * side, 0.6, 0), Vector3(0, 0.4, 0)], 0.014, at)
			shapes.lathe(CafePaint.clay, [Vector2(0.001, -0.02), Vector2(0.12, 0), Vector2(0.2, 0.14), Vector2(0.18, 0.15)], at, 1.0, 12)
			for leaf in 11:
				var out := Vector3(1, 0, 0).rotated(Vector3.UP, leaf * 2.4)
				var fall := 0.25 + 0.5 * fposmod(leaf * 0.37, 1.0)
				shapes.pipe(CafePaint.leaf, [Vector3(0, 0.14, 0), out * 0.22 + Vector3(0, 0.22, 0),
					out * 0.32 - Vector3(0, fall, 0)], 0.024, at, Vector3.ZERO, 4)
			shapes.ball(CafePaint.red if i % 2 else CafePaint.pink, 0.05, at + Vector3(-0.14 * side, 0.2, 0.1), Vector3.ONE, 6)
	_add(shapes)


## Coloured bulbs from wall to wall, as on a feast day.
func _hang_lights() -> void:
	var shapes := Shapes.new()
	for row in 3:
		var z := -4.8 + row * (2.6 + _depth / 3.0)
		var wire: PackedVector3Array = []
		for i in 13:
			var along := i / 12.0
			wire.append(Vector3(lerpf(-WALL, WALL, along), 3.35 - sin(along * PI) * 0.35, z + (along - 0.5) * (1.4 if row % 2 else -1.4)))
		shapes.pipe(CafePaint.iron, wire, 0.007, Vector3.ZERO, Vector3.ZERO, 4)
		for i in range(1, 12):
			shapes.ball(CafePaint.bulb(BULBS[(i + row) % BULBS.size()]), 0.075, wire[i] - Vector3(0, 0.09, 0), Vector3(1, 1.3, 1), 7)
	_add(shapes)


## A row of lamps all around the sign.
func _light_the_sign() -> void:
	var shapes := Shapes.new()
	for i in 17:
		var x := lerpf(-2.0, 2.0, i / 16.0)
		for y: float in [2.76, 3.5]:
			shapes.ball(CafePaint.lamp, 0.045, Vector3(x, y, CafeRoom.FRONT + 0.26 - (y - 3.12) * 0.12), Vector3.ONE, 7)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			shapes.ball(CafePaint.lamp, 0.045, Vector3(2.0 * side, 2.94 + i * 0.18, CafeRoom.FRONT + 0.25), Vector3.ONE, 7)
		shapes.box(CafePaint.brass, Vector3(0.05, 0.8, 0.12), Vector3(2.07 * side, 3.13, CafeRoom.FRONT + 0.16), Vector3(-0.12, 0, 0))
	CafeRoom.hang_over_door(_add(shapes))


func _place_gramophone() -> void:
	var shapes := Shapes.new()
	var foot := Vector3(4.1, 0, 4.1 + _depth)
	shapes.box(CafePaint.dark_wood, Vector3(0.6, 0.62, 0.6), foot + Vector3(0, 0.31, 0))
	shapes.box(CafePaint.wood, Vector3(0.5, 0.2, 0.5), foot + Vector3(0, 0.72, 0))
	var up := foot + Vector3(-0.02, 0.83, 0)
	shapes.pipe(CafePaint.brass, [Vector3(0.2, 0, -0.18), Vector3(0.24, 0.3, -0.18), Vector3(0.1, 0.48, -0.1)], 0.025, up)
	_add(shapes)
	var horn := Shapes.new()
	horn.lathe(CafePaint.brass, [Vector2(0.03, 0), Vector2(0.05, 0.14), Vector2(0.12, 0.3), Vector2(0.33, 0.44),
		Vector2(0.36, 0.44), Vector2(0.14, 0.27), Vector2(0.04, 0)], Vector3.ZERO, 1.0, 16)
	var node := _add(horn)
	node.position = up + Vector3(0.1, 0.46, -0.1)
	node.rotation = Vector3(0.7, 0, 0.75)
	var record := Shapes.new()
	record.cylinder(CafePaint.coal, 0.19, 0.19, 0.012, Vector3.ZERO, Vector3.ZERO, 24)
	record.cylinder(CafePaint.red, 0.06, 0.06, 0.014, Vector3(0.004, 0.001, 0), Vector3.ZERO, 12)
	_record = _add(record)
	_record.position = up + Vector3(-0.04, 0.01, 0.04)


## Two lamp posts on the pavement.
func _place_lamps() -> void:
	var shapes := Shapes.new()
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(2.6 * side, 0, CafeRoom.FRONT - 0.9)
		shapes.lathe(CafePaint.iron, [Vector2(0.17, 0), Vector2(0.15, 0.2), Vector2(0.06, 0.32), Vector2(0.045, 1.6),
			Vector2(0.035, 3.7)], foot, 1.0, 10)
		shapes.cylinder(CafePaint.lamp, 0.19, 0.11, 0.42, foot + Vector3(0, 3.95, 0), Vector3.ZERO, 6)
		shapes.cylinder(CafePaint.brass, 0.02, 0.24, 0.2, foot + Vector3(0, 4.26, 0), Vector3.ZERO, 6)
	CafeRoom.hang_over_door(_add(shapes))
	for side: float in [-1.0, 1.0]:
		var light := OmniLight3D.new()
		light.position = Vector3(2.4 * side, 3.4, CafeRoom.FRONT + 0.8)
		light.light_color = Color("ffd08a")
		light.light_energy = 0.5
		light.omni_range = 5.0
		add_child(light)


## A kilim down the aisle.
func _lay_rug() -> void:
	var length := 7.4 + _depth
	var node := MeshInstance3D.new()
	node.mesh = rug(length)
	node.position = Vector3(0, 0.012, length / 2.0 - 5.3)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## A kilim of this length, flat on the floor.
static func rug(length: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		tool.set_normal(Vector3.UP)
		tool.set_uv(Vector2(corner.x, corner.y * roundf(length / RUG_WIDTH)))
		tool.add_vertex(Vector3((corner.x - 0.5) * RUG_WIDTH, 0, (corner.y - 0.5) * length))
	tool.set_material(CafePaint.rug)
	return tool.commit()


## A small mosaic fountain near the counter.
func _build_fountain() -> void:
	var shapes := Shapes.new()
	var foot := Vector3(0.6, 0, 6.45 + _depth)
	shapes.lathe(CafePaint.dado, [Vector2(0.62, 0), Vector2(0.66, 0.3), Vector2(0.7, 0.34), Vector2(0.6, 0.35),
		Vector2(0.56, 0.2)], foot, 1.0, 8)
	shapes.cylinder(CafePaint.water, 0.6, 0.6, 0.02, foot + Vector3(0, 0.27, 0), Vector3.ZERO, 16)
	shapes.lathe(CafePaint.marble, [Vector2(0.1, 0.2), Vector2(0.06, 0.5), Vector2(0.08, 0.62), Vector2(0.3, 0.72),
		Vector2(0.29, 0.74), Vector2(0.05, 0.7), Vector2(0.03, 0.92), Vector2(0.001, 0.95)], foot, 1.0, 16)
	shapes.cylinder(CafePaint.water, 0.26, 0.26, 0.01, foot + Vector3(0, 0.725, 0), Vector3.ZERO, 16)
	_add(shapes)
	var spray := Furniture.steam(0.14, 1.0)
	spray.position = foot + Vector3(0, 0.95, 0)
	spray.amount = 22
	spray.lifetime = 0.8
	spray.gravity = Vector3(0, -4.0, 0)
	spray.initial_velocity_min = 1.2
	spray.initial_velocity_max = 1.6
	add_child(spray)


func _add(shapes: Shapes) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shapes.build()
	add_child(node)
	return node
