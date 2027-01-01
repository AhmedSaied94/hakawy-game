extends TestCase

const STEP := 1.0 / 30.0
const Bone := PersonMoves.Bone


func _bytes(name := "n1") -> PackedByteArray:
	return FileAccess.get_file_as_bytes("res://packs/cairo/art/people/%s.person" % name)


func _person() -> Person3D:
	var person := Person3D.new(PersonModel.from_bytes(_bytes()))
	add_child(person)
	return person


func _run(person: Person3D, seconds: float) -> void:
	for i in ceili(seconds / STEP):
		person.step(STEP)


func _hips(person: Person3D) -> float:
	return person._skeleton.get_bone_pose_position(Bone.ROOT).y


## Packs a changed body again.
func _changed(change: Callable) -> PackedByteArray:
	var plain := _bytes().decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	change.call(plain)
	return plain.compress(FileAccess.COMPRESSION_GZIP)


func test_everyone_in_the_game_has_a_body() -> void:
	var people: Dictionary = PackFiles.open("res://packs/cairo").read_json("people.json")
	for name in people:
		var model := PersonModel.from_bytes(_bytes(name))
		is_true(model != null, name + " can be read")
		if model:
			var box := model.mesh.get_aabb()
			is_true(box.size.y > 1.0 and box.size.y < 2.6, "%s is %.2f m tall" % [name, box.size.y])
			is_true(absf(box.position.y) < 0.1, name + " stands on the floor")
			is_true(model.fine_mesh.surface_get_array_len(0) > model.mesh.surface_get_array_len(0), name + " has a finer body too")


func test_damaged_bodies_are_refused() -> void:
	is_true(PersonModel.from_bytes(PackedByteArray()) == null, "nothing at all")
	is_true(PersonModel.from_bytes("a page of a hotel's wifi".to_utf8_buffer()) == null, "not a body")
	is_true(PersonModel.from_bytes(_changed(func(bytes: PackedByteArray) -> void: bytes[0] = 7)) == null, "another mark")
	is_true(PersonModel.from_bytes(_changed(func(bytes: PackedByteArray) -> void: bytes.encode_u32(4, 60000))) == null,
		"more points than there are")
	var plain := _bytes().decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var count := plain.decode_u32(12)
	var first_corner := plain.size() - (plain.decode_u32(8) + plain.decode_u32(16)) * 2
	is_true(PersonModel.from_bytes(_changed(func(bytes: PackedByteArray) -> void: bytes.encode_u16(first_corner,
		65535))) == null, "a corner that is not there")
	is_true(PersonModel.from_bytes(_changed(func(bytes: PackedByteArray) -> void: bytes[204 + count * 13] = 99)) == null,
		"a bone that is not there")


func test_they_walk_to_the_end_of_their_way() -> void:
	var person := _person()
	var end := Vector3(2, 0, 3)
	person.walk([Vector3(2, 0, 0), end])
	is_true(person.is_walking(), "on the way")
	# Everybody starts with a leg of their own, so look at the widest step of the first second.
	var widest := 0.0
	for i in 30:
		person.step(STEP)
		widest = maxf(widest, absf(person._turns[Bone.THIGH_L].x - person._turns[Bone.THIGH_R].x))
	is_true(person.position.x > 1.5, "moving")
	is_true(widest > 0.3, "the legs move")
	_run(person, 2.0)
	is_true(not person.is_walking() and person.position.is_equal_approx(end), "arrived")
	is_true(absf(angle_difference(person.rotation.y, 0.0)) < 0.1, "looks the way they went")


func test_they_sit_down_and_get_up() -> void:
	var person := _person()
	person.is_seated = true
	_run(person, Person3D.SIT_TIME / 2.0)
	is_true(not person.is_settled(), "still sitting down")
	_run(person, 2.0)
	is_true(person.is_settled() and person.seat_part() == 1.0, "on the chair")
	is_true(is_equal_approx(_hips(person), -PersonMoves.SEAT_DROP), "the hips are down")
	is_true(person._turns[Bone.THIGH_L].x < -1.3 and person._turns[Bone.SHIN_L].x > 1.3, "the knees are bent")
	person.is_seated = false
	_run(person, 3.0)
	is_true(person.seat_part() == 0.0 and absf(_hips(person)) < 0.01, "standing again")
	is_true(absf(person._turns[Bone.THIGH_L].x) < 0.05, "the legs are straight")


func test_nobody_walks_while_seated() -> void:
	var person := _person()
	person.is_seated = true
	_run(person, 1.0)
	person.walk([Vector3(3, 0, 0)])
	_run(person, 0.5)
	equal(person.position, Vector3.ZERO)
	person.is_seated = false
	_run(person, 4.0)
	equal(person.position, Vector3(3, 0, 0))


func test_every_act_moves_something() -> void:
	var still := PersonMoves.stand(1.0)
	for act: PersonMoves.Act in PersonMoves.Act.values():
		var turns := PersonMoves.stand(1.0)
		PersonMoves.do(act, turns, 1.0)
		equal(turns == still, act == PersonMoves.Act.NONE, PersonMoves.Act.keys()[act])


func test_a_body_whose_fine_part_is_damaged_shows_the_light_one() -> void:
	var model := PersonModel.from_bytes(_changed(func(bytes: PackedByteArray) -> void: bytes.encode_u16(bytes.size() - 2, 65535)))
	is_true(model != null, "good enough for the café")
	is_true(not model.is_whole(), "but the pack builder refuses it")
	equal(model.fine_mesh, model.mesh)
