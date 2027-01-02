extends SceneTree
## Takes the picture of the padlock on everything that is still closed. It is the one from the shutter of
## the café and the map, seen from close by. Run it again after it was changed:
## godot --path . --script tools/padlock_picture.gd

const SIDE := 256
const PICTURE := "res://art/icons/padlock.png"
const FRAMES := 20
const TURN := Vector3(-0.16, -0.42, 0.0)
const CHIPS := preload("res://art/ui/old/chips.webp")
## The dark line around it, and the chips, as on all other icons.
const INK := Color("4f2b2c")
const LINE := 0.045
const RUST := Color(0.3, 0.15, 0.1, 0.75)
const RING := 0.34
const RING_STEPS := 10


func _initialize() -> void:
	_take()


func _take() -> void:
	await process_frame
	var window := SubViewport.new()
	window.size = Vector2i.ONE * SIDE
	window.transparent_bg = true
	window.own_world_3d = true
	window.msaa_3d = Viewport.MSAA_8X
	window.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(window)
	var padlock := _padlock()
	window.add_child(padlock)
	padlock.add_child(_line_around(padlock.mesh))
	_add_light(window)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0.03, 4.6)
	camera.fov = 25.0
	window.add_child(camera)
	for i in FRAMES:
		await process_frame
	var picture := window.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	picture.blend_rect_mask(_rust(), picture, Rect2i(Vector2i.ZERO, window.size), Vector2i.ZERO)
	var error := picture.save_png(PICTURE)
	print("saved" if error == OK else "not saved: " + error_string(error))
	quit(0 if error == OK else 1)


func _padlock() -> MeshInstance3D:
	var shapes := Shapes.new()
	# A round body, like the brass locks of old shops.
	shapes.cylinder(CafePaint.brass, 0.62, 0.62, 0.3, Vector3(0, -0.22, 0), Vector3(PI / 2.0, 0, 0), 40)
	shapes.cylinder(CafePaint.gilt, 0.52, 0.56, 0.04, Vector3(0, -0.22, 0.16), Vector3(PI / 2.0, 0, 0), 40)
	shapes.cylinder(CafePaint.brass, 0.45, 0.45, 0.05, Vector3(0, -0.22, 0.165), Vector3(PI / 2.0, 0, 0), 40)
	for i in 4:
		var angle := PI / 4.0 + i * PI / 2.0
		shapes.ball(CafePaint.copper, 0.045, Vector3(cos(angle) * 0.36, -0.22 + sin(angle) * 0.36, 0.19), Vector3(1, 1, 0.6))
	shapes.cylinder(CafePaint.coal, 0.085, 0.085, 0.02, Vector3(0, -0.15, 0.192), Vector3(PI / 2.0, 0, 0), 20)
	shapes.cylinder(CafePaint.coal, 0.035, 0.1, 0.24, Vector3(0, -0.29, 0.186), Vector3.ZERO, 4)
	var ring := PackedVector3Array([Vector3(RING, 0.1, 0)])
	for i in RING_STEPS + 1:
		var angle := PI * i / RING_STEPS
		ring.append(Vector3(cos(angle) * RING, 0.52 + sin(angle) * RING, 0))
	ring.append(Vector3(-RING, 0.1, 0))
	shapes.pipe(CafePaint.steel, ring, 0.085, Vector3.ZERO, Vector3.ZERO, 16)
	var padlock := MeshInstance3D.new()
	padlock.mesh = shapes.build()
	padlock.rotation = TURN
	return padlock


## The same shape a little larger, of which only the inside is seen.
func _line_around(mesh: Mesh) -> MeshInstance3D:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = INK
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.grow = true
	ink.grow_amount = LINE
	var line := MeshInstance3D.new()
	line.mesh = mesh
	line.material_override = ink
	return line


func _rust() -> Image:
	var chips := CHIPS.get_image()
	if chips.is_compressed():
		chips.decompress()
	chips.resize(SIDE, SIDE)
	var rust := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for x in SIDE:
		for y in SIDE:
			rust.set_pixel(x, y, Color(RUST, RUST.a * chips.get_pixel(x, y).a))
	return rust


func _add_light(window: SubViewport) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_color = Color("ffe6bd")
	sun.light_energy = 2.3
	window.add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color("f2dcb4")
	air.environment.ambient_light_energy = 1.3
	window.add_child(air)
