class_name PitchPicture
extends MeshInstance3D
## The match on an old television: grey players who run after a ball that can hardly be seen.

const PIXELS := Vector2i(200, 158)
const SIZE := Vector2(0.99, 0.78)
## The picture is made anew this many times a second. An old set is not faster.
const PICTURES := 10.0


class Pitch extends Control:
	const PLAYERS := 5
	const SKY := 30.0
	var _time := 0.0
	var _until_next := 0.0

	func _process(delta: float) -> void:
		_time += delta
		_until_next -= delta
		if _until_next <= 0.0:
			_until_next = 1.0 / PICTURES
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("8f9a8e"))
		for i in 6:
			draw_rect(Rect2(i * 34, SKY, 34, size.y), Color("98a397") if i % 2 else Color("88938a"))
		draw_rect(Rect2(0, 0, size.x, SKY), Color("5b635c"))
		for i in 40:
			draw_rect(Rect2((i * 37) % PIXELS.x, 6 + (i * 13) % 22, 5, 5), Color("787f78") if i % 2 else Color("474d48"))
		var line := Color("dfe5dc")
		draw_rect(Rect2(16, 42, size.x - 32, size.y - 54), line, false, 2.0)
		draw_line(Vector2(size.x / 2.0, 42), Vector2(size.x / 2.0, size.y - 12), line, 2.0)
		draw_arc(Vector2(size.x / 2.0, 94), 18, 0, TAU, 24, line, 2.0)
		var ball := Vector2(size.x / 2.0 + sin(_time * 0.9) * 62.0 + sin(_time * 2.3) * 14.0, 96 + sin(_time * 1.7) * 34.0)
		for side in 2:
			for i in PLAYERS:
				_draw_player(_place(side, i, ball), side == 0)
		draw_circle(ball, 3.0, Color.WHITE)
		# A band of bad reception wanders over the screen.
		draw_rect(Rect2(0, fmod(_time * 22.0, size.y + 20.0) - 14.0, size.x, 9), Color(1, 1, 1, 0.13))

	## Everyone has a place and is drawn to the ball, some more than others.
	func _place(side: int, number: int, ball: Vector2) -> Vector2:
		var home := Vector2(48 + number * 24 + side * 14, 60 + (number * 41 + side * 23) % 74)
		var run := home.lerp(ball, 0.25 + 0.12 * ((number + side) % 4))
		return run + Vector2(sin(_time * 3.1 + number * 2.0 + side) * 5.0, cos(_time * 2.7 + number) * 4.0)

	func _draw_player(at: Vector2, is_ours: bool) -> void:
		var shirt := Color("2b302c") if is_ours else Color("f4f6f0")
		draw_rect(Rect2(at - Vector2(3, 11), Vector2(6, 9)), shirt)
		draw_rect(Rect2(at - Vector2(2, 16), Vector2(4, 5)), Color("6c6f66"))
		draw_line(at - Vector2(1, 2), at + Vector2(sin(_time * 12.0 + at.x) * 3.0 - 1.0, 4), shirt, 2.0)


func _init() -> void:
	var picture := SubViewport.new()
	picture.size = PIXELS
	picture.disable_3d = true
	var pitch := Pitch.new()
	pitch.size = PIXELS
	picture.add_child(pitch)
	add_child(picture)
	var sheet := QuadMesh.new()
	sheet.size = SIZE
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture = picture.get_texture()
	glass.albedo_color = Color(0.93, 0.96, 0.92)
	sheet.material = glass
	mesh = sheet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
