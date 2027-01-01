class_name Playlist
extends AudioStreamPlayer
## Plays songs one after the other, with some silence between them.

## Names of sounds, paths, or the songs themselves.
var _songs: Array = []
var _rest := Vector2.ZERO
var _at := 0
var _left := 0.0


func _ready() -> void:
	finished.connect(_wait)


func _process(delta: float) -> void:
	if playing or stream_paused or _songs.is_empty():
		return
	_left -= delta
	if _left <= 0.0:
		_at = (_at + 1) % _songs.size()
		stream = _read(_songs[_at])
		play()


## Starts with any of [param songs], or stays silent without one. [param rest] is the shortest and longest silence after one.
func tune(songs: Array, rest: Vector2) -> void:
	stop()
	_songs = songs
	_rest = rest
	_at = randi() % maxi(1, songs.size())
	_left = 0.0


func _read(song: Variant) -> AudioStream:
	if song is not String:
		return song
	return load(song if song.begins_with("res://") else Sounds.FOLDER % song)


func _wait() -> void:
	_left = randf_range(_rest.x, _rest.y)
