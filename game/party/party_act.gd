class_name PartyAct
extends Node3D
## Somebody the player hired, at their place beside the stage: the people with what they play, and
## what stands there. They wait until it is their turn.

const Act := PersonMoves.Act
## They look a little towards the middle.
const TURN := 0.32

var _people: Array[Person3D] = []
var _poses: Array[PersonMoves.Act] = []
var _stand: CafeThing


## [param side] is -1 on the left and 1 on the right.
func _init(act: Dictionary, side: float) -> void:
	rotation.y = -TURN * side
	if act.has("stand"):
		_stand = CafeThing.new(act.stand, 0.0)
		add_child(_stand)
	for about: Dictionary in act.get("people", []):
		var person := make_person(about, -side)
		if person:
			_people.append(person)
			_poses.append(pose_of(about))
			add_child(person)
	rest()


## Somebody from "people" or "hosts" in a pack, with what they hold, or null if they have no
## body. [param mirror] of -1 puts them on the other side.
static func make_person(about: Dictionary, mirror := 1.0) -> Person3D:
	var model := Content.person_model(about.who)
	if model == null:
		return null
	var person := Person3D.new(model)
	person.position = Vector3(about.at[0] * mirror, about.at[1], about.at[2])
	person.facing = about.turn * mirror
	person.rotation.y = person.facing
	if about.get("is_seated", false):
		person.be_seated()
	if about.has("holds"):
		var thing := MeshInstance3D.new()
		thing.mesh = Recipe.mesh(about.holds.parts)
		person.hold(thing, about.holds.grip)
	return person


static func pose_of(about: Dictionary) -> PersonMoves.Act:
	return Act.get(str(about.pose).to_upper(), Act.NONE)


func perform() -> void:
	for i in _people.size():
		_people[i].act = _poses[i]
		_people[i].is_talking = _poses[i] == Act.SING
	_let_move(true)


func rest() -> void:
	for person in _people:
		person.act = Act.NONE
		person.is_talking = false
	_let_move(false)


func step(delta: float) -> void:
	for person in _people:
		person.step(delta)


func _let_move(is_moving: bool) -> void:
	if _stand:
		_stand.set_process(is_moving)
