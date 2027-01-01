class_name Playlist
extends AudioStreamPlayer
## Plays songs one after the other, with some silence between them.

## A song begins: see [method playing_now].
signal started

## Names of sounds, paths, or the songs themselves.
var _songs: Array = []
var _rest := Vector2.ZERO
## The song that plays, or the first one while none has begun yet.
var _at := 0
var _has_begun := false
var _left := 0.0
## A long song of the player is read in the background.
var _task := -1
var _read_song: Array = []


func _ready() -> void:
	finished.connect(_wait)


func _process(delta: float) -> void:
	if _task >= 0:
		_take_read()
	if playing or stream_paused or _songs.is_empty() or _task >= 0:
		return
	_left -= delta
	if _left <= 0.0:
		if _has_begun:
			_at = (_at + 1) % _songs.size()
		_has_begun = true
		_begin(_songs[_at])


func _exit_tree() -> void:
	_stop_reading()


## Starts with any of [param songs], or with number [param first]. It stays silent without one.
## [param rest] is the shortest and longest silence after one.
func tune(songs: Array, rest: Vector2, first := -1) -> void:
	stop()
	_stop_reading()
	_songs = songs
	_rest = rest
	_at = first if first >= 0 else randi() % maxi(1, songs.size())
	_has_begun = false
	_left = 0.0


## The song that plays, was the last one or will be the first one, as it was given to [method tune].
func playing_now() -> Variant:
	return _songs[_at] if _at < _songs.size() else null


func _begin(song: Variant) -> void:
	if song is String and song.begins_with(MySongs.folder):
		_read_song = []
		var holder := _read_song
		_task = WorkerThreadPool.add_task(func() -> void:
			holder.append(MySongs.read(FileAccess.get_file_as_bytes(song), song.get_extension())))
		return
	if song is String:
		song = load(song if song.begins_with("res://") else Sounds.FOLDER % song)
	_start(song)


func _take_read() -> void:
	if not WorkerThreadPool.is_task_completed(_task):
		return
	_stop_reading()
	if _read_song[0]:
		_start(_read_song[0])
	else:
		# The file is gone or broken. Go on without it.
		var broken: Variant = _songs[_at]
		_songs = _songs.filter(func(song: Variant) -> bool: return str(song) != str(broken))
		_at = 0
		_has_begun = false


func _stop_reading() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _start(song: AudioStream) -> void:
	stream = song
	play()
	started.emit()


func _wait() -> void:
	_left = randf_range(_rest.x, _rest.y)
