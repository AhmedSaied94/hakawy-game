class_name PersonStage
extends Control
## A small stage on which one person at a time stands and talks, over any picture.

const Act := PersonMoves.Act
## Drawn finer than the layout, for sharp screens.
const FINENESS := 2.0
const EYE := Vector3(0, 1.55, 6.4)
const LOOK_AT := Vector3(0, 1.13, 0)
## Height of the feet on the stage, from the bottom, as a share of its height.
const GROUND := 0.055
const WINGS := 2.6
const WALKING_SPEED := 2.8
## The spot, and which way they look: a little to the side is friendlier than straight ahead.
const FACING := 0.16

## Are they saying something right now?
var is_talking := false

var _stage := SubViewport.new()
var _person: Person3D
var _name := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_stage)
	var camera := Camera3D.new()
	camera.fov = 22.0
	camera.look_at_from_position(EYE, LOOK_AT)
	_stage.add_child(camera)
	var holder := WorldEnvironment.new()
	holder.environment = _daylight()
	_stage.add_child(holder)
	_stage.add_child(_lamp(Vector3(-3, 4, 5), Color("fff0d8"), 0.75))
	_stage.add_child(_lamp(Vector3(3, 3, -4), Color("ffb870"), 0.8))
	resized.connect(_fit)


func _process(delta: float) -> void:
	if _person == null:
		return
	_person.is_talking = is_talking
	_person.act = Act.TALK if is_talking else Act.HIP
	_person.step(delta)
	queue_redraw()


func _draw() -> void:
	if _person:
		# A soft shadow under the feet.
		var feet := Vector2(size.x / 2.0 + _person.position.x * size.y / 2.5, size.y * (1.0 - GROUND))
		for i in 4:
			draw_set_transform(feet, 0.0, Vector2(1.0, 0.22))
			draw_circle(Vector2.ZERO, size.y * (0.12 + i * 0.022), Color(0, 0, 0, 0.13), true, -1.0, true)
		draw_set_transform(Vector2.ZERO)
	draw_texture_rect(_stage.get_texture(), Rect2(Vector2.ZERO, size), false)


## Brings a person on stage. Somebody new walks in from the side.
func show_person(name: String) -> void:
	if name == _name:
		return
	var is_first := _name.is_empty()
	_name = name
	if _person:
		_person.queue_free()
		_person = null
	var model := Content.person_model(name)
	if model == null:
		return
	_person = Person3D.new(model, true)
	_person.walking_speed = WALKING_SPEED
	_stage.add_child(_person)
	if is_first:
		_person.facing = FACING
		_person.rotation.y = FACING
		return
	_person.position.x = -WINGS
	_person.rotation.y = PI / 2.0
	_person.walk([Vector3.ZERO])
	_person.arrived.connect(func() -> void: _person.facing = FACING)


func _fit() -> void:
	_stage.size = Vector2i((size * FINENESS).max(Vector2(2, 2)))


func _daylight() -> Environment:
	var around := Environment.new()
	around.background_mode = Environment.BG_COLOR
	around.background_color = Color(0, 0, 0, 0)
	around.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	around.ambient_light_color = Color("f6e6d2")
	around.ambient_light_energy = 0.5
	return around


func _lamp(from: Vector3, color: Color, energy: float) -> DirectionalLight3D:
	var lamp := DirectionalLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.look_at_from_position(from, Vector3.UP)
	return lamp
