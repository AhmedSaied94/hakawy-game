class_name TablePaint
extends RefCounted
## The pictures of everything on the games' table. They are large, so they only stay as long as
## somebody plays.

const FOLDER := "res://art/tables/%s.webp"
## Picture to how rough its surface is. Bone and marble have been polished by many hands.
const ROUGHNESS: Dictionary[String, float] = {"pieces": 0.42, "cards": 0.85, "board": 0.5, "inlay": 0.45, "top": 0.35, "ground": 0.8,
	"wall": 0.95, "box_lid": 0.7, "poster": 0.9, "mirror": 0.25, "dial_face": 0.4, "dial_card": 0.8,
	"phone_card": 0.8, "slip": 0.9, "name_plate": 0.35}
## Smoke has settled on everything that is not taken into the hand.
const SMOKE := Color("cdc6b8")
const CLEAN: PackedStringArray = ["pieces", "cards"]

var _paints: Dictionary[String, StandardMaterial3D] = {}


func of(picture: String) -> StandardMaterial3D:
	if not _paints.has(picture):
		var paint := StandardMaterial3D.new()
		paint.albedo_texture = load(FOLDER % picture)
		paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		paint.roughness = ROUGHNESS[picture]
		paint.albedo_color = Color.WHITE if picture in CLEAN else SMOKE
		# Pieces are dyed by the colour of their corners.
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		_paints[picture] = paint
	return _paints[picture]


## A colour one can see through, such as the light on a place to put something.
static func veil(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint
