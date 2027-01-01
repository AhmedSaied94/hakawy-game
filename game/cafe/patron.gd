class_name Patron
extends RefCounted
## Someone who comes in, sits down, and later gets up and leaves.

enum Stage { COMING, SEATED, RISING, LEAVING, GONE }

const Act := PersonMoves.Act

var person: Person3D
var who := ""
## Left without being served.
var is_cross := false
var stage := Stage.COMING

var _beside: Vector3
var _chair: Vector3
var _chair_facing := 0.0
var _way_out: PackedVector3Array


## [param way] leads from the street to beside the chair. [param late] is how far behind the
## first of the party they walk, in metres.
func _init(body: Person3D, way: PackedVector3Array, chair: Vector3, table: Vector3, late: float) -> void:
	person = body
	_chair = chair
	_beside = way[-1]
	_chair_facing = atan2(table.x - chair.x, table.z - chair.z)
	_way_out = way.duplicate()
	_way_out.reverse()
	person.position = way[0] + (way[0] - way[1]).normalized() * late
	person.walk(way)


func step(delta: float) -> void:
	person.step(delta)
	match stage:
		Stage.COMING when not person.is_walking():
			person.is_seated = true
			person.facing = _chair_facing
			stage = Stage.SEATED
		Stage.SEATED, Stage.RISING:
			person.position = _beside.lerp(_chair, person.seat_part())
			if stage == Stage.RISING and person.is_settled():
				person.walk(_way_out)
				stage = Stage.LEAVING
		Stage.LEAVING when not person.is_walking():
			stage = Stage.GONE


## Was there before anybody looked.
func sit_at_once() -> void:
	person.walk([])
	person.position = _chair
	person.rotation.y = _chair_facing
	person.facing = _chair_facing
	person.be_seated()
	stage = Stage.SEATED


## Gets up and goes home. [param speed] is in metres per second.
func leave(speed: float) -> void:
	person.act = Act.NONE
	person.is_talking = false
	person.look = null
	person.walking_speed = speed
	if stage == Stage.COMING:
		# Turns around where they are.
		person.walk(_way_out.slice(-2))
		stage = Stage.LEAVING
	else:
		person.is_seated = false
		stage = Stage.RISING


func is_seated() -> bool:
	return stage == Stage.SEATED and person.is_settled()
