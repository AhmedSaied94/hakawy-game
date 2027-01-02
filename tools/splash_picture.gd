extends SceneTree
## Takes the picture that is shown while the game loads: the closed shutter of the café, exactly as
## [HomeView] begins. Run it again after the shutter was changed:
## godot --path . --script tools/splash_picture.gd

const SIZE := Vector2i(1080, 1920)
const PICTURE := "res://art/room/splash.png"
const FRAMES := 20


func _initialize() -> void:
	_take()


func _take() -> void:
	await process_frame
	var window := SubViewport.new()
	window.size = SIZE
	window.msaa_3d = Viewport.MSAA_8X
	window.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(window)
	var view: Control = load("res://game/home/home_view.gd").new()
	view.is_night = false
	window.add_child(view)
	# Nobody is there yet, and the shutter stays where it is.
	view.set_process(false)
	for i in FRAMES:
		await process_frame
	var picture := window.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	var error := picture.save_png(PICTURE)
	print("saved" if error == OK else "not saved: " + error_string(error))
	quit(0 if error == OK else 1)
