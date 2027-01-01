class_name PersonModel
extends RefCounted
## The body of one person: a sculpted mesh and the joints it bends at.
##
## There are two bodies in one: a light one for a room full of people, and a fine one to
## look at closely. The light one uses only the first of the vertices.
##
## A .person file is gzip over: "HKP1", vertices and indices of the light body, vertices and
## indices of the fine one, height, the joints as 15 times x y z, then for all vertices
## positions (3 x int16, 12000 to a metre), normals (3 x int8), colours (3 bytes), shine
## (1 byte), bones (3 bytes) and the weights of the second and third bone (2 bytes), then the
## triangles as uint16, clockwise, first the light ones.

const MARK := 0x31504b48
const HEADER := 24
const JOINT_BYTES := 45 * 4
const VERTEX_BYTES := 18
const UNITS_PER_METRE := 12000.0
## Far more than any person needs. Stops a bad file from filling the memory.
const MOST_BYTES := 4 << 20
const MATERIAL := preload("res://game/people/person.tres")

## Parent of every bone, in the order of [enum PersonMoves.Bone].
const PARENTS: PackedInt32Array = [-1, 0, 1, 2, 2, 2, 2, 1, 7, 1, 9, 0, 11, 0, 13]
## The bodies were sculpted with the arms held open by this much.
const OPEN_ARMS := 0.62
const UPPER_ARM := 0.27

## Made the first time it is asked for: bodies are read in the background, but meshes are
## best made by the main thread.
var mesh: ArrayMesh:
	get:
		if mesh == null:
			mesh = _make_mesh(_light)
			_light = []
		return mesh
## The one to look at closely. Read from the file when it is first needed; if that part is
## damaged it is the light one.
var fine_mesh: ArrayMesh:
	get:
		if fine_mesh == null:
			read_closely()
			fine_mesh = _make_mesh(_fine) if _fine else mesh
			_fine = []
		return fine_mesh
var skin: Skin
## How tall they are, 1 being an ordinary grown-up.
var height := 1.0
## Where each bone starts, measured from its parent.
var offsets: PackedVector3Array = []

var _light := []
var _fine := []
var _bytes: PackedByteArray = []
var _vertices := 0
var _first_fine := 0
var _fine_indices := 0


## Reads a .person file. Returns null if it is damaged.
static func from_bytes(packed: PackedByteArray) -> PersonModel:
	if packed.size() < HEADER or packed[0] != 0x1f or packed[1] != 0x8b:
		return null
	var bytes := packed.decompress_dynamic(MOST_BYTES, FileAccess.COMPRESSION_GZIP)
	if bytes.size() < HEADER + JOINT_BYTES or bytes.decode_u32(0) != MARK:
		return null
	var light := bytes.decode_u32(4)
	var light_indices := bytes.decode_u32(8)
	var model := PersonModel.new()
	model._bytes = bytes
	model._vertices = bytes.decode_u32(12)
	model._fine_indices = bytes.decode_u32(16)
	model.height = clampf(bytes.decode_float(20), 0.3, 2.0)
	var indices := light_indices + model._fine_indices
	var size := HEADER + JOINT_BYTES + model._vertices * VERTEX_BYTES + indices * 2
	var has_triangles := light_indices > 0 and light_indices % 3 == 0 and model._fine_indices > 0 and model._fine_indices % 3 == 0
	if light == 0 or light > model._vertices or not has_triangles or bytes.size() != size:
		return null
	model._first_fine = bytes.size() - model._fine_indices * 2
	model._read_joints(bytes.slice(HEADER, HEADER + JOINT_BYTES).to_float32_array())
	model._light = _read_mesh(bytes, model._vertices, light, model._first_fine - light_indices * 2, light_indices)
	return model if model._light else null


## Reads the fine body. Do it in the background, before asking for [member fine_mesh].
func read_closely() -> void:
	if _bytes:
		_fine = _read_mesh(_bytes, _vertices, _vertices, _first_fine, _fine_indices)
		_bytes = PackedByteArray()


func is_read_closely() -> bool:
	return _bytes.is_empty()


## Is every part of the body fit to be shown?
func is_whole() -> bool:
	return fine_mesh != mesh


static func _make_mesh(arrays: Array) -> ArrayMesh:
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	made.surface_set_material(0, MATERIAL)
	return made


## The pose the body was sculpted in.
func rest(bone: int) -> Transform3D:
	var turn := Basis.IDENTITY
	if bone == PersonMoves.Bone.ARM_L:
		turn = Basis(Vector3.BACK, OPEN_ARMS)
	elif bone == PersonMoves.Bone.ARM_R:
		turn = Basis(Vector3.BACK, -OPEN_ARMS)
	return Transform3D(turn, offsets[bone])


func _read_joints(numbers: PackedFloat32Array) -> void:
	offsets.resize(PARENTS.size())
	skin = Skin.new()
	var global: Array[Transform3D] = []
	for bone in PARENTS.size():
		var parent := PARENTS[bone]
		if parent >= 0:
			offsets[bone] = _joint(numbers, bone) - _joint(numbers, parent)
		if bone == PersonMoves.Bone.FOREARM_L or bone == PersonMoves.Bone.FOREARM_R:
			offsets[bone] = Vector3(0, -UPPER_ARM, 0)
		global.append(global[parent] * rest(bone) if parent >= 0 else rest(bone))
		skin.add_bind(bone, global[bone].affine_inverse())


static func _joint(numbers: PackedFloat32Array, bone: int) -> Vector3:
	return Vector3(numbers[bone * 3], numbers[bone * 3 + 1], numbers[bone * 3 + 2])


## Reads the first [param used] of [param count] vertices, and the triangles from [param first].
## The answer is empty if a vertex hangs on a bone, or a triangle on a vertex, that is not there.
static func _read_mesh(bytes: PackedByteArray, count: int, used: int, first: int, index_count: int) -> Array:
	var positions: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var colors: PackedColorArray = []
	var bones: PackedInt32Array = []
	var weights: PackedFloat32Array = []
	positions.resize(used)
	normals.resize(used)
	colors.resize(used)
	bones.resize(used * 4)
	weights.resize(used * 4)
	var start := HEADER + JOINT_BYTES
	for i in used:
		var at := start + i * 6
		positions[i] = Vector3(bytes.decode_s16(at), bytes.decode_s16(at + 2), bytes.decode_s16(at + 4)) / UNITS_PER_METRE
		at = start + count * 6 + i * 3
		normals[i] = Vector3(bytes.decode_s8(at), bytes.decode_s8(at + 1), bytes.decode_s8(at + 2)).normalized()
		at = start + count * 9 + i * 3
		colors[i] = Color8(bytes[at], bytes[at + 1], bytes[at + 2], bytes[start + count * 12 + i])
		at = start + count * 13 + i * 3
		var share := start + count * 16 + i * 2
		for part in 3:
			if bytes[at + part] >= PARENTS.size():
				return []
			bones[i * 4 + part] = bytes[at + part]
		weights[i * 4 + 1] = bytes[share] / 255.0
		weights[i * 4 + 2] = bytes[share + 1] / 255.0
		weights[i * 4] = maxf(0.0, 1.0 - weights[i * 4 + 1] - weights[i * 4 + 2])
	var triangles: PackedInt32Array = []
	triangles.resize(index_count)
	for i in index_count:
		triangles[i] = bytes.decode_u16(first + i * 2)
		if triangles[i] >= used:
			return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = triangles
	return arrays
