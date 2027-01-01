class_name CafeLight
extends Node3D
## Daylight through the open front, or lamps at night.

const FADE := 5.0
const DARK := 0.18
const DIM := 0.45

## The fuse blew.
var is_dark := false
## Nobody paid for the electricity.
var is_dim := false

var _sun := DirectionalLight3D.new()
var _around := Environment.new()
var _lamps: Array[OmniLight3D] = []
var _power := 1.0
var _sun_energy := 0.0
var _around_energy := 0.0


func _init(is_night: bool, depth: float) -> void:
	_around.background_mode = Environment.BG_COLOR
	_around.background_color = Color("1a1426") if is_night else Color("8d7a62")
	_around.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_around.ambient_light_color = Color("a99ac4") if is_night else Color("f6ead8")
	_around_energy = 0.28 if is_night else 0.34
	_around.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_around.tonemap_white = 1.6
	var holder := WorldEnvironment.new()
	holder.environment = _around
	add_child(holder)
	_sun.light_color = Color("b9b4e6") if is_night else Color("fff2e0")
	_sun_energy = 0.3 if is_night else 0.5
	_sun.shadow_enabled = true
	_sun.shadow_opacity = 0.8
	_sun.shadow_blur = 1.6
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 34.0
	_sun.look_at_from_position(Vector3(-4, 11, -1.5), Vector3(0, 0, 1.6))
	add_child(_sun)
	_hang(Vector3(2.3, 1.1, 5.2 + depth), Color("ff8a3a"), 1.4 if is_night else 0.7, 4.5)
	if is_night:
		_hang(Vector3(0, 3.0, -3.6), Color("ffc070"), 2.2, 9.0)
		_hang(Vector3(0, 3.2, 2.4 + depth), Color("ffc27a"), 2.0, 9.0)
	else:
		_hang(Vector3(0, 3.0, 4.2 + depth), Color("ffdcae"), 0.25, 8.0)
	_shine()


func _process(delta: float) -> void:
	var wanted := DARK if is_dark else DIM if is_dim else 1.0
	if absf(_power - wanted) > 0.001:
		_power = lerpf(_power, wanted, 1.0 - exp(-delta * FADE))
		_shine()


func _hang(place: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = place
	lamp.light_color = color
	lamp.omni_range = reach
	lamp.set_meta(&"energy", energy)
	add_child(lamp)
	_lamps.append(lamp)


func _shine() -> void:
	_sun.light_energy = _sun_energy * _power
	_around.ambient_light_energy = _around_energy * _power
	for lamp in _lamps:
		lamp.light_energy = lamp.get_meta(&"energy") * _power
