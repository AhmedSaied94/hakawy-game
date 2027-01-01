class_name CafePaint
## What the café is made of. Everything has been here since the sixties.

static var tiles := _picture(preload("res://art/room/tiles.webp"), 0.62, Color("d2cbc4"))
static var wall := _picture(preload("res://art/room/wall.webp"), 0.95)
static var dado := _picture(preload("res://art/room/dado.webp"), 0.5)
static var wood := _picture(preload("res://art/room/wood.webp"), 0.55)
static var dark_wood := _picture(preload("res://art/room/wood.webp"), 0.5, Color("8a6a58"))
static var marble := _picture(preload("res://art/room/marble.webp"), 0.3, Color("e4ddd2"))
static var straw := _picture(preload("res://art/room/straw.webp"), 0.9)
static var pavement := _picture(preload("res://art/room/pavement.webp"), 0.95)
static var border := _picture(preload("res://art/room/border.webp"), 0.6)
static var awning := _cloth(preload("res://art/room/awning.webp"))
static var plaster := _plain(Color("b89a68"), 0.95)
static var iron := _plain(Color("2f2a28"), 0.55, 0.4)
static var maroon := _plain(Color("5a1b22"), 0.5)
static var brass := _plain(Color("b98a3a"), 0.38, 0.75)
static var copper := _plain(Color("b0623a"), 0.36, 0.75)
static var steel := _plain(Color("a9adab"), 0.35, 0.7)
static var china := _plain(Color("f0e6d2"), 0.35)
static var clay := _plain(Color("a3522c"), 0.9)
static var leaf := _plain(Color("4d7a3c"), 0.7)
static var red := _plain(Color("9c2f26"), 0.6)
static var teal := _plain(Color("2f7d74"), 0.3)
static var enamel := _plain(Color("d8d3bd"), 0.35)
static var coal := _plain(Color("1d1714"), 1.0)
static var ginger := _plain(Color("c97a34"), 0.9)
static var dark_ginger := _plain(Color("9c5220"), 0.9)
static var pink := _plain(Color("d98a80"), 0.8)
static var cat_eye := _plain(Color("9ccf5a"), 0.25)
static var cream := _plain(Color("f2e4c8"), 0.9)
static var asphalt := _plain(Color("4d4744"), 1.0)
static var glass := _glass(Color(0.86, 0.94, 0.92, 0.22))
static var old_glass := _glass(Color(0.62, 0.66, 0.5, 0.3))
static var fire := _glow(Color("ff7a2a"))
static var lamp := _glow(Color("ffe2a0"))
static var water := _plain(Color("5fb4c4"), 0.08)
static var rug := _picture(preload("res://art/room/rug.webp"), 1.0)
static var steam := _steam()
static var smoke := _steam(Color(0.16, 0.14, 0.13))
static var football := _shaded(preload("res://game/cafe/football.gdshader"))

static var _drinks: Dictionary[Color, StandardMaterial3D] = {}
static var _bulbs: Dictionary[Color, StandardMaterial3D] = {}


## The colour of a drink, as seen through its glass.
static func drink(color: Color) -> StandardMaterial3D:
	if not _drinks.has(color):
		_drinks[color] = _plain(color, 0.15)
	return _drinks[color]


static func bulb(color: Color) -> StandardMaterial3D:
	if not _bulbs.has(color):
		_bulbs[color] = _glow(color)
	return _bulbs[color]


static func _plain(color: Color, roughness: float, metal := 0.0) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = roughness
	paint.metallic = metal
	return paint


static func _picture(picture: Texture2D, roughness: float, tint := Color.WHITE) -> StandardMaterial3D:
	var paint := _plain(tint, roughness)
	paint.albedo_texture = picture
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return paint


static func _cloth(picture: Texture2D) -> StandardMaterial3D:
	var paint := _picture(picture, 0.95)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return paint


static func _glass(color: Color) -> StandardMaterial3D:
	var paint := _plain(color, 0.08)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return paint


## Soft puffs that always face the viewer and fade out.
static func _steam(color := Color.WHITE) -> StandardMaterial3D:
	var shade := Gradient.new()
	shade.colors = [Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)]
	var puff := GradientTexture2D.new()
	puff.gradient = shade
	puff.width = 32
	puff.height = 32
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	var paint := _glow(color)
	paint.albedo_texture = puff
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.vertex_color_use_as_albedo = true
	return paint


static func _shaded(shader: Shader) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	return paint


static func _glow(color: Color) -> StandardMaterial3D:
	var paint := _plain(color, 1.0)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint
