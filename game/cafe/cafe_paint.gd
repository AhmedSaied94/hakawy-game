class_name CafePaint
## What the café is made of. Everything has been here since the sixties.

const WOOD := preload("res://art/room/wood.webp")
const STRAW := preload("res://art/room/straw.webp")
const MARBLE := preload("res://art/room/marble.webp")
## Smoke and sun took the white out of everything.
const AGED := Color("c6b79d")

static var tiles := _picture(preload("res://art/room/tiles.webp"), 0.62, Color("d2cbc4"))
static var wall := _picture(preload("res://art/room/wall.webp"), 0.95)
static var dado := _picture(preload("res://art/room/dado.webp"), 0.5)
static var wood := _picture(WOOD, 0.55)
static var dark_wood := _picture(WOOD, 0.5, Color("8a6a58"))
static var marble := _picture(MARBLE, 0.3, Color("b8ac94"))
static var straw := _picture(STRAW, 0.9)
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
static var crate := _picture(WOOD, 0.9, Color("e0aa62"))
static var cream_wood := _picture(WOOD, 0.6, Color("f4dcae"))
static var ebony := _picture(WOOD, 0.28, Color("4a3430"))
static var sack := _picture(STRAW, 1.0, Color("c9b48a"))
static var blue := _picture(WOOD, 0.75, Color("86c0dc"))
static var tin := _plain(Color("7d827c"), 0.6, 0.35)
static var gilt := _plain(Color("d2a243"), 0.3, 0.7)
static var marble_dark := _picture(MARBLE, 0.22, Color("52655f"))
static var kilim := _plain(Color("a5362a"), 0.95)
static var velvet := _plain(Color("7d1428"), 0.92)
static var leather := _plain(Color("7a2b1e"), 0.42)
static var shell := _plain(Color("efe6d6"), 0.2, 0.1)
static var red_lac := _plain(Color("a3281f"), 0.3)
static var enamel_green := _plain(Color("2f6b52"), 0.3)
static var tile_green := dado
static var milk := _glow(Color("ffeec6"))
static var honey := _plain(Color("d8a660"), 0.5)
static var canary := _plain(Color("efc733"), 0.8)
static var glass_water := _glass(Color(0.36, 0.7, 0.76, 0.34))
static var mishkat := _shining(Color("e9c98a"), 0.45)
static var crystal := _shining(Color("eef6fb"), 0.35)
static var glass_red := _shining(Color("d8402c"), 0.5)
static var glass_green := _shining(Color("3a9a5a"), 0.5)
static var glass_gold := _shining(Color("eab040"), 0.5)
static var water := _plain(Color("5fb4c4"), 0.08)
static var rug := _picture(preload("res://art/room/rug.webp"), 1.0)
static var steam := _steam()
static var smoke := _steam(Color(0.16, 0.14, 0.13))
static var sand_plaster := _plain(Color("c9a873"), 0.95)
static var rose_plaster := _plain(Color("b07a62"), 0.95)
static var blue_plaster := _plain(Color("8fa3a0"), 1.0)
static var green_plaster := _plain(Color("8a9a7c"), 0.95)
static var stone := _plain(Color("c2a473"), 1.0)
static var dark_stone := _plain(Color("a88a5c"), 1.0)
static var grass := _plain(Color("6f7d45"), 1.0)
static var sea := _plain(Color("2f6f78"), 0.25)
static var walnut := _picture(WOOD, 0.3, Color("8a5236"))
static var foam := _plain(Color("d8d4bd"), 0.9)
static var cobble := _plain(Color("8b7a66"), 0.95)
static var pale_cobble := _plain(Color("9c8a72"), 0.95)
static var dark_cobble := _plain(Color("7b6b5b"), 0.95)
static var earth := _plain(Color("6f5f4c"), 1.0)
static var sand := _plain(Color("c9a566"), 1.0)
static var dark_sand := _plain(Color("b8925a"), 1.0)
static var dark_grass := _plain(Color("5f6e3c"), 1.0)
static var blue_cloth := _plain(Color("4d86a0"), 0.7)
static var football := _shaded(preload("res://game/cafe/football.gdshader"))

static var _drinks: Dictionary[Color, StandardMaterial3D] = {}
static var _bulbs: Dictionary[Color, StandardMaterial3D] = {}
static var _covers: Dictionary[Texture2D, StandardMaterial3D] = {}
static var _plains: Dictionary[Color, StandardMaterial3D] = {}


## The colour of a drink, as seen through its glass.
static func drink(color: Color) -> StandardMaterial3D:
	if not _drinks.has(color):
		_drinks[color] = _plain(color, 0.15)
	return _drinks[color]


## What a pack uses for its furniture: see [Recipe]. [EngineInfo] lists the names as "paint.…".
static func named(name: String) -> Material:
	return (CafePaint as GDScript).get(name)


## A floor or a wall with a picture from a pack.
static func cover(picture: Texture2D) -> StandardMaterial3D:
	if not _covers.has(picture):
		_covers[picture] = _picture(picture, 0.7, AGED)
	return _covers[picture]


static func plain(color: Color) -> StandardMaterial3D:
	if not _plains.has(color):
		_plains[color] = _plain(color, 0.6)
	return _plains[color]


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


## Lit from behind, in part.
static func _shining(color: Color, strength: float) -> StandardMaterial3D:
	var paint := _plain(color, 0.2)
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = strength
	return paint


static func _glow(color: Color) -> StandardMaterial3D:
	var paint := _plain(color, 1.0)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint
