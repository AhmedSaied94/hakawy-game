class_name Speech
extends Node
## Only one person talks at a time. Who may, and when, is decided here.
##
## Small talk needs a quiet moment and is forgotten if there is none. An answer waits for its
## turn, but not for long: after that nobody would know what it is about. A call is an answer
## that is left out when there was a lot of talk already, so that the music and the café can be
## heard too. A warning cuts everything else short.

enum Urgency { CHAT, CALL, ANSWER, ALERT }

## Silence between two lines, in seconds.
const BREATH := 0.25
## Silence before somebody starts to chat again.
const CHAT_GAP := 2.5
## The same person does not chat all the time.
const SAME_PERSON_GAP := 8.0
## An answer that had to wait longer is not said any more.
const TOO_LATE := 3.5
## No more calls while people talked for more than this part of the last seconds.
const MOST_TALK := 0.42
## How many seconds are "the last seconds".
const MEMORY := 9.0
## A line that is cut short fades out this fast.
const CUT := 0.1
const SILENT := -60.0

## The game stands still, and so does the talk.
var is_held := false:
	set(value):
		is_held = value
		for player in _players:
			player.stream_paused = value


## Something to say.
class Line:
	var stream: AudioStream
	var who := ""
	var urgency := Urgency.CHAT
	var waited := 0.0


var _players: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _now: Line
var _next: Line
var _left := 0.0
var _silence := CHAT_GAP
var _clock := 0.0
## The part of the last seconds in which somebody talked.
var _talk := 0.0
## Who chatted last at what time.
var _chats: Dictionary[String, float] = {}


func _ready() -> void:
	for player in _players:
		player.bus = &"Voices"
		add_child(player)


func _process(delta: float) -> void:
	if not is_held:
		step(delta)


## Returns false if it will not be said.
func say(stream: AudioStream, who: String, urgency := Urgency.CHAT) -> bool:
	if stream == null:
		return false
	var line := Line.new()
	line.stream = stream
	line.who = who
	line.urgency = urgency
	if urgency == Urgency.CHAT:
		return _chat(line)
	if urgency == Urgency.CALL and _talk > MOST_TALK:
		return false
	if _now == null and _next == null and _silence >= BREATH:
		_start(line)
	elif urgency == Urgency.ALERT and _now and _now.urgency < Urgency.ALERT:
		_next = null
		_start(line)
	elif _next == null or _next.urgency <= urgency:
		_next = line
	else:
		return false
	return true


func is_talking() -> bool:
	return _now != null


## Nobody talks or waits to, so whatever is said now is heard at once.
func is_free() -> bool:
	return _now == null and _next == null and _silence >= BREATH


func is_saying(stream: AudioStream) -> bool:
	return _now != null and _now.stream == stream


## Nobody has anything to say here any more.
func hush() -> void:
	_next = null
	if _now:
		_end()
		_fade_out(_players[0])


func step(delta: float) -> void:
	_clock += delta
	_talk = lerpf(_talk, 1.0 if _now else 0.0, minf(1.0, delta / MEMORY))
	if _now:
		_left -= delta
		if _left <= 0.0:
			_end()
	else:
		_silence += delta
	if _next == null:
		return
	_next.waited += delta
	if _now == null and _silence >= BREATH:
		_start(_next)
		_next = null
	elif _next.waited > TOO_LATE and _next.urgency < Urgency.ALERT:
		_next = null


func _chat(line: Line) -> bool:
	if _now or _next or _silence < CHAT_GAP or _clock - _chats.get(line.who, -SAME_PERSON_GAP) < SAME_PERSON_GAP:
		return false
	_chats[line.who] = _clock
	_start(line)
	return true


func _start(line: Line) -> void:
	if _now:
		_fade_out(_players[0])
	_players.reverse()
	_now = line
	_left = line.stream.get_length()
	_players[0].stream = line.stream
	_players[0].volume_db = 0.0
	_players[0].play()


func _end() -> void:
	_now = null
	_silence = 0.0


func _fade_out(player: AudioStreamPlayer) -> void:
	if player.playing and is_inside_tree():
		create_tween().tween_property(player, "volume_db", SILENT, CUT)
