class_name MomentPanel
extends Control
## The height of a big night, seen from close: the player blows out candles and hands over
## roses, or hits the beat together with everyone else.

signal finished(score: float)
## Something was touched at the right time.
signal hit

const BEAT := "beat"
## Seconds between two beats, and before the first one.
const BEAT_TIME := 0.76
const LEAD := 1.6
## How far from the beat a hit still counts.
const TOLERANCE := 0.16
## How much softer a hit off the beat sounds, in decibels.
const OFF_BEAT := -12.0
const RING_SIZE := 300.0
## For touching everything there is.
const TOUCH_TIME := 11.0
const REACH := 74.0
const MARK_SIZE := 34.0
const MARK_GROWTH := 4.0
const MARK_PACE := 6.0
const LAST_LOOK := 1.1
const WELL_DONE := 0.6

var about: Dictionary

var _party_moment: PartyMoment
var _cafe: CafeView
var _time := -LEAD
var _last_beat := -1
var _hits := 0
var _is_done := false
## Candle number to the seconds until it burns again.
var _out: Dictionary[int, float] = {}

@onready var _ring: DrumRing = %Ring


func _ready() -> void:
	%Title.text = about.title
	%Hint.text = about.hint
	_ring.visible = _is_beat()
	_ring.size = Vector2.ONE * RING_SIZE


## Goes up to the stage of [param cafe].
func open(cafe: CafeView) -> void:
	_cafe = cafe
	_party_moment = cafe.stage.moment
	_party_moment.visible = true
	cafe.look_closer(_party_moment.to_global(Vector3(about.at[0], about.at[1], about.at[2])), about.near)


func _process(delta: float) -> void:
	if _is_done:
		return
	_time += delta
	if _is_beat():
		_run_beat()
	else:
		_run_touching(delta)


func _gui_input(event: InputEvent) -> void:
	if _is_done or event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if _is_beat():
		strike()
	else:
		touch(event.position)


## The player hits, now.
func strike() -> void:
	var beat := roundi(_time / BEAT_TIME)
	if beat < 0 or beat >= _count() or beat == _last_beat or absf(_time - beat * BEAT_TIME) > TOLERANCE:
		Sounds.play("tak", OFF_BEAT)
		return
	_last_beat = beat
	_hits += 1
	_party_moment.fall()
	Sounds.play("tak" if beat % 2 else "doum")
	_celebrate()


## The player touches what is at a point of the screen.
func touch(at: Vector2) -> void:
	var nearest := -1
	var best := REACH
	for target in _party_moment.count():
		var distance := at.distance_to(_cafe.to_view(_party_moment.place_of(target)))
		if _party_moment.is_lit(target) and distance < best:
			nearest = target
			best = distance
	if nearest < 0:
		return
	_party_moment.put_out(nearest)
	_out[nearest] = about.relights
	_hits = maxi(_hits, _out.size())
	Sounds.play("paper")
	_celebrate()
	if _out.size() == _count():
		_finish()


## A ring around everything that is still to touch.
func _draw() -> void:
	if _is_done or _is_beat() or _party_moment == null:
		return
	var radius := MARK_SIZE + sin(_time * MARK_PACE) * MARK_GROWTH
	for target in _party_moment.count():
		if _party_moment.is_lit(target):
			var at := _cafe.to_view(_party_moment.place_of(target))
			draw_arc(at, radius, 0.0, TAU, 40, TapRing.EDGE, TapRing.WIDTH + 2.0, true)
			draw_arc(at, radius, 0.0, TAU, 40, TapRing.COLOR, TapRing.WIDTH, true)


func _is_beat() -> bool:
	return about.kind == BEAT


func _count() -> int:
	return int(about.count) if _is_beat() else _party_moment.count()


func _run_beat() -> void:
	_ring.closeness = fposmod(_time / BEAT_TIME, 1.0)
	_ring.position = _cafe.to_view(_party_moment.to_global(Vector3(about.at[0], about.at[1], about.at[2]))) - _ring.size / 2.0
	_show_time(1.0 - maxf(0.0, _time) / (_count() * BEAT_TIME))
	if _time > (_count() - 1) * BEAT_TIME + TOLERANCE:
		_finish()


func _run_touching(delta: float) -> void:
	for target: int in _out.keys():
		_out[target] -= delta
		if _out[target] <= 0.0:
			_out.erase(target)
			_party_moment.light(target)
	queue_redraw()
	var passed := (_time + LEAD) / TOUCH_TIME
	_show_time(1.0 - passed)
	if passed >= 1.0:
		_finish()


func _show_time(left: float) -> void:
	%Time.value = left


func _celebrate() -> void:
	Settings.buzz(Feel.BEAT)
	hit.emit()


## For candles the last ones are the hardest, so the most that were out at once count.
func _finish() -> void:
	_is_done = true
	_ring.visible = false
	queue_redraw()
	var score := float(_hits) / _count()
	%Hint.text = "الله! كلهم مع بعض!" if score > WELL_DONE else "معلش، المهم اللمة"
	# A tween waits while the game stands still, a timer would not.
	create_tween().tween_callback(func() -> void:
		_cafe.look_back()
		finished.emit(score)).set_delay(LAST_LOOK)
