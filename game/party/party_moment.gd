class_name PartyMoment
extends Node3D
## What the player touches at the height of a big night: candles to blow out, roses to hand over,
## or the one thing that comes down on the beat.

const FALL := 0.3
const FALL_TIME := 0.09
const RISE_TIME := 0.3
const GROW_TIME := 0.25
## The flames are never quite still.
const FLICKER := 0.14

var _moment: Dictionary
## Everything to touch, and the part of it that is still to do. See "targets" and "lit".
var _bodies: Array[MeshInstance3D] = []
var _lit: Array[MeshInstance3D] = []
var _time := 0.0


func _init(moment: Dictionary) -> void:
	_moment = moment
	var body: Mesh = Recipe.mesh(moment.parts) if moment.has("parts") else null
	var flame: Mesh = Recipe.mesh(moment.lit) if moment.has("lit") else null
	for target: Array in moment.get("targets", []):
		var place := Vector3(target[0], target[1], target[2])
		if body:
			_bodies.append(_add(body, place))
		if flame:
			_lit.append(_add(flame, place))
	# Nobody holds out a rose before the time has come. A candle burns all evening.
	visible = body != null


func count() -> int:
	return _lit.size()


func is_lit(target: int) -> bool:
	return _lit[target].visible


## The middle of what is to touch: the flame, not the foot of the candle.
func place_of(target: int) -> Vector3:
	return to_global(_lit[target].position + _lit[target].mesh.get_aabb().get_center())


## The player touched one of them.
func put_out(target: int) -> void:
	_lit[target].visible = false


func light(target: int) -> void:
	_lit[target].visible = true
	_lit[target].scale = Vector3.ONE * 0.01
	create_tween().tween_property(_lit[target], "scale", Vector3.ONE, GROW_TIME)


## On the beat.
func fall() -> void:
	for i in _bodies.size():
		var place: Array = _moment.targets[i]
		var tween := create_tween()
		tween.tween_property(_bodies[i], "position:y", place[1] - FALL, FALL_TIME)
		tween.tween_property(_bodies[i], "position:y", place[1], RISE_TIME)


func _process(delta: float) -> void:
	_time += delta
	if _bodies.is_empty():
		return
	for i in _lit.size():
		_lit[i].rotation.y = _time * 3.0 + i
		_lit[i].rotation.z = sin(_time * 9.0 + i * 2.0) * FLICKER


func _add(mesh: Mesh, place: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = place
	add_child(node)
	return node
