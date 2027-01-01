class_name LiveRadio
extends AudioStreamPlayer
## Plays a station from the internet while it is sending. It decodes in the background, calls again
## when the connection is lost, and hangs up when nobody has listened for a while.

signal changed

enum State { OFF, CALLING, PLAYING, LOST }

## Seconds without a byte until the connection counts as lost.
const PATIENCE := 12.0
## Seconds until the next call, after one failure, two failures, and so on.
const WAITS: PackedFloat32Array = [1.0, 5.0, 15.0, 30.0, 60.0]
## Seconds of sound that must be there before it starts, so that a slow connection does not stutter.
const READY := 1.5
## With so much waiting it takes nothing more from the station for a while. Most send some of what
## was before when they are called, and a broken one may send without end.
const MOST := 20.0
## Seconds until a station that sends something, but nothing to hear, counts as lost.
const LONGEST_CALL := 25.0
## Mobile data costs money: after so many seconds unheard it hangs up.
const UNHEARD := 30.0
const SPEAKER := 0.4
## Played sound is thrown away in lumps of so many seconds.
const LUMP := 2.0

## Can anybody hear it? Without that it stays on the newest part.
var is_heard := false
var state := State.OFF:
	set(value):
		if state != value:
			state = value
			changed.emit()

var _url := ""
var _call: StationCall
var _frames: Mp3Frames
var _rate := 0
## Everything that is decoded, and how much of it the speaker has.
var _sound: PackedVector2Array = []
var _at := 0
var _task := -1
var _decoded: Array = []
## The speaker has something to play, or waits with it. How much fits in there while it is empty.
var _is_speaking := false
var _room := 0
var _silence := 0.0
var _calling := 0.0
var _unheard := 0.0
var _failures := 0
var _wait := 0.0


func _process(delta: float) -> void:
	if state == State.OFF:
		return
	_unheard = 0.0 if is_heard else _unheard + delta
	if _unheard > UNHEARD:
		_sleep()
		return
	if _call == null:
		_wait -= delta
		if _wait <= 0.0 and is_heard:
			_call_station()
	else:
		_listen(delta)
	_decode()
	_speak()


func _exit_tree() -> void:
	hang_up()


func tune(url: String) -> void:
	if url == _url and state != State.OFF:
		return
	hang_up()
	_url = url
	_unheard = 0.0
	state = State.CALLING


func hang_up() -> void:
	_forget()
	_url = ""
	_failures = 0
	_wait = 0.0
	state = State.OFF


func _forget() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_call = null
	_decoded = []
	_empty()


func _empty() -> void:
	_sound = []
	_at = 0
	_hush()


func _hush() -> void:
	stop()
	_is_speaking = false


## It calls again as soon as somebody can hear it.
func _sleep() -> void:
	if _call or _is_speaking:
		_forget()
		_wait = 0.0
		state = State.CALLING


func _call_station() -> void:
	_call = StationCall.new(_url)
	_frames = Mp3Frames.new()
	_silence = 0.0
	_calling = 0.0


func _listen(delta: float) -> void:
	if _frames.waiting() > MOST or (is_heard and _seconds_here() > MOST):
		return
	var bytes := _call.step()
	_silence = 0.0 if bytes else _silence + delta
	_calling = _calling + delta if state == State.CALLING and is_heard else 0.0
	if bytes:
		_frames.add(bytes)
	if _call.problem.is_empty() and _silence < PATIENCE and _calling < LONGEST_CALL and not _frames.is_rubbish:
		return
	_call = null
	_wait = WAITS[mini(_failures, WAITS.size() - 1)]
	_failures += 1
	# What is here already can still be heard.
	if not _is_speaking:
		state = State.LOST


func _decode() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_sound.append_array(_decoded[0])
		if not is_heard:
			# It stays live.
			_at = maxi(_at, _sound.size() - int(READY * _rate))
		_throw_away_old()
	var piece := _frames.take() if _frames else null
	if piece == null:
		return
	if piece.rate != _rate:
		# Another station, or it changed its mind. The speaker must be another one too.
		_empty()
		_rate = piece.rate
	var holder := []
	_decoded = holder
	_task = WorkerThreadPool.add_task(func() -> void: holder.append(piece.decode()))


func _seconds_here() -> float:
	return float(_sound.size() - _at) / _rate if _rate else 0.0


func _throw_away_old() -> void:
	if _at > LUMP * _rate:
		_sound = _sound.slice(_at)
		_at = 0


func _speak() -> void:
	stream_paused = not is_heard
	if not is_heard:
		return
	if not _is_speaking:
		if _seconds_here() < READY:
			return
		_start()
	var speaker: AudioStreamGeneratorPlayback = get_stream_playback()
	var free := speaker.get_frames_available()
	var count := mini(free, _sound.size() - _at)
	if count > 0:
		speaker.push_buffer(_sound.slice(_at, _at + count))
		_at += count
	elif free >= _room:
		# Everything was heard. Wait for more.
		_hush()
		state = State.CALLING if _call else State.LOST


func _start() -> void:
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = _rate
	generator.buffer_length = SPEAKER
	stream = generator
	play()
	_is_speaking = true
	_room = (get_stream_playback() as AudioStreamGeneratorPlayback).get_frames_available()
	_failures = 0
	state = State.PLAYING
