class_name PartyStage
extends Node3D
## The stage of a big night with everyone on it, the acts beside it, and the decoration of the
## whole café. What happens there is decided by [Party].
##
## It is at the end of the café, before the counter, and looks at the guests and the door. Seen
## from the stage itself the guests are at +z.

const Act := PersonMoves.Act
## Where the acts stand beside the stage.
const ACT_PLACE := CafeFloor.ACT_SIDE / 100.0
const FLOOR_SIZE := Vector3(3.3, 0.1, 2.3)
const CARPET_EDGE := 0.14
## The room for a line on the score board.
const SCORE_WIDTH := 0.95
## The middle of whoever stands there, for what is thrown at them.
const CHEST := 1.0
## From where things are thrown: among the guests.
const GUESTS := Vector3(2.5, CHEST, 3.0)
## Nobody throws anything through the wall.
const INSIDE := CafeRoom.WIDTH / 2.0 - 0.3

var moment: PartyMoment

var _party: Dictionary
var _hosts: Array[Person3D] = []
var _poses: Array[PersonMoves.Act] = []
var _acts: Dictionary[String, PartyAct] = {}
var _thrown := ThrownThings.new()
var _score: Label3D
var _quarrel := false


func _init(plan: PartyPlan, content: PackContent) -> void:
	position = CafeRoom.at(CafeFloor.STAGE_MIDDLE)
	rotation.y = PI
	_party = content.parties[plan.id]
	var acts: Dictionary[String, Dictionary] = {}
	for pick in plan.picks:
		if content.acts.has(pick):
			acts[pick] = content.acts[pick]
	var is_full := acts.values().any(func(act: Dictionary) -> bool: return act.get("is_decor", false))
	add_child(PartyDecor.new(_party, is_full))
	var top := Node3D.new()
	top.position.y = FLOOR_SIZE.y
	add_child(top)
	_build_floor(top)
	top.add_child(CafeThing.new(_party.stand, 0.0))
	_bring_hosts(top)
	moment = PartyMoment.new(_party.moment)
	top.add_child(moment)
	if _party.has("match"):
		_show_match(top)
	_place_acts(acts, top)
	add_child(_thrown)


## Everyone who has to be read before this night.
static func who_comes(plan: PartyPlan, content: PackContent) -> PackedStringArray:
	var names: PackedStringArray = []
	var people: Array = content.parties[plan.id].hosts.duplicate()
	for pick in plan.picks:
		people.append_array(content.acts.get(pick, {}).get("people", []))
	for person: Dictionary in people:
		names.append(person.who)
	return names


func step(delta: float) -> void:
	for person in _hosts:
		person.step(delta)
	for act: PartyAct in _acts.values():
		act.step(delta)
	_thrown.step(delta)


func start_act(id: String) -> void:
	if _acts.has(id):
		_acts[id].perform()


func end_act(id: String) -> void:
	if _acts.has(id):
		_acts[id].rest()


## The end of the night belongs to everybody.
func dance() -> void:
	for i in _hosts.size():
		if not _hosts[i].is_seated:
			_hosts[i].act = Act.DANCE if i % 2 == 0 else Act.CLAP
	for act: PartyAct in _acts.values():
		act.perform()


## Something flies from the guests to an act, or to the stage if [param id] is not one.
func throw(recipe: Array, id := "") -> void:
	var to: Vector3 = _acts[id].position if _acts.has(id) else Vector3.ZERO
	var from := to + GUESTS * Vector3(randf_range(-1.0, 1.0), 1, 1)
	from.x = clampf(from.x, -INSIDE, INSIDE)
	_thrown.throw(recipe, from, to + Vector3(0, 0.12, 0.5))


## The middle of the stage.
func middle() -> Vector3:
	return moment.global_position + Vector3.UP * CHEST


## The two who like different sides of the match are at each other, or friends again.
func quarrel(is_on: bool) -> void:
	# Whoever dances goes on dancing when there was nothing to end.
	if is_on == _quarrel:
		return
	_quarrel = is_on
	for i in _hosts.size():
		_hosts[i].act = Act.CALL if is_on else _poses[i]
		_hosts[i].is_talking = is_on
		_hosts[i].facing = PI / 2.0 * (1.0 if _hosts[i].position.x < 0.0 else -1.0) if is_on else float(_party.hosts[i].turn)


## One side jumps up, the other cannot believe it.
func cheer_goal(is_ours: bool, goals: Vector2i) -> void:
	_write_score(goals)
	if _quarrel:
		return
	for i in _hosts.size():
		_hosts[i].act = Act.CHEER if (i == 0) == is_ours else Act.HIP


func _build_floor(top: Node3D) -> void:
	var shapes := Shapes.new()
	shapes.box(CafePaint.dark_wood, FLOOR_SIZE, Vector3(0, -FLOOR_SIZE.y / 2.0, 0))
	shapes.box(CafePaint.kilim, FLOOR_SIZE * Vector3(1, 0, 1) - Vector3(CARPET_EDGE, -0.012, CARPET_EDGE), Vector3.ZERO)
	shapes.box(CafePaint.honey, FLOOR_SIZE * Vector3(1, 0, 1) - Vector3(CARPET_EDGE, -0.01, CARPET_EDGE) * 1.9, Vector3(0, 0.002, 0))
	shapes.box(CafePaint.kilim, FLOOR_SIZE * Vector3(1, 0, 1) - Vector3(CARPET_EDGE, -0.01, CARPET_EDGE) * 2.6, Vector3(0, 0.004, 0))
	var platform := MeshInstance3D.new()
	platform.mesh = shapes.build()
	top.add_child(platform)


func _bring_hosts(top: Node3D) -> void:
	for about: Dictionary in _party.hosts:
		var person := PartyAct.make_person(about)
		if person == null:
			continue
		var pose := PartyAct.pose_of(about)
		person.act = pose
		top.add_child(person)
		_hosts.append(person)
		_poses.append(pose)


## Who performs stands on the left and then on the right. What nobody plays is on the stage.
func _place_acts(acts: Dictionary[String, Dictionary], top: Node3D) -> void:
	var side := -1.0
	for id in acts:
		var act := acts[id]
		if act.get("is_extra", false) and not act.has("people"):
			if act.has("stand"):
				top.add_child(CafeThing.new(act.stand, 0.0))
			continue
		var node := PartyAct.new(act, side)
		node.position.x = ACT_PLACE * side
		add_child(node)
		_acts[id] = node
		side = -side
		if act.get("is_extra", false):
			node.perform()


func _show_match(top: Node3D) -> void:
	var game: Dictionary = _party.match
	var screen := PitchPicture.new()
	screen.position = Vector3(game.screen[0], game.screen[1], game.screen[2])
	top.add_child(screen)
	_score = SignLetters.new("%s  0" % [game.ours, game.theirs].reduce(_longer), SCORE_WIDTH, Color("f1ead6"), Color("2f5548"))
	_score.position = Vector3(game.board[0], game.board[1], game.board[2])
	_score.rotation.x = -0.14
	top.add_child(_score)
	_write_score(Vector2i.ZERO)


func _longer(one: String, other: String) -> String:
	return one if one.length() > other.length() else other


func _write_score(goals: Vector2i) -> void:
	if _score:
		_score.text = "%s  %d\n%s  %d" % [_party.match.ours, goals.x, _party.match.theirs, goals.y]
