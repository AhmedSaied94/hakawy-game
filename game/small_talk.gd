class_name SmallTalk
extends Node
## Guests who say something to each other while the café is open, as the night has it in "chats".
##
## The first line waits for a quiet moment like any other chat, and for one that is long enough:
## nothing may happen before everything is said. Whoever is meant replies as soon as they can. Who
## had something to say about the work in the meantime comes first, and after a warning or a long
## wait the rest is not said any more.

## Silence around the lines, in seconds.
const ROOM := 1.5
## On a busy night no moment is quiet. Whoever waited this long takes the next pause.
const PATIENCE := 12.0
## After this many seconds nobody knows what a reply is about.
const TOO_LATE := 6.0

var _shift: Shift
var _speech: Speech
var _due: Array
## The talk whose time has come, as [who, recording], without what was said already.
var _lines: Array[Array] = []
## Since when the next line waits, in seconds of the night.
var _since := 0.0
## The line that is said now.
var _said: AudioStream
## The first line was heard, so the next one is a reply.
var _is_reply := false


func _init(shift: Shift, speech := Sounds.speech) -> void:
	_shift = shift
	_speech = speech
	_due = shift.setup.chats.duplicate()


func _process(_delta: float) -> void:
	step()


func step() -> void:
	if _shift.result:
		return
	if _said:
		if not _speech.is_saying(_said):
			_finish_line()
	elif _lines and _is_reply:
		_reply()
	elif _lines:
		_begin()
	elif _due and _shift.time >= _due[0].at:
		_lines = _recorded(_due.pop_front().talk)
		_is_reply = false
		_since = _shift.time


func _begin() -> void:
	if _shift.event or not _has_time():
		return
	if _speech.is_free() and _shift.time > _since + PATIENCE:
		_say(Speech.Urgency.ANSWER)
	else:
		_say(Speech.Urgency.CHAT)


func _finish_line() -> void:
	_said = null
	_is_reply = true
	_since = _shift.time
	# Only a warning starts before there was any silence.
	if _speech.is_talking():
		_lines.clear()


func _reply() -> void:
	if _speech.is_free():
		_say(Speech.Urgency.ANSWER)
	elif _shift.time > _since + TOO_LATE:
		_lines.clear()


func _say(urgency: Speech.Urgency) -> void:
	if _speech.say(_lines[0][1], _lines[0][0], urgency):
		_said = _lines.pop_front()[1]


## Will the next event, or the end of the night, leave them enough time?
func _has_time() -> bool:
	var end: float = _shift.time + ROOM
	for line in _lines:
		end += line[1].get_length()
	var is_in_the_way := func(event: Dictionary) -> bool: return event.at > _shift.time - ROOM and event.at < end
	return end < _shift.setup.seconds and not _shift.setup.events.any(is_in_the_way)


## Nothing if a part of it was never recorded.
func _recorded(talk: Array) -> Array[Array]:
	var found: Array[Array] = []
	for line: Array in talk:
		var recording := Content.line(line[0], line[1])
		if recording == null:
			return []
		found.append([line[0], recording])
	return found
