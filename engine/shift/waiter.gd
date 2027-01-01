class_name Waiter
extends RefCounted
## Zika. He carries orders by himself; the player tells him whose order to take.

enum Job { TAKE, PICK_UP, SERVE }

const SPEED := 300.0
## Seconds each job takes once he is there.
const JOB_TIMES: Dictionary[Job, float] = {Job.TAKE: 0.22, Job.PICK_UP: 0.16, Job.SERVE: 0.34}
## He runs to a table whose patience is below this, even with room left on the tray.
const URGENT := 0.35

var position := Vector2.ZERO
var tray: Array[DrinkOrder] = []
var is_walking := false

var _floor: CafeFloor
## Guests whose order he will take, in the order they were tapped.
var _to_take: PackedInt32Array = []
var _job := -1
## The guest of the present job, or 0 when he is going to the counter.
var _guest_id := 0
var _path: PackedVector2Array = []
var _time_left := 0.0


func _init(cafe_floor: CafeFloor) -> void:
	_floor = cafe_floor
	position = cafe_floor.counter_spot()


func call_to(guest: Guest) -> void:
	if not is_called_to(guest):
		_to_take.append(guest.id)


func is_called_to(guest: Guest) -> bool:
	return _to_take.has(guest.id) or (_job == Job.TAKE and _guest_id == guest.id)


## Drops everything that has to do with a guest who left.
func forget(guest_id: int) -> void:
	tray = tray.filter(func(order: DrinkOrder) -> bool: return order.guest_id != guest_id)
	while _to_take.has(guest_id):
		_to_take.remove_at(_to_take.find(guest_id))
	if _guest_id == guest_id:
		_job = -1


## The [enum Job] he is doing right now, or -1 while he walks or rests.
func doing() -> int:
	return _job if _path.is_empty() else -1


## The guest he is with or on his way to, or 0.
func with_guest() -> int:
	return _guest_id if _job >= 0 else 0


func stop() -> void:
	_to_take.clear()
	_job = -1
	is_walking = false


func step(shift: Shift, delta: float) -> void:
	is_walking = false
	if _job < 0:
		_choose_job(shift)
	if _job < 0:
		return
	if _path:
		_walk(shift, delta)
	elif _time_left > 0.0:
		_time_left -= delta
	else:
		_finish_job(shift)


func _choose_job(shift: Shift) -> void:
	var nearest := _nearest_to_serve(shift)
	var is_full := tray.size() >= shift.tray_size()
	var is_urgent := tray.any(func(order: DrinkOrder) -> bool: return shift.guest(order.guest_id).mood() < URGENT)
	var is_idle := _to_take.is_empty() and shift.counter.is_empty()
	if nearest and (is_full or is_urgent or is_idle):
		_start(Job.SERVE, nearest.id, shift)
	elif _to_take:
		var next := _to_take[0]
		_to_take.remove_at(0)
		_start(Job.TAKE, next, shift)
	elif shift.counter and not is_full:
		_start(Job.PICK_UP, 0, shift)


func _start(job: Job, guest_id: int, shift: Shift) -> void:
	_job = job
	_guest_id = guest_id
	_time_left = JOB_TIMES[job]
	var target := _floor.counter_spot() if job == Job.PICK_UP else _floor.table_spot(shift.table_of(guest_id))
	_path = _floor.walk(position, target)


func _walk(shift: Shift, delta: float) -> void:
	var left := SPEED * shift.waiter_speed() * delta
	is_walking = true
	while left > 0.0 and _path:
		var distance := position.distance_to(_path[0])
		position = position.move_toward(_path[0], left)
		left -= distance
		if left >= 0.0:
			_path.remove_at(0)


func _finish_job(shift: Shift) -> void:
	var job := _job
	_job = -1
	match job:
		Job.TAKE:
			shift.take_order(_guest_id)
		Job.PICK_UP:
			while shift.counter and tray.size() < shift.tray_size():
				tray.append(shift.counter.pop_front())
		Job.SERVE:
			for order in tray:
				if order.guest_id == _guest_id:
					tray.erase(order)
					shift.serve(order)
					break


func _nearest_to_serve(shift: Shift) -> Guest:
	var nearest: Guest = null
	var best := INF
	for order in tray:
		var distance := position.distance_to(_floor.tables[shift.table_of(order.guest_id)])
		if distance < best:
			best = distance
			nearest = shift.guest(order.guest_id)
	return nearest
