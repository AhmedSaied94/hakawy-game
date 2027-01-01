class_name StreetView
extends Control
## A window onto the street: the player's café on the right, the rival's on the left, and both
## owners in front of them.

const Act := PersonMoves.Act
## Where the cafés stand, and how far they turn to each other.
const WIDE := 2.72
const LEAN := 0.3
const SIGN_AT := Vector3(0, 3.06, 0.14)
const SIGN_WIDTH := 2.7
const OWNER_AT := Vector3(0.62, 0, 3.55)
const OWNER_TURN := 0.55
## Where the rival hangs his white tablecloth when he gives up.
const FLAG_AT := Vector3(-1.1, 3.5, 0.3)
const SEEN_WIDTH := 41.3
const EYE := Vector3(0, 3.5, 14.2)
const MIDDLE := Vector3(0, 2.0, 0)
## How far the viewer walks from side to side, as an angle, and how long there and back takes.
const SWING := 0.05
const ROUND_TRIP := 18.0
## Seconds one owner talks before the other one answers.
const TURN_TO_TALK := 3.2
const SKY: Dictionary[float, Color] = {0.0: Color("35505c"), 0.28: Color("7d7a6c"), 0.52: Color("d99a5c"), 0.6: Color("e8b673")}

## Are the owners there?
var has_owners := true
## Moves the view up, for a screen whose lower part is covered. In metres.
var lift := 0.0

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _guests: StreetGuests
var _owners: Array[Person3D] = []
var _names: PackedStringArray = []
var _flag: Node3D
var _time := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	_add_layer(_sky())
	var window := SubViewportContainer.new()
	window.stretch = true
	_add_layer(window)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	window.add_child(_view)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = SEEN_WIDTH
	_camera.near = 0.3
	_camera.far = 60.0
	_view.add_child(_camera)
	_shine()
	_walk()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_walk()
	if has_owners and _owners.is_empty() and Array(_names).all(Content.is_person_ready):
		_call_owners()
	for i in _owners.size():
		var is_talking := int(_time / TURN_TO_TALK) % 2 == i
		_owners[i].is_talking = is_talking
		_owners[i].act = Act.TALK if is_talking else Act.HIP
		_owners[i].step(delta)


## The front of a café on the street. [param side] is 1 for ours and -1 for his.
static func front(side: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -LEAN * side), Vector3(WIDE * side, 0, 0))


## Call it once. [param level] is how often our café was rebuilt.
func build(street: Dictionary, share: int, level: int) -> void:
	_names = ["boss", street.who]
	if has_owners:
		Content.prepare_people(_names)
	_add(StreetScenery.beyond(), Transform3D.IDENTITY)
	_build_cafe(1.0, street.ours, Content.stage(level), SignLetters.ours(SIGN_WIDTH))
	_build_cafe(-1.0, street.his, Content.all.stages[-1], SignLetters.new(street.name, SIGN_WIDTH, Color("ffdf86"), Color("123230")))
	_flag = _add(_white_flag(), front(-1.0) * Transform3D(Basis.IDENTITY, FLAG_AT))
	_flag.visible = share == 0
	_guests = StreetGuests.new(PackedStringArray(street.guests), StreetGuests.count_of(share))
	_view.add_child(_guests)


func show_share(share: int) -> void:
	_guests.show_ours(StreetGuests.count_of(share))
	_flag.visible = share == 0


func _add_layer(layer: Control) -> void:
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	layer.set_anchors_preset(PRESET_FULL_RECT)
	add_child(layer)


func _sky() -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(SKY.keys())
	gradient.colors = PackedColorArray(SKY.values())
	var colors := GradientTexture2D.new()
	colors.gradient = gradient
	colors.width = 4
	colors.height = 256
	colors.fill_to = Vector2(0, 1)
	var sky := TextureRect.new()
	sky.texture = colors
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	return sky


func _build_cafe(side: float, parts: Array, stage: Dictionary, letters: SignLetters) -> void:
	var place := front(side)
	_add(StreetScenery.house(side), place)
	_add(Recipe.mesh(parts), place)
	letters.transform = place * Transform3D(Basis.IDENTITY, SIGN_AT)
	_view.add_child(letters)
	var table := Recipe.mesh(stage.table)
	var chair := Recipe.mesh(stage.chair)
	for spot in StreetGuests.TABLES:
		_add(table, Transform3D(place.basis, StreetGuests.place(side, spot)))
		for offset in StreetGuests.CHAIRS:
			var turn := Basis(Vector3.UP, atan2(-offset.x * side, -offset.y))
			_add(chair, Transform3D(place.basis * turn, StreetGuests.place(side, spot + offset)))


func _call_owners() -> void:
	for i in _names.size():
		var side := 1.0 - i * 2.0
		var owner_model := Content.person_model(_names[i])
		if owner_model == null:
			continue
		var person := Person3D.new(owner_model)
		person.position = OWNER_AT * Vector3(side, 1, 1)
		person.facing = -OWNER_TURN * side
		person.rotation.y = person.facing
		_view.add_child(person)
		_owners.append(person)


func _white_flag() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.cylinder(CafePaint.wood, 0.03, 0.03, 2.0, Vector3(0, 1, 0), Vector3.ZERO, 6)
	for i in 4:
		# The cloth hangs in folds.
		var fold := Vector3(0, 0.35 if i % 2 else -0.35, -0.06)
		shapes.box(CafePaint.china, Vector3(0.3, 0.8, 0.02), Vector3(0.16 + i * 0.28, 1.55 - i * 0.04, 0), fold)
	return shapes.build()


func _add(mesh: Mesh, place: Transform3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = place
	_view.add_child(node)
	return node


func _shine() -> void:
	var around := Environment.new()
	around.background_mode = Environment.BG_COLOR
	around.background_color = Color(0, 0, 0, 0)
	around.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	around.ambient_light_color = Color("c9b3b8")
	around.ambient_light_energy = 0.3
	# Strong colours grow pale, as on an old photo.
	around.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	around.tonemap_white = 1.6
	around.adjustment_enabled = true
	around.adjustment_saturation = 0.82
	var holder := WorldEnvironment.new()
	holder.environment = around
	_view.add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffd9ae")
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.7
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 30.0
	sun.look_at_from_position(Vector3(-4.5, 8, 9), Vector3.ZERO)
	_view.add_child(sun)


func _walk() -> void:
	var middle := MIDDLE - Vector3(0, lift, 0)
	var angle := sin(_time * TAU / ROUND_TRIP) * SWING
	_camera.look_at_from_position(middle + (EYE - MIDDLE).rotated(Vector3.UP, angle), middle)
