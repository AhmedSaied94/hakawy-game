class_name StreetLight
extends Node3D
## The light outside: the low sun of a late afternoon, or the moon.

const DAY: Dictionary[float, Color] = {0.0: Color("35505c"), 0.28: Color("7d7a6c"), 0.52: Color("d99a5c"), 0.6: Color("e8b673")}
const NIGHT: Dictionary[float, Color] = {0.0: Color("0e1a2a"), 0.35: Color("1d2c42"), 0.6: Color("46405a"), 0.75: Color("7a5560")}
const NIGHT_FALLS := 18
const DAY_BREAKS := 6
const SUN_FROM := Vector3(-4.5, 8, 9)


## Shadows reach as far as [param seen] metres from the viewer.
func _init(is_night := false, seen := 30.0) -> void:
	var around := Environment.new()
	around.background_mode = Environment.BG_COLOR
	around.background_color = Color(0, 0, 0, 0)
	around.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	around.ambient_light_color = Color("8f97c4") if is_night else Color("c9b3b8")
	around.ambient_light_energy = 0.34 if is_night else 0.3
	# Strong colours grow pale, as on an old photo.
	around.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	around.tonemap_white = 1.6
	around.adjustment_enabled = true
	around.adjustment_saturation = 0.82
	var holder := WorldEnvironment.new()
	holder.environment = around
	add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("a9b4e6") if is_night else Color("ffd9ae")
	sun.light_energy = 0.3 if is_night else 0.55
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.7
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = seen
	sun.look_at_from_position(SUN_FROM, Vector3.ZERO)
	add_child(sun)


## Is it night where the player is?
static func is_night_now() -> bool:
	var hour: int = Time.get_time_dict_from_system().hour
	return hour >= NIGHT_FALLS or hour < DAY_BREAKS


## The sky from top to bottom.
static func sky(is_night := false) -> GradientTexture2D:
	var colors := NIGHT if is_night else DAY
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(colors.keys())
	gradient.colors = PackedColorArray(colors.values())
	var picture := GradientTexture2D.new()
	picture.gradient = gradient
	picture.width = 4
	picture.height = 256
	picture.fill_to = Vector2(0, 1)
	return picture
