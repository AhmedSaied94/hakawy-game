class_name OpenAirView
extends Control
## The whole screen looks at something outside. It is drawn behind everything else, as sharp as the
## screen is. Whoever extends it builds what can be seen and moves the camera.

const SKY_AWAY := 58.0
## On anything wider than this, in parts of the height, the view grows to the sides instead.
const WIDEST := 9.0 / 16.0

var is_night := StreetLight.is_night_now()

var _camera := Camera3D.new()


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	add_child(StreetLight.new(is_night))
	_camera.near = 0.3
	_camera.far = SKY_AWAY + 10.0
	add_child(_camera)
	_camera.make_current()
	_camera.add_child(_sky())


## How much is seen from top to bottom, in degrees, if [param wide] degrees must fit from side to
## side on a phone.
func _tall(wide: float) -> float:
	var shape := minf(size.x / maxf(size.y, 1.0), WIDEST)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(wide) / 2.0) / shape))


func _add(mesh: Mesh, place := Transform3D.IDENTITY) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = place
	add_child(node)
	return node


## Where a point of the world is on this control.
func _on_screen(point: Vector3) -> Vector2:
	return _camera.unproject_position(point) - global_position


func _sky() -> MeshInstance3D:
	var board := QuadMesh.new()
	board.size = Vector2.ONE * SKY_AWAY * 2.0
	board.size.x *= 2.0
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_texture = StreetLight.sky(is_night)
	paint.disable_receive_shadows = true
	board.material = paint
	var sky := MeshInstance3D.new()
	sky.mesh = board
	sky.position.z = -SKY_AWAY
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sky
