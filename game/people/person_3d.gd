class_name Person3D
extends Node3D
## A whole person who walks, sits down, gets up and uses their hands. They look towards +z.
##
## Call [method step] every frame. Everything they do blends into the next thing.

## The end of the path was reached.
signal arrived

const Bone := PersonMoves.Bone
const Act := PersonMoves.Act
## People in the old game's room are a little larger than life, to read well from above.
const SCALE := 1.1
const SIT_TIME := 0.75
const FULL_PACE := 1.2
## How fast a limb gets to where it should be: calm movements, and steps.
const CALM := 9.0
const BRISK := 22.0
const TURN_SPEED := 10.0
const HAND := Vector3(0, -0.29, 0)
const LIDS_OPEN := -0.5
const LIDS_CLOSED := 1.15
const JAW_DROP := Vector3(0, -0.0165, -0.004)
## Where somebody can hold something: the bone it moves with, its place from there and its turn.
const GRIPS: Dictionary[String, Array] = {
	"left": [Bone.FOREARM_L, Vector3(-0.02, -0.47, 0.05), Vector3(-1.25, 0.45, 0)],
	"right": [Bone.FOREARM_R, Vector3(0.03, -0.36, 0.05), Vector3.ZERO],
	"mouth": [Bone.HEAD, Vector3(0, 0.085, 0.15), Vector3(1.9, 0, 0)],
	# Over the head, for somebody whose arms are up.
	"high": [Bone.FOREARM_R, Vector3(0, 0.06, 0.03), Vector3(PI, 0, 0)],
	"belly": [Bone.SPINE, Vector3(0, 0.06, 0.36), Vector3(0.1, 0, 0)],
}

var act := Act.NONE
var is_seated := false
var is_talking := false
## Metres per second when following a path.
var walking_speed := 2.4
## Where the body turns to when it is not walking. NAN keeps it as it is.
var facing := NAN
## Something in the world to look at, or null.
var look: Variant = null
## Goes with the right hand and stays level. The arm holds it up while it is visible.
var carried: Node3D:
	set(value):
		carried = value
		add_child(value)

var _model: PersonModel
var _skeleton := Skeleton3D.new()
var _turns: PackedVector3Array = PersonMoves.stand(0.0)
var _path: PackedVector3Array = []
var _time := randf() * 9.0
var _phase := randf() * TAU
var _pace := 0.0
var _seat := 0.0
var _until_blink := randf_range(1.0, 4.0)
var _jaw := 0.0


## [param is_close] asks for the fine body.
func _init(model: PersonModel, is_close := false) -> void:
	_model = model
	for bone in PersonModel.PARENTS.size():
		_skeleton.add_bone(Bone.keys()[bone])
		if PersonModel.PARENTS[bone] >= 0:
			_skeleton.set_bone_parent(bone, PersonModel.PARENTS[bone])
		_skeleton.set_bone_rest(bone, model.rest(bone))
		_skeleton.set_bone_pose_position(bone, model.offsets[bone])
	add_child(_skeleton)
	var body := MeshInstance3D.new()
	body.mesh = model.fine_mesh if is_close else model.mesh
	body.skin = model.skin
	# Large enough for any pose, so it need not be measured every frame.
	body.custom_aabb = AABB(Vector3(-1.2, -0.6, -1.2), Vector3(2.4, 3.2, 2.4))
	_skeleton.add_child(body)
	body.skeleton = NodePath("..")
	scale = Vector3.ONE * SCALE * model.height


## Takes something along, in one of [constant GRIPS]. Unlike [member carried] it turns with the body.
func hold(thing: Node3D, grip: String) -> void:
	var holder := BoneAttachment3D.new()
	_skeleton.add_child(holder)
	holder.bone_idx = GRIPS[grip][0]
	thing.position = GRIPS[grip][1]
	thing.rotation = GRIPS[grip][2]
	holder.add_child(thing)


## Walks along points in the room, then emits [signal arrived].
func walk(path: PackedVector3Array) -> void:
	_path = path


## Sits without sitting down first.
func be_seated() -> void:
	is_seated = true
	_seat = 1.0


func is_walking() -> bool:
	return not _path.is_empty()


## Is the body settled on the chair, or fully up?
func is_settled() -> bool:
	return _seat == float(is_seated)


## How far they sit: 0 is standing, 1 is on the chair.
func seat_part() -> float:
	return smoothstep(0.0, 1.0, _seat)


## The middle of the right hand, measured from the person.
func hand() -> Vector3:
	return _skeleton.get_bone_global_pose(Bone.FOREARM_R) * HAND


func step(delta: float) -> void:
	_time += delta
	var before := position
	_follow_path(delta)
	move(before.distance_to(position) / maxf(delta, 0.0001), delta)


## Moves the limbs for a body that goes at [param speed]. Use it in place of [method step] for
## someone whose place is decided elsewhere.
func move(speed: float, delta: float) -> void:
	_pace = lerpf(_pace, minf(1.0, speed / FULL_PACE), 1.0 - exp(-delta * 12.0))
	_seat = move_toward(_seat, float(is_seated), delta / SIT_TIME)
	var seat := seat_part()
	var wanted := PersonMoves.stand(_time)
	var is_going := _pace > 0.05 and seat == 0.0
	if is_going:
		_phase += delta * speed * PersonMoves.STEPS_PER_METRE / scale.y
		PersonMoves.walk(wanted, _phase, _pace)
	if not is_going:
		PersonMoves.do(act, wanted, _time)
	if carried and carried.visible:
		PersonMoves.do(Act.TRAY, wanted, _time)
	if seat > 0.0:
		PersonMoves.sit(wanted, seat)
	_turn_body(delta)
	_look(wanted)
	_pose(wanted, BRISK if is_going or not is_settled() else CALM, delta)
	var bounce := absf(cos(_phase)) * 0.03 * _pace - 0.03 * _pace if is_going else 0.0
	_skeleton.set_bone_pose_position(Bone.ROOT, Vector3(0, bounce - PersonMoves.SEAT_DROP * seat, 0))
	_move_face(delta)
	if carried:
		carried.position = hand() + Vector3(-0.02, 0.07, 0.03)


func _follow_path(delta: float) -> void:
	if _path.is_empty() or _seat > 0.0:
		return
	var left := walking_speed * delta
	while left > 0.0 and _path:
		var way := _path[0] - position
		if way.length() > 0.01:
			facing = atan2(way.x, way.z)
		position = position.move_toward(_path[0], left)
		left -= way.length()
		if left >= 0.0:
			_path.remove_at(0)
	if _path.is_empty():
		arrived.emit()


func _turn_body(delta: float) -> void:
	if not is_nan(facing):
		rotation.y = lerp_angle(rotation.y, facing, 1.0 - exp(-delta * TURN_SPEED))


func _look(turns: PackedVector3Array) -> void:
	if look == null:
		return
	var at := to_local(look)
	turns[Bone.HEAD].y += clampf(atan2(at.x, at.z), -1.0, 1.0) * 0.75


func _pose(wanted: PackedVector3Array, speed: float, delta: float) -> void:
	var part := 1.0 - exp(-delta * speed)
	for bone in wanted.size():
		if bone >= Bone.PUPILS and bone <= Bone.JAW:
			continue
		_turns[bone] = _turns[bone].lerp(wanted[bone], part)
		_skeleton.set_bone_pose_rotation(bone, Quaternion.from_euler(_turns[bone]))


func _move_face(delta: float) -> void:
	_until_blink -= delta
	if _until_blink < -0.13:
		_until_blink = randf_range(1.5, 5.5)
	_skeleton.set_bone_pose_rotation(Bone.LIDS, Quaternion(Vector3.RIGHT, LIDS_CLOSED if _until_blink < 0.0 else LIDS_OPEN))
	var open := 0.45 + absf(sin(_time * 13.0)) * 0.75 if is_talking else 0.0
	if open == 0.0 and _jaw < 0.01:
		return
	_jaw = lerpf(_jaw, open, minf(1.0, delta * 25.0))
	_skeleton.set_bone_pose_position(Bone.JAW, _model.offsets[Bone.JAW] + JAW_DROP * _jaw)
