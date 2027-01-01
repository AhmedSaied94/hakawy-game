class_name StreetGuests
extends Node3D
## Six guests of the street. As many of them sit at the player's tables as the player has of the
## street, and who changes their mind gets up and walks over.

const Act := PersonMoves.Act
const ACTS: Array[Act] = [Act.DRINK, Act.CHAT, Act.DRINK, Act.CHAT, Act.CHAT, Act.CLAP]
## Tables and chairs in front of a café. x grows away from the middle of the street.
const TABLES: PackedVector2Array = [Vector2(1.12, 1.9), Vector2(-0.72, 2.35)]
const CHAIRS: PackedVector2Array = [Vector2(-0.62, 0.12), Vector2(0.62, 0.12), Vector2(0, -0.68)]
## Table and chair of each guest, in the order they fill up.
const SEATS: Array[Vector2i] = [Vector2i(1, 2), Vector2i(0, 2), Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]
## Everybody crosses the street here.
const CROSSING := Vector3(0, 0, 4.5)
const AISLE := 0.2
const BESIDE := 0.45
const PACE := 1.7

var _names: PackedStringArray
var _patrons: Array[Patron] = []
## Those whose body cannot be read. Their chair stays empty.
var _missing: Dictionary[int, bool] = {}
## Who sits, or goes to sit, at the player's tables.
var _is_ours: Array[bool] = []


## Starts reading the bodies, so that [method _process] can seat them soon.
func _init(names: PackedStringArray, ours: int) -> void:
	_names = names
	for i in names.size():
		_patrons.append(null)
		_is_ours.append(i < ours)
	Content.prepare_people(names)


static func count_of(share: int) -> int:
	return roundi(SEATS.size() * (100 - share) / 100.0)


## Where a point in front of a café is on the street. [param side] is 1 for ours.
static func place(side: float, point: Vector2) -> Vector3:
	return StreetView.front(side) * Vector3(point.x * side, 0, point.y)


func show_ours(count: int) -> void:
	for i in _names.size():
		if _is_ours[i] != (i < count):
			_is_ours[i] = i < count
			if _patrons[i]:
				_patrons[i].leave(PACE)


func _process(delta: float) -> void:
	for i in _names.size():
		var patron := _patrons[i]
		if patron == null:
			if not _missing.has(i) and Content.is_person_ready(_names[i]):
				_patrons[i] = _seated(i)
			continue
		patron.step(delta)
		if patron.stage == Patron.Stage.GONE:
			_patrons[i] = _coming(patron.person, i)
		elif patron.stage == Patron.Stage.SEATED:
			patron.person.act = ACTS[i % ACTS.size()]


func _coming(person: Person3D, i: int) -> Patron:
	var side := 1.0 if _is_ours[i] else -1.0
	var seat := SEATS[i if _is_ours[i] else _names.size() - 1 - i]
	var table := TABLES[seat.x]
	var chair := table + CHAIRS[seat.y]
	# Beside the chair, on the side of the street or of the gap between the tables.
	var offset := CHAIRS[seat.y].normalized()
	var beside := chair + Vector2(-offset.y, offset.x) * BESIDE * (1.0 if offset.x > 0.0 or (offset.x == 0.0 and seat.x == 1) else -1.0)
	var way := PackedVector3Array([CROSSING, place(side, Vector2(AISLE, 3.3))])
	if seat.y == 2:
		way.append(place(side, Vector2(AISLE, chair.y)))
	way.append(place(side, beside))
	return Patron.new(person, way, place(side, chair), place(side, table), 0.0)


## Sitting there already when the player looks.
func _seated(i: int) -> Patron:
	var body := Content.person_model(_names[i])
	if body == null:
		_missing[i] = true
		return null
	var person := Person3D.new(body)
	add_child(person)
	var patron := _coming(person, i)
	patron.sit_at_once()
	return patron
