class_name ThrownThings
extends Node3D
## Coins, petals and paper that fly over to the stage and stay on the floor for a while.

const FLIGHT := 0.75
const HEIGHT := 1.3
const ON_THE_FLOOR := 3.5
const SPREAD := 0.9
## For every time the player throws.
const HANDFUL := 6
const MOST := 90
const SPIN := 9.0


class Thing:
	var node: MeshInstance3D
	var from: Vector3
	var to: Vector3
	var time := 0.0


var _things: Array[Thing] = []
var _meshes: Dictionary[Array, Mesh] = {}


## [param recipe] says what flies. See [Recipe].
func throw(recipe: Array, from: Vector3, to: Vector3) -> void:
	if not _meshes.has(recipe):
		_meshes[recipe] = Recipe.mesh(recipe)
	for i in HANDFUL:
		var thing := Thing.new()
		thing.node = MeshInstance3D.new()
		thing.node.mesh = _meshes[recipe]
		thing.node.rotation = Vector3(randf(), randf(), randf()) * TAU
		thing.from = from + _somewhere() * 0.25
		thing.to = to + _somewhere()
		thing.time = -randf() * 0.25
		thing.node.position = thing.from
		thing.node.visible = false
		add_child(thing.node)
		_things.append(thing)
	while _things.size() > MOST:
		_things.pop_front().node.queue_free()


func step(delta: float) -> void:
	for thing in _things:
		thing.time += delta
		var part := clampf(thing.time / FLIGHT, 0.0, 1.0)
		thing.node.visible = thing.time > 0.0
		thing.node.position = thing.from.lerp(thing.to, part) + Vector3.UP * sin(PI * part) * HEIGHT
		if part < 1.0:
			thing.node.rotation += Vector3(SPIN, SPIN * 0.7, 0) * delta
		else:
			thing.node.rotation = Vector3(0, thing.node.rotation.y, 0)
		if thing.time > FLIGHT + ON_THE_FLOOR:
			thing.node.queue_free()
	_things = _things.filter(func(thing: Thing) -> bool: return not thing.node.is_queued_for_deletion())


func _somewhere() -> Vector3:
	return Vector3(randf_range(-SPREAD, SPREAD), 0, randf_range(-SPREAD, SPREAD) * 0.6)
