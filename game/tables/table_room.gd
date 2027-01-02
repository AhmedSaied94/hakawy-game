class_name TableRoom
extends Node3D
## The corner of the café where people play: a marble table, and somebody on the chair across from the
## player. The top of the table is at height 0, its middle near the origin.

const Act := PersonMoves.Act
const TOP := Vector2(1.3, 1.34)
const TOP_AT := Vector3(0, -0.0012, 0.12)
const GROUND := 5.2
## The room goes on to both sides, for a wide window.
const BESIDE: PackedInt32Array = [-1, 0, 1]
const GROUND_AT := Vector3(0, -0.78, -0.6)
const WALL_AT := Vector3(0, 0.45, -2.3)
const POSTER_AT := Vector3(-0.72, 0.72, -2.27)
const MIRROR_AT := Vector3(0.78, 0.74, -2.27)
const SHELVES: PackedFloat32Array = [0.36, 0.74]
const SHELF_WIDTH := 0.66
const FEW_CUPS := 3
const MOST_IN_ROW := 7
## How large a cup is, for the room it has.
const CUP_ZOOM := 4.3
const CUPS_AT := -2.14
## Where somebody sits: a little farther away while the whole table must be seen.
const SEAT := Vector3(0, -0.9, -1.2)
const NEAR_SEAT := Vector3(0, -0.8, -1.1)
const PERSON_ZOOM := 0.96
const LAMP_AT := Vector3(0.35, 1.5, 0.35)

var paint: TablePaint

var _who := ""
var _seat := SEAT
var _person: Person3D
## What they do now, and for how long. They may still be on their way to the chair.
var _act := Act.WAIT
var _acts_for := 0.0
var _talks_for := 0.0


## With [param has_shelf] there is a shelf for cups on the wall instead of a mirror.
func _init(paints: TablePaint, has_shelf := false) -> void:
	paint = paints
	add_child(StreetLight.new(false, 7.0))
	var lamp := OmniLight3D.new()
	lamp.position = LAMP_AT
	lamp.light_color = Color("ffd29a")
	lamp.light_energy = 0.2
	lamp.omni_range = 3.4
	add_child(lamp)
	_add(_table())
	_add(_wall(has_shelf))
	_add(_chair())


func _process(delta: float) -> void:
	if _person == null and _who and Content.is_person_ready(_who):
		_sit_down()
	if _person == null:
		return
	_acts_for -= delta
	_talks_for -= delta
	_person.act = _act if _acts_for > 0.0 else Act.WAIT
	_person.is_talking = _talks_for > 0.0
	_person.step(delta)


## Somebody takes the chair, as soon as their body is read.
func seat(who: String, is_near := false) -> void:
	if who == _who:
		return
	if _person:
		_person.queue_free()
		_person = null
	_who = who
	_seat = NEAR_SEAT if is_near else SEAT
	Content.prepare_people([who], true)


## The chair is free again.
func leave() -> void:
	_who = ""
	if _person:
		_person.queue_free()
		_person = null


## The one across does something for a while.
func act(what: Act, seconds: float) -> void:
	_act = what
	_acts_for = seconds


func say(seconds: float) -> void:
	_talks_for = seconds


## Something worth looking at, or null.
func look_at_place(at: Variant) -> void:
	if _person:
		_person.look = to_global(at) if at is Vector3 else at


## The cups that were won, first the upper shelf. They move together when there are many.
func show_cups(count: int) -> void:
	var cup := GamePieces.cup()
	var on_shelf := maxi(FEW_CUPS, ceili(count / float(SHELVES.size())))
	var rows := ceili(on_shelf / float(MOST_IN_ROW))
	var in_row := ceili(on_shelf / float(rows))
	var gap := SHELF_WIDTH / in_row
	for i in mini(count, on_shelf * SHELVES.size()):
		@warning_ignore("integer_division")
		var place := Vector2i(i % on_shelf % in_row, i % on_shelf / in_row)
		@warning_ignore("integer_division")
		var height := SHELVES[1 - i / on_shelf] + 0.015
		_add(cup, Transform3D(Basis(Vector3.UP, 0.2 * (i % FEW_CUPS) - 0.3).scaled(Vector3.ONE * CUP_ZOOM * gap),
			Vector3(MIRROR_AT.x + (place.x - (in_row - 1) / 2.0) * gap, height, CUPS_AT - place.y * gap)))


func _sit_down() -> void:
	var model := Content.person_model(_who)
	if model == null:
		_who = ""
		return
	_person = Person3D.new(model, true)
	_person.scale *= PERSON_ZOOM
	_person.position = _seat
	_person.be_seated()
	add_child(_person)
	_person.step(1.0)


func _add(mesh: Mesh, place := Transform3D.IDENTITY) -> void:
	var thing := MeshInstance3D.new()
	thing.mesh = mesh
	thing.transform = place
	add_child(thing)


func _table() -> ArrayMesh:
	var shapes := Shapes.new()
	shapes.box(CafePaint.marble, Vector3(TOP.x, 0.03, TOP.y), Vector3(0, -0.017, TOP_AT.z))
	shapes.plane(paint.of("top"), TOP, TOP_AT)
	for side: int in [-1, 1]:
		shapes.box(CafePaint.brass, Vector3(0.02, 0.04, TOP.y + 0.04), Vector3(side * 0.66, -0.018, TOP_AT.z))
		shapes.box(CafePaint.brass, Vector3(TOP.x + 0.04, 0.04, 0.02), Vector3(0, -0.018, TOP_AT.z + side * 0.68))
	shapes.cylinder(CafePaint.iron, 0.05, 0.05, 0.7, Vector3(0, -0.38, 0.1), Vector3.ZERO, 12)
	for side in BESIDE:
		shapes.plane(paint.of("ground"), Vector2.ONE * GROUND, GROUND_AT + Vector3(side * GROUND, 0, 0))
	return shapes.build()


func _wall(has_shelf: bool) -> ArrayMesh:
	var upright := Vector3(PI / 2.0, 0, 0)
	var shapes := Shapes.new()
	for side in BESIDE:
		shapes.plane(paint.of("wall"), Vector2(GROUND, GROUND / 2.0), WALL_AT + Vector3(side * GROUND, 0, 0), upright)
	# On a long phone one sees higher. The same picture upside down goes on with the plaster.
	shapes.plane(paint.of("wall"), Vector2(GROUND, GROUND / 2.0), WALL_AT + Vector3(0, GROUND / 2.0, 0), Vector3(-PI / 2.0, PI, 0))
	shapes.box(CafePaint.dark_wood, Vector3(0.66, 0.96, 0.03), POSTER_AT)
	shapes.plane(paint.of("poster"), Vector2(0.6, 0.9), POSTER_AT + Vector3.BACK * 0.02, upright)
	if not has_shelf:
		shapes.box(CafePaint.dark_wood, Vector3(0.66, 0.86, 0.03), MIRROR_AT)
		shapes.plane(paint.of("mirror"), Vector2(0.58, 0.78), MIRROR_AT + Vector3.BACK * 0.02, upright)
		return shapes.build()
	for height in SHELVES:
		shapes.box(CafePaint.wood, Vector3(0.72, 0.03, 0.2), Vector3(MIRROR_AT.x, height, -2.18))
		for side: int in [-1, 1]:
			shapes.box(CafePaint.dark_wood, Vector3(0.03, 0.12, 0.16), Vector3(MIRROR_AT.x + side * 0.28, height - 0.07, -2.2))
	return shapes.build()


static func _chair() -> ArrayMesh:
	var shapes := Shapes.new().box(CafePaint.straw, Vector3(0.46, 0.04, 0.44), Vector3(0, -0.33, -1.06))
	for side: int in [-1, 1]:
		shapes.cylinder(CafePaint.wood, 0.02, 0.02, 0.95, Vector3(side * 0.22, -0.28, -1.28), Vector3.ZERO, 8)
		shapes.cylinder(CafePaint.wood, 0.02, 0.02, 0.44, Vector3(side * 0.22, -0.56, -0.86), Vector3.ZERO, 8)
	for height: float in [0.02, 0.12, 0.2]:
		shapes.box(CafePaint.wood, Vector3(0.44, 0.05, 0.02), Vector3(0, height, -1.28))
	return shapes.build()
