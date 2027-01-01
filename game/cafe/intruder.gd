class_name Intruder
extends Node3D
## The neighbours' ball, cat or goat, or somebody who wants attention. They come in from the
## street, and the player has to deal with them.

const CAT_LEG := Vector3(0.18, 0.28, 0.09)
const BOUNCE := 0.95
## A little larger than life, or nobody would notice it between the tables.
const BALL_SIZE := 0.27
## Kinds that are people: who they are and what they do once they are inside.
const PEOPLE: Dictionary[String, Array] = {
	"inspector": ["seha", PersonMoves.Act.WRITE],
	"hawi": ["hawi", PersonMoves.Act.DANCE],
}
const CAT_MIDDLE := 0.6
const CAT_ZOOM := 1.45
const GOAT_ZOOM := 1.5

var _kind := ""
var _way: PackedVector3Array
var _speed := 0.0
var _time := 0.0
var _legs: Array[MeshInstance3D] = []
var _person: Person3D


## [param way] is walked, or bounced along, in [param seconds].
func _init(kind: String, way: PackedVector3Array, seconds: float) -> void:
	_kind = kind
	_way = way
	position = way[0]
	var length := 0.0
	for i in range(1, way.size()):
		length += way[i].distance_to(way[i - 1])
	_speed = length / seconds
	match kind:
		"cat":
			_make_cat()
		"goat":
			_make_goat()
		"ball":
			_make_ball()
		_:
			_bring_person(way, _speed)


func step(delta: float) -> void:
	_time += delta
	if _person:
		_person.step(delta)
		if not _person.is_walking():
			_person.act = PEOPLE[_kind][1]
			_person.facing = 0.0
		return
	var ground := Vector3(position.x, 0, position.z)
	if _way:
		var way := _way[0] - ground
		rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), minf(1.0, delta * 8.0))
		ground = ground.move_toward(_way[0], _speed * delta)
		if ground.distance_to(_way[0]) < 0.02:
			_way.remove_at(0)
	if _kind == "ball":
		ground.y = absf(sin(_time * 4.2)) * BOUNCE + BALL_SIZE
		get_child(0).rotation.x += delta * 7.0
	for i in _legs.size():
		_legs[i].rotation.x = sin(_time * 13.0 + (PI if i == 1 or i == 2 else 0.0)) * (0.6 if _way else 0.0)
	position = ground


## The point to touch.
func middle() -> Vector3:
	if _person:
		return _person.position + Vector3.UP * 1.1
	return position if _kind == "ball" else position + Vector3.UP * CAT_MIDDLE


func _make_ball() -> void:
	var shapes := Shapes.new()
	shapes.ball(CafePaint.football, BALL_SIZE, Vector3.ZERO, Vector3.ONE, 28)
	_add(shapes)


## Ginger with stripes and a white chest, looking towards +z like everybody else.
func _make_cat() -> void:
	var shapes := Shapes.new()
	shapes.ball(CafePaint.ginger, 0.18, Vector3(0, 0.36, -0.02), Vector3(0.85, 0.9, 1.75), 18)
	shapes.ball(CafePaint.cream, 0.13, Vector3(0, 0.31, 0.16), Vector3(0.9, 1.0, 1.1))
	# Stripes are thin slices, a little wider than the body they lie around.
	for stripe: Vector2 in [Vector2(-0.2, 0.146), Vector2(-0.1, 0.169), Vector2(0.0, 0.18), Vector2(0.1, 0.169)]:
		shapes.ball(CafePaint.dark_ginger, stripe.y, Vector3(0, 0.375, stripe.x - 0.02), Vector3(0.86, 0.9, 0.13), 16)
	_add_head(shapes, Vector3(0, 0.56, 0.36))
	shapes.pipe(CafePaint.ginger, [Vector3(0, 0.42, -0.3), Vector3(0, 0.5, -0.46), Vector3(0.02, 0.72, -0.52),
		Vector3(0.07, 0.9, -0.44)], 0.042, Vector3.ZERO, Vector3.ZERO, 8)
	shapes.ball(CafePaint.cream, 0.055, Vector3(0.075, 0.92, -0.425), Vector3(1, 1.3, 1), 8)
	_add(shapes)
	_add_legs()
	scale = Vector3.ONE * CAT_ZOOM


func _add_head(shapes: Shapes, at: Vector3) -> void:
	shapes.ball(CafePaint.ginger, 0.2, at, Vector3(1.08, 0.95, 0.92), 18)
	shapes.ball(CafePaint.dark_ginger, 0.08, at + Vector3(0, 0.145, 0.05), Vector3(0.3, 0.7, 1.4), 8)
	shapes.ball(CafePaint.pink, 0.026, at + Vector3(0, -0.02, 0.215), Vector3(1.3, 0.8, 0.8), 8)
	for side: float in [-1.0, 1.0]:
		var ear := Vector3(0.125 * side, 0.2, -0.01)
		shapes.cylinder(CafePaint.ginger, 0.0, 0.085, 0.17, at + ear, Vector3(0, 0, -0.3 * side), 8)
		shapes.cylinder(CafePaint.pink, 0.0, 0.05, 0.11, at + ear + Vector3(0, -0.01, 0.045), Vector3(0, 0, -0.3 * side), 8)
		shapes.ball(CafePaint.cream, 0.065, at + Vector3(0.05 * side, -0.075, 0.155), Vector3(1.1, 0.8, 0.8), 10)
		shapes.ball(CafePaint.cat_eye, 0.05, at + Vector3(0.09 * side, 0.035, 0.145), Vector3(1, 1.1, 0.7), 12)
		shapes.ball(CafePaint.coal, 0.03, at + Vector3(0.088 * side, 0.037, 0.172), Vector3(0.55, 1.2, 0.5), 8)


## White, with horns, a beard and an appetite.
func _make_goat() -> void:
	var shapes := Shapes.new()
	shapes.ball(CafePaint.cream, 0.21, Vector3(0, 0.5, -0.04), Vector3(0.85, 0.9, 1.65), 18)
	shapes.ball(CafePaint.wood, 0.15, Vector3(0, 0.58, -0.18), Vector3(1.0, 0.75, 1.1), 12)
	shapes.cylinder(CafePaint.cream, 0.08, 0.11, 0.3, Vector3(0, 0.7, 0.27), Vector3(0.6, 0, 0), 12)
	var head := Vector3(0, 0.86, 0.38)
	shapes.ball(CafePaint.cream, 0.125, head, Vector3(0.85, 0.95, 1.25), 16)
	shapes.ball(CafePaint.cream, 0.08, head + Vector3(0, -0.05, 0.14), Vector3(0.85, 0.8, 1.1), 12)
	shapes.ball(CafePaint.coal, 0.022, head + Vector3(0, -0.03, 0.225), Vector3(1.4, 0.8, 0.6), 6)
	shapes.cylinder(CafePaint.cream, 0.035, 0.0, 0.16, head + Vector3(0, -0.17, 0.12), Vector3.ZERO, 8)
	for side: float in [-1.0, 1.0]:
		shapes.pipe(CafePaint.dark_wood, [Vector3(0.05 * side, 0.08, 0.02), Vector3(0.07 * side, 0.24, -0.03),
			Vector3(0.11 * side, 0.32, -0.15)], 0.022, head)
		shapes.ball(CafePaint.wood, 0.06, head + Vector3(0.14 * side, 0.02, -0.02), Vector3(1.4, 0.45, 0.7), 8)
		shapes.ball(CafePaint.lamp, 0.028, head + Vector3(0.085 * side, 0.03, 0.09), Vector3.ONE, 8)
		shapes.ball(CafePaint.coal, 0.016, head + Vector3(0.1 * side, 0.03, 0.107), Vector3(1, 0.6, 1), 6)
	shapes.ball(CafePaint.wood, 0.05, Vector3(0, 0.66, -0.38), Vector3(0.8, 1.3, 0.8), 8)
	shapes.cylinder(CafePaint.red, 0.115, 0.125, 0.03, Vector3(0, 0.66, 0.245), Vector3(0.6, 0, 0), 12)
	_add(shapes)
	for place: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var leg := Shapes.new()
		leg.cylinder(CafePaint.cream, 0.05, 0.035, 0.42, Vector3(0, -0.21, 0), Vector3.ZERO, 10)
		leg.cylinder(CafePaint.coal, 0.036, 0.042, 0.06, Vector3(0, -0.4, 0), Vector3.ZERO, 10)
		var node := _add(leg)
		node.position = Vector3(0.1 * place.x, 0.43, 0.2 * place.y)
		_legs.append(node)
	scale = Vector3.ONE * GOAT_ZOOM


func _bring_person(way: PackedVector3Array, speed: float) -> void:
	position = Vector3.ZERO
	var model := Content.person_model(PEOPLE[_kind][0])
	if model == null:
		return
	_person = Person3D.new(model)
	_person.position = way[0]
	_person.walking_speed = clampf(speed * 1.4, 1.6, 3.4)
	_person.walk(way.slice(1))
	add_child(_person)


func _add_legs() -> void:
	for place: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var leg := Shapes.new()
		leg.cylinder(CafePaint.ginger, 0.055, 0.045, CAT_LEG.y, Vector3(0, -CAT_LEG.y / 2.0, 0), Vector3.ZERO, 10)
		leg.ball(CafePaint.cream, 0.055, Vector3(0, 0.035 - CAT_LEG.y, 0.02), Vector3(1, 0.7, 1.3), 10)
		var node := _add(leg)
		node.position = Vector3(CAT_LEG.z * place.x, CAT_LEG.y, CAT_LEG.x * place.y)
		_legs.append(node)


func _add(shapes: Shapes) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shapes.build()
	add_child(node)
	return node
