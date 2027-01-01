class_name CafeRoom
extends Node3D
## The café as it stands before anyone comes in: floor, walls, counter, tables and chairs.
##
## [CafeFloor] says where things are. The counter is near the viewer, the open front with the
## street behind it is at the far end.

const WIDTH := 9.2
const WALL_HEIGHT := 3.4
const FRIDGE_AT := Vector3(4.12, 0, -5.8)
## The middle of the radio, which stands on the fridge, and how large it is.
const RADIO_AT := FRIDGE_AT + Vector3(0, 2.32, 0.02)
const RADIO_ZOOM := 0.33
const DADO_HEIGHT := 1.25
## The far end, and how far the room reaches towards the viewer.
const FRONT := -6.6
const BACK := 9.4
const DOOR_HALF := 1.9
const STREET_WIDTH := 18.0
## The picture is there more than once, side by side, for whoever looks from an angle.
const STREET_COPIES := 3
## How much of the street picture is above the ground, so that its houses stand on the road.
const STREET_LIFT := 0.14
const TILE_SIZE := 1.85
## The room for the name on the sign.
const SIGN_WIDTH := 3.55
const BORDER := 0.55
## Plants along the walls, where nobody sits.
const PLANTS_EVERY := 3.15
## Side of the room and distance along it.
const PHOTO_SPOTS: PackedVector2Array = [Vector2(-1, -4.4), Vector2(1, -3.4), Vector2(-1, -1.2), Vector2(1, 0.6)]

## Where the lamps of the café hang: how far from the wall and how high, and how far apart.
const LAMP_PLACE := Vector2(0.5, 3.35)
const LAMPS_EVERY := 3.9
## What only a camera at the counter draws, and what only one at the door does. Each of them would
## be looking at the back of it otherwise. See [method look_in].
const OVER_DOOR := 2
const BEHIND_COUNTER := 3
## The shelves on the wall behind the counter: how high, how long, and what stands on them.
const SHELVES: PackedFloat32Array = [1.62, 2.3]
const SHELF := Vector3(2.7, 0.06, 0.3)
const ON_SHELF := 9

var _floor: CafeFloor
var _depth := 0.0
## What the café looks like now: one of the stages in a pack.
var _stage: Dictionary


func _init(cafe_floor: CafeFloor, stage: Dictionary, street: Texture2D, is_night: bool, photos: Array[Texture2D] = []) -> void:
	_floor = cafe_floor
	_stage = stage
	_depth = cafe_floor.depth / 100.0
	_build_shell()
	if cafe_floor.has_stage:
		_build_back()
	_build_front()
	_build_street(street, is_night)
	_build_counter()
	_build_coal_corner()
	_build_old_things()
	_place_radio()
	_place_furniture()
	_hang_lamps()
	_hang_photos(photos)


## A point of [CafeFloor] in the room.
static func at(point: Vector2, height := 0.0) -> Vector3:
	return Vector3(point.x, height * 100.0, point.y - CafeFloor.CENTER_Y) / 100.0


## The other way around: the point of [CafeFloor] under something in the room.
static func under(place: Vector3) -> Vector2:
	return Vector2(place.x * 100.0, place.z * 100.0 + CafeFloor.CENTER_Y)


## What hangs over the door, or stands before it, would hide the café from whoever looks in from
## there.
static func hang_over_door(node: Node) -> void:
	_put_on_layer(node, OVER_DOOR)


## Tells a camera whether it looks in from the door or from the counter.
static func look_in(camera: Camera3D, is_at_door: bool) -> void:
	camera.set_cull_mask_value(OVER_DOOR, not is_at_door)
	camera.set_cull_mask_value(BEHIND_COUNTER, is_at_door)


static func _put_on_layer(node: Node, layer: int) -> void:
	if node is VisualInstance3D:
		node.layers = 1 << (layer - 1)
	for child in node.get_children():
		_put_on_layer(child, layer)


## Pictures of the places where the player won every night, oldest first.
static func photos_of_places() -> Array[Texture2D]:
	var found: Array[Texture2D] = []
	for place in Content.all.places_in_order():
		var nights := Array(Content.all.nights_of(place))
		var picture := Content.place_picture(place, "day")
		if picture and nights and nights.all(func(id: String) -> bool: return Progress.stars.has(id)):
			found.append(picture)
	return found


func _build_shell() -> void:
	var shapes := Shapes.new()
	var length := BACK + _depth - FRONT
	var middle := (BACK + _depth + FRONT) / 2.0
	add_child(_solid(_ground(Vector2(WIDTH, length)), Vector3(0, 0, middle), Vector3.ZERO, false))
	for side: float in [-1.0, 1.0]:
		var turn := Vector3(0, -PI / 2.0 * side, 0)
		var x := WIDTH / 2.0 * side
		add_child(_solid(_low_wall(length), Vector3(x, DADO_HEIGHT / 2.0, middle), turn, false))
		add_child(_solid(_high_wall(length), Vector3(x, (WALL_HEIGHT + DADO_HEIGHT) / 2.0, middle), turn, false))
		if not _stage.has("floor"):
			add_child(_solid(_sheet(CafePaint.border, Vector2(BORDER, length), BORDER),
				Vector3(x - BORDER / 2.0 * side, 0.006, middle), Vector3.ZERO, false))
		shapes.box(CafePaint.iron, Vector3(0.03, 0.035, length), Vector3(x - 0.01 * side, DADO_HEIGHT, middle))
		shapes.box(CafePaint.dark_wood, Vector3(0.06, 0.16, length), Vector3(x - 0.02 * side, 0.08, middle))
		shapes.box(CafePaint.plaster, Vector3(0.24, 0.05, length), Vector3(x + 0.12 * side, WALL_HEIGHT, middle))
	add_child(_solid(shapes.build()))


func _ground(area: Vector2) -> Mesh:
	if not _stage.has("floor"):
		return _sheet(CafePaint.tiles, area, TILE_SIZE)
	return _sheet(CafePaint.cover(Content.stage_picture(_stage.floor.picture)), area, _stage.floor.size)


func _high_wall(length: float) -> Mesh:
	var area := Vector2(length, WALL_HEIGHT - DADO_HEIGHT)
	return _pattern(area) if _stage.has("wall") else _upright(CafePaint.wall, area, 4.4)


## Poor walls are the same all the way down. Others have a band that takes the dirt.
func _low_wall(length: float) -> Mesh:
	var area := Vector2(length, DADO_HEIGHT)
	if _stage.has("dado"):
		return _upright(CafePaint.plain(Color(_stage.dado)), area, 1.0)
	return _pattern(area) if _stage.has("wall") else _upright(CafePaint.dado, area, 3.4)


func _pattern(area: Vector2) -> Mesh:
	var cover := CafePaint.cover(Content.stage_picture(_stage.wall.picture))
	return _repeated(cover, area, Vector2.ONE * _stage.wall.size, Vector3.RIGHT, Vector3.DOWN)


## What the front is made of under its windows.
func _under_windows() -> Material:
	if _stage.has("dado"):
		return CafePaint.plain(Color(_stage.dado))
	return CafePaint.dark_wood if _stage.has("wall") else CafePaint.dado


## The wall behind the counter, with the jars and the pots. It is there on a big night, when the
## viewer looks in from the door.
func _build_back() -> void:
	var back := Node3D.new()
	add_child(back)
	var place := Vector3(0, 0, BACK + _depth)
	var turn := Vector3(0, PI, 0)
	back.add_child(_solid(_low_wall(WIDTH), place + Vector3.UP * DADO_HEIGHT / 2.0, turn, false))
	back.add_child(_solid(_high_wall(WIDTH), place + Vector3.UP * (WALL_HEIGHT + DADO_HEIGHT) / 2.0, turn, false))
	var shapes := Shapes.new()
	shapes.frame = Transform3D(Basis(Vector3.UP, PI), place)
	shapes.box(CafePaint.iron, Vector3(WIDTH, 0.035, 0.03), Vector3(0, DADO_HEIGHT, 0.01))
	shapes.box(CafePaint.dark_wood, Vector3(WIDTH, 0.16, 0.06), Vector3(0, 0.08, 0.02))
	shapes.box(CafePaint.plaster, Vector3(WIDTH, 0.05, 0.24), Vector3(0, WALL_HEIGHT, -0.12))
	for side: float in [-1.0, 1.0]:
		for height in SHELVES:
			_fill_shelf(shapes, Vector3(2.75 * side, height, SHELF.z / 2.0))
	shapes.box(CafePaint.dark_wood, Vector3(1.5, 1.24, 0.06), Vector3(0, 2.24, 0.03))
	shapes.box(CafePaint.brass, Vector3(1.34, 1.08, 0.07), Vector3(0, 2.24, 0.03))
	shapes.box(CafePaint.old_glass, Vector3(1.26, 1.0, 0.08), Vector3(0, 2.24, 0.03))
	back.add_child(_solid(shapes.build()))
	_put_on_layer(back, BEHIND_COUNTER)


func _fill_shelf(shapes: Shapes, middle: Vector3) -> void:
	shapes.box(CafePaint.wood, SHELF, middle)
	var tins: Array[Material] = [CafePaint.red, CafePaint.brass, CafePaint.teal, CafePaint.copper, CafePaint.china]
	for i in ON_SHELF:
		var foot := middle + Vector3((i - (ON_SHELF - 1) / 2.0) * 0.29, SHELF.y / 2.0, 0)
		var paint := tins[(i * 2 + int(middle.y * 10.0)) % tins.size()]
		if i % 3 == 1:
			shapes.lathe(paint, [Vector2(0.001, 0), Vector2(0.11, 0), Vector2(0.13, 0.1), Vector2(0.06, 0.26), Vector2(0.08, 0.36)], foot, 1.0, 12)
		else:
			shapes.cylinder(paint, 0.1, 0.1, 0.3, foot + Vector3.UP * 0.15, Vector3.ZERO, 12)


## Wooden windows on both sides of a wide door, under the sign.
func _build_front() -> void:
	var span := WIDTH / 2.0 - DOOR_HALF
	var low := Shapes.new()
	for side: float in [-1.0, 1.0]:
		var x := (DOOR_HALF + span / 2.0) * side
		low.box(_under_windows(), Vector3(span, 0.95, 0.2), Vector3(x, 0.475, FRONT))
		low.box(CafePaint.wood, Vector3(span, 0.08, 0.32), Vector3(x, 0.98, FRONT))
	add_child(_solid(low.build()))
	var high := Node3D.new()
	add_child(high)
	_build_windows(high, span)
	_string_bulbs(high)
	for side: float in [-1.0, 1.0]:
		_hang_awning(high, (DOOR_HALF + span / 2.0) * side, span)
	var words := SignLetters.ours(SIGN_WIDTH)
	words.position = Vector3(0, 3.13, FRONT + 0.2)
	words.rotation.x = -0.12
	high.add_child(words)
	hang_over_door(high)


func _build_windows(front: Node3D, span: float) -> void:
	var shapes := Shapes.new()
	for side: float in [-1.0, 1.0]:
		var x := (DOOR_HALF + span / 2.0) * side
		shapes.box(CafePaint.old_glass, Vector3(span, 1.6, 0.02), Vector3(x, 1.8, FRONT))
		for i in 4:
			shapes.box(CafePaint.dark_wood, Vector3(0.08, 1.7, 0.14), Vector3((DOOR_HALF + 0.05 + (span - 0.1) * i / 3.0) * side, 1.85, FRONT))
		shapes.box(CafePaint.dark_wood, Vector3(span, 0.06, 0.12), Vector3(x, 1.95, FRONT))
		shapes.box(CafePaint.wood, Vector3(0.2, 2.75, 0.3), Vector3(DOOR_HALF * side, 1.37, FRONT))
	shapes.box(CafePaint.wood, Vector3(WIDTH, 0.14, 0.3), Vector3(0, 2.75, FRONT))
	shapes.box(CafePaint.dark_wood, Vector3(WIDTH, 0.62, 0.16), Vector3(0, 3.1, FRONT))
	shapes.box(CafePaint.red, Vector3(3.9, 0.66, 0.08), Vector3(0, 3.12, FRONT + 0.14), Vector3(-0.12, 0, 0))
	for y: float in [2.79, 3.45]:
		shapes.box(CafePaint.brass, Vector3(3.94, 0.035, 0.1), Vector3(0, y, FRONT + 0.14 - (y - 3.12) * 0.12), Vector3(-0.12, 0, 0))
	front.add_child(_solid(shapes.build()))


## Light bulbs on a wire, from wall to wall before the windows.
func _string_bulbs(front: Node3D) -> void:
	var shapes := Shapes.new()
	var wall := WIDTH / 2.0
	var wire: PackedVector3Array = []
	for i in 13:
		var along := i / 12.0
		wire.append(Vector3(lerpf(-wall, wall, along), 2.62 - absf(sin(along * TAU)) * 0.3, FRONT + 0.75))
	shapes.pipe(CafePaint.iron, wire, 0.012, Vector3.ZERO, Vector3.ZERO, 4)
	for i in range(1, 12):
		shapes.ball(CafePaint.lamp, 0.06, wire[i] + Vector3(0, -0.07, 0), Vector3(1, 1.25, 1), 8)
	front.add_child(_solid(shapes.build()))


## Striped cloth over a window, inside where the viewer can see it, with a lantern below.
func _hang_awning(front: Node3D, x: float, width: float) -> void:
	var slope := _upright(CafePaint.awning, Vector2(width + 0.1, 0.85), 2.4)
	front.add_child(_solid(slope, Vector3(x, 2.62, FRONT + 0.42), Vector3(-0.95, 0, 0)))
	front.add_child(_solid(_upright(CafePaint.awning, Vector2(width + 0.1, 0.2), 2.4), Vector3(x, 2.28, FRONT + 0.76), Vector3.ZERO))
	var shapes := Shapes.new()
	var lantern := Vector3(x, 1.72, FRONT + 0.4)
	shapes.cylinder(CafePaint.iron, 0.012, 0.012, 0.5, lantern + Vector3(0, 0.5, 0), Vector3.ZERO, 4)
	shapes.cylinder(CafePaint.brass, 0.02, 0.17, 0.14, lantern + Vector3(0, 0.23, 0), Vector3.ZERO, 6)
	shapes.cylinder(CafePaint.lamp, 0.12, 0.09, 0.3, lantern, Vector3.ZERO, 6)
	shapes.cylinder(CafePaint.brass, 0.1, 0.13, 0.05, lantern - Vector3(0, 0.17, 0), Vector3.ZERO, 6)
	front.add_child(_solid(shapes.build(), Vector3.ZERO, Vector3.ZERO, false))


func _build_street(street: Texture2D, is_night: bool) -> void:
	add_child(_solid(_sheet(CafePaint.pavement, Vector2(26, 2.4), 1.6), Vector3(0, -0.02, FRONT - 1.2), Vector3.ZERO, false))
	add_child(_solid(_sheet(CafePaint.asphalt, Vector2(26, 6), 6), Vector3(0, -0.1, FRONT - 5.4), Vector3.ZERO, false))
	if street == null:
		return
	var view := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(STREET_WIDTH * STREET_COPIES, STREET_WIDTH * street.get_height() / street.get_width())
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_texture = street
	paint.uv1_scale.x = STREET_COPIES
	paint.albedo_color = Color(0.62, 0.58, 0.68) if is_night else Color(0.86, 0.84, 0.8)
	sheet.material = paint
	view.mesh = sheet
	# Leaning back, so that the viewer above looks straight at it.
	view.position = Vector3(0, sheet.size.y * STREET_LIFT, FRONT - 6.5)
	view.rotation.x = -0.35
	add_child(view)


## The counter of this stage, with the copper boiler, the sand for the coffee, and the glasses.
func _build_counter() -> void:
	var shapes := Shapes.new()
	var c := Vector3(-2.85, 0, 5.6 + _depth)
	shapes.frame = Transform3D(Basis.IDENTITY, c)
	Recipe.add(shapes, _stage.counter)
	shapes.frame = Transform3D.IDENTITY
	var boiler := c + Vector3(-0.3, 0, -0.85)
	shapes.lathe(CafePaint.copper, [Vector2(0.001, 1.1), Vector2(0.3, 1.1), Vector2(0.32, 1.16), Vector2(0.27, 1.24),
		Vector2(0.33, 1.45), Vector2(0.35, 1.7), Vector2(0.3, 1.94), Vector2(0.17, 2.04), Vector2(0.15, 2.1),
		Vector2(0.19, 2.13), Vector2(0.1, 2.22), Vector2(0.001, 2.3)], boiler, 1.0, 24)
	shapes.ball(CafePaint.brass, 0.06, boiler + Vector3(0, 2.33, 0))
	shapes.cylinder(CafePaint.brass, 0.355, 0.355, 0.03, boiler + Vector3(0, 1.45, 0))
	shapes.pipe(CafePaint.brass, [Vector3(0.3, 1.32, 0), Vector3(0.45, 1.33, 0), Vector3(0.5, 1.24, 0)], 0.03, boiler)
	shapes.box(CafePaint.copper, Vector3(0.72, 0.12, 0.8), c + Vector3(-0.05, 1.16, 0.1))
	shapes.box(CafePaint.straw, Vector3(0.64, 0.03, 0.72), c + Vector3(-0.05, 1.22, 0.1))
	for spot: Vector2 in [Vector2(-0.2, -0.12), Vector2(0.08, 0.12), Vector2(-0.2, 0.28)]:
		var pot := c + Vector3(spot.x - 0.05, 1.23, spot.y + 0.1)
		shapes.lathe(CafePaint.brass, [Vector2(0.001, 0), Vector2(0.1, 0), Vector2(0.105, 0.05), Vector2(0.065, 0.13),
			Vector2(0.08, 0.19)], pot, 1.0, 14)
		shapes.cylinder(CafePaint.dark_wood, 0.013, 0.017, 0.34, pot + Vector3(0.2, 0.2, 0), Vector3(0, 0, -1.2), 6)
	for i in 8:
		var place := c + Vector3(0.5 - (i % 2) * 0.17, 1.1, 0.75 + (i / 2) * 0.17)
		shapes.cylinder(CafePaint.glass, 0.055, 0.045, 0.17, place + Vector3(0, 0.085, 0), Vector3.ZERO, 10)
	for i in 3:
		shapes.cylinder([CafePaint.red, CafePaint.brass, CafePaint.teal][i], 0.1, 0.1, 0.24, c + Vector3(-0.55, 1.22, 0.65 + i * 0.25))
	shapes.cylinder(CafePaint.fire, 0.17, 0.17, 0.02, c + Vector3(-0.3, 1.1, -0.85))
	add_child(_solid(shapes.build()))
	var steam := Furniture.steam(0.5, 0.7)
	steam.position = boiler + Vector3(0, 2.4, 0)
	add_child(steam)


## The waterpipes on their shelf, and the brazier.
func _build_coal_corner() -> void:
	var c := Vector3(3.85, 0, 6.1 + _depth)
	var shapes := Shapes.new()
	shapes.box(CafePaint.dark_wood, Vector3(1.0, 0.5, 2.4), c + Vector3(0, 0.25, 0))
	shapes.box(CafePaint.wood, Vector3(1.08, 0.07, 2.5), c + Vector3(0, 0.53, 0))
	shapes.lathe(CafePaint.iron, [Vector2(0.14, 0), Vector2(0.1, 0.2), Vector2(0.3, 0.4), Vector2(0.36, 0.52),
		Vector2(0.32, 0.52)], Vector3(2.3, 0, 5.2 + _depth))
	shapes.ball(CafePaint.fire, 0.27, Vector3(2.3, 0.38, 5.2 + _depth), Vector3(1, 0.4, 1))
	for i in 16:
		var out := Vector2(0.06 + 0.2 * (i % 4) / 3.0, 0).rotated(i * 2.4)
		shapes.box(CafePaint.coal, Vector3(0.1, 0.08, 0.09),
			Vector3(2.3 + out.x, 0.5 - out.length() * 0.2, 5.2 + _depth + out.y), Vector3(i, i * 2.0, i * 0.7))
	add_child(_solid(shapes.build()))
	for i in 4:
		var glass: Material = [CafePaint.red, CafePaint.teal, CafePaint.copper, CafePaint.maroon][i]
		add_child(_solid(Furniture.shisha(glass, 0.95).build(), c + Vector3(-0.05, 0.56, i * 0.55 - 0.85), Vector3(0, i * 1.3, 0)))


## The pictures and the clock nobody has moved for years.
func _build_old_things() -> void:
	var shapes := Shapes.new()
	var wall := WIDTH / 2.0
	var frames: Array = [[-1.0, -4.4, CafePaint.teal], [-1.0, -1.2, CafePaint.maroon], [1.0, -3.4, CafePaint.clay], [1.0, 0.6, CafePaint.teal]]
	for frame: Array in frames:
		var x: float = (wall - 0.03) * frame[0]
		shapes.box(CafePaint.dark_wood, Vector3(0.05, 0.98, 0.76), Vector3(x, 2.2, frame[1]))
		shapes.box(CafePaint.china, Vector3(0.06, 0.84, 0.62), Vector3(x, 2.2, frame[1]))
		shapes.box(frame[2], Vector3(0.07, 0.56, 0.42), Vector3(x, 2.24, frame[1]))
	shapes.cylinder(CafePaint.dark_wood, 0.36, 0.36, 0.08, Vector3(wall - 0.05, 2.45, 3.0), Vector3(0, 0, PI / 2), 28)
	shapes.cylinder(CafePaint.china, 0.3, 0.3, 0.1, Vector3(wall - 0.05, 2.45, 3.0), Vector3(0, 0, PI / 2), 28)
	shapes.box(CafePaint.iron, Vector3(0.02, 0.22, 0.025), Vector3(wall - 0.115, 2.54, 3.0))
	shapes.box(CafePaint.iron, Vector3(0.02, 0.025, 0.16), Vector3(wall - 0.115, 2.45, 3.07))
	_grow_plant(shapes, Vector3(-4.2, 0, -5.75))
	_stand_fridge(shapes, FRIDGE_AT)
	for row in range(1, _floor.tables.size() / 2 + 1):
		var z := CafeRoom.at(_floor.tables[row * 2 - 2]).z + PLANTS_EVERY / 2.0
		for side: float in [-1.0, 1.0]:
			_grow_plant(shapes, Vector3(4.28 * side, 0, z), 0.8)
	add_child(_solid(shapes.build()))


## A framed picture of each place that is finished: the newest ones, as many as fit.
func _hang_photos(photos: Array[Texture2D]) -> void:
	for i in mini(photos.size(), PHOTO_SPOTS.size()):
		var spot := PHOTO_SPOTS[i]
		var x := (WIDTH / 2.0 - 0.03) * spot.x
		var shapes := Shapes.new()
		shapes.box(CafePaint.brass, Vector3(0.08, 1.02, 0.8), Vector3(x, 2.2, spot.y))
		add_child(_solid(shapes.build()))
		var paint := StandardMaterial3D.new()
		paint.albedo_texture = photos[-1 - i]
		paint.roughness = 0.6
		# The middle of the tall street picture.
		paint.uv1_scale = Vector3(1, 0.58, 1)
		paint.uv1_offset = Vector3(0, 0.3, 0)
		var sheet := QuadMesh.new()
		sheet.size = Vector2(0.68, 0.88)
		sheet.material = paint
		var picture := _solid(sheet, Vector3(x - 0.045 * spot.x, 2.2, spot.y), Vector3(0, -PI / 2.0 * spot.x, 0), false)
		add_child(picture)


## An enamelled fridge with round corners, for the cold drinks.
func _place_radio() -> void:
	var radio := OldRadio.new()
	radio.scale = Vector3.ONE * RADIO_ZOOM
	radio.position = RADIO_AT - Vector3.UP * OldRadio.SIZE.y / 2.0 * RADIO_ZOOM
	radio.rotation.y = -0.18
	add_child(radio)
	var show_what_is_on := func() -> void: radio.is_on = Settings.has_radio
	show_what_is_on.call()
	Sounds.radio.changed.connect(show_what_is_on)
	radio.tree_exiting.connect(Sounds.radio.changed.disconnect.bind(show_what_is_on))


func _stand_fridge(shapes: Shapes, foot: Vector3) -> void:
	shapes.box(CafePaint.enamel, Vector3(0.78, 1.72, 0.74), foot + Vector3(0, 0.96, 0))
	shapes.cylinder(CafePaint.enamel, 0.37, 0.37, 0.78, foot + Vector3(0, 1.72, 0), Vector3(0, 0, PI / 2), 20)
	shapes.box(CafePaint.iron, Vector3(0.7, 0.12, 0.66), foot + Vector3(0, 0.06, 0))
	shapes.box(CafePaint.iron, Vector3(0.8, 0.02, 0.01), foot + Vector3(0, 1.36, 0.372))
	shapes.box(CafePaint.steel, Vector3(0.05, 0.34, 0.07), foot + Vector3(-0.3, 1.12, 0.4))
	shapes.box(CafePaint.red, Vector3(0.26, 0.08, 0.02), foot + Vector3(0.08, 1.58, 0.375))


func _grow_plant(shapes: Shapes, foot: Vector3, zoom := 1.0) -> void:
	shapes.lathe(CafePaint.clay, [Vector2(0.001, 0), Vector2(0.16, 0), Vector2(0.22, 0.3), Vector2(0.27, 0.32),
		Vector2(0.27, 0.38), Vector2(0.2, 0.38)], foot, zoom, 14)
	for i in 14:
		var turn := i * 2.4
		var lean := 0.25 + (i % 3) * 0.25
		var out := Vector3(sin(turn), 0, cos(turn))
		var tip := out * lean * 0.8 + Vector3.UP * (1.15 - lean * 0.45)
		shapes.pipe(CafePaint.leaf, [Vector3(0, 0.35, 0) * zoom, (Vector3(0, 0.7, 0) + out * lean * 0.3) * zoom, tip * zoom],
			0.03 * zoom, foot, Vector3.ZERO, 4)


func _place_furniture() -> void:
	var tables: Array[Transform3D] = []
	var chairs: Array[Transform3D] = []
	for table in _floor.tables:
		tables.append(Transform3D(Basis(Vector3.UP, table.y), at(table)))
		for chair in CafeFloor.CHAIRS:
			chairs.append(Transform3D(Basis(Vector3.UP, atan2(-chair.x, -chair.y)), at(table + chair)))
	var table := Shapes.new()
	Recipe.add(table, _stage.table)
	Furniture.add_table_things(table)
	add_child(many(table.build(), tables))
	add_child(many(Recipe.mesh(_stage.chair), chairs))


## Along both walls, where they hide nobody.
func _hang_lamps() -> void:
	var places: Array[Transform3D] = []
	var wires := Shapes.new()
	for side: float in [-1.0, 1.0]:
		var x := (WIDTH / 2.0 - LAMP_PLACE.x) * side
		for i in int((BACK + _depth - FRONT) / LAMPS_EVERY) - 1:
			var hook := Vector3(x, LAMP_PLACE.y, FRONT + LAMPS_EVERY * (i + 0.95))
			places.append(Transform3D(Basis.IDENTITY, hook))
			wires.pipe(CafePaint.iron, [Vector3(WIDTH / 2.0 * side, LAMP_PLACE.y - 0.25, hook.z), hook + Vector3(0.22 * side, 0.05, 0), hook], 0.016)
	add_child(many(Recipe.mesh(_stage.light), places))
	add_child(_solid(wires.build()))


static func many(mesh: Mesh, places: Array[Transform3D]) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	return node


func _solid(mesh: Mesh, place := Vector3.ZERO, turn := Vector3.ZERO, has_shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = place
	node.rotation = turn
	if not has_shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## A flat floor whose picture repeats every [param repeat] metres.
func _sheet(material: Material, size: Vector2, repeat: float) -> Mesh:
	return _repeated(material, size, Vector2(repeat, repeat), Vector3.RIGHT, Vector3.BACK)


## A wall that faces +z. Its picture fills the height once.
func _upright(material: Material, size: Vector2, repeat: float) -> Mesh:
	return _repeated(material, size, Vector2(repeat, size.y), Vector3.RIGHT, Vector3.DOWN)


func _repeated(material: Material, size: Vector2, repeat: Vector2, right: Vector3, down: Vector3) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		tool.set_normal(down.cross(right))
		tool.set_uv(corner * size / repeat)
		tool.add_vertex(right * (corner.x - 0.5) * size.x + down * (corner.y - 0.5) * size.y)
	tool.set_material(material)
	return tool.commit()
