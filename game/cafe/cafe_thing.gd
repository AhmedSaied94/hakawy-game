class_name CafeThing
extends Node3D
## A piece of decoration that is written down in a pack: see [Recipe] for its parts.
##
##   at, turn      where it stands in the room. It faces +z before it is turned.
##   by_counter    it keeps its distance to the counter when the room gets deeper
##   moving        parts that never stand still, each with a "motion" around its "at":
##                 swing: like a pendulum, "size" is the angle
##                 swim: to and fro, "size" is how far

var _moving: Array[Node3D] = []
var _motions: Array = []
var _time := 0.0


## [param depth] is how much deeper the room is than usual.
func _init(thing: Dictionary, depth: float) -> void:
	position = _point(thing.at) + (Vector3(0, 0, depth) if thing.get("by_counter", false) else Vector3.ZERO)
	rotation = _point(thing.get("turn", [0, 0, 0]))
	_add(thing.parts)
	_motions = thing.get("moving", [])
	for part: Dictionary in _motions:
		_moving.append(_add(part.parts))
	_move()


## How high it reaches.
func top() -> float:
	var highest := 0.0
	for part: MeshInstance3D in get_children():
		highest = maxf(highest, (transform * part.transform * part.mesh.get_aabb()).end.y)
	return highest


func _process(delta: float) -> void:
	if _moving:
		_time += delta
		_move()


func _move() -> void:
	for i in _moving.size():
		var motion: Dictionary = _motions[i]
		var angle: float = _time / motion.seconds * TAU
		var node := _moving[i]
		node.position = _point(motion.at)
		if motion.motion == "swing":
			node.rotation.z = sin(angle) * motion.size
		else:
			node.position.x += sin(angle) * motion.size
			# It turns around just before the glass.
			node.rotation.y = (1.0 - clampf(cos(angle) * 4.0, -1.0, 1.0)) * PI / 2.0


func _add(parts: Array) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = Recipe.mesh(parts)
	add_child(node)
	return node


func _point(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])
