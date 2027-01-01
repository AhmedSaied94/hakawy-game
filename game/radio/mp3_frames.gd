class_name Mp3Frames
extends RefCounted
## Cuts a live stream of mp3 into pieces that can be decoded one by one, and still sound like one.
##
## A frame of mp3 leans on the ones before it. So every piece begins with some frames that were in
## the last one already, and only its new part is used.

## Frames that are decoded again, and new ones in a piece. Twenty are about half a second.
const OVERLAP := 8
const NEW := 20
## The player of the engine may keep back the last few samples, but what it has is always cut from
## whole blocks. So each piece has one frame more than is used.
const SPARE := 1
const BLOCK := 64
const HEADER := 4
## Thousand bits a second, by the number in the header: the newer kind of mp3, and the older kind
## with half the samples, which slow stations use.
const SPEEDS: PackedInt32Array = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320]
const HALF_SPEEDS: PackedInt32Array = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160]
const RATES: PackedInt32Array = [44100, 48000, 32000]
const SAMPLES := 1152
## Nothing in this much is mp3? Then it is something else.
const MOST_RUBBISH := 64 << 10

## The stream is no mp3 at all.
var is_rubbish := false

var _bytes: PackedByteArray = []
## Where each whole frame starts, and where the next one should.
var _starts: PackedInt32Array = []
var _end := 0
var _rubbish := 0
## Frames at the start that were in a piece already.
var _old := 0
var _rate := 0
var _samples := 0


class Piece:
	var bytes: PackedByteArray
	## Samples a second, how many of them are new, and how many come after those.
	var rate := 0
	var samples := 0
	var spare := 0

	## Takes a moment. Do it in the background.
	func decode() -> PackedVector2Array:
		var sound: PackedVector2Array = []
		var stream := AudioStreamMP3.load_from_buffer(bytes)
		if stream == null:
			return sound
		var playback := stream.instantiate_playback()
		playback.start(0.0)
		# At this pace every sample stays as it is. The speaker fits them to the device.
		var pace := AudioServer.get_mix_rate() / rate
		while playback.is_playing():
			sound.append_array(playback.mix_audio(pace, SAMPLES))
		var end := ceili(float(sound.size()) / BLOCK) * BLOCK - spare
		return sound.slice(maxi(0, end - samples), end)


func add(bytes: PackedByteArray) -> void:
	_bytes.append_array(bytes)
	# A frame counts once the next one begins right behind it.
	while _end + HEADER <= _bytes.size():
		var size := _size_at(_end)
		if size == 0:
			_skip()
			continue
		if _end + size + HEADER > _bytes.size():
			return
		if _size_at(_end + size) == 0:
			_skip()
			continue
		_learn(_end)
		_starts.append(_end)
		_end += size
		_rubbish = 0


## The next piece, or null until enough has come in.
func take() -> Piece:
	var last := _old + NEW
	if _starts.size() < last + SPARE:
		return null
	var end := _starts[last + SPARE] if last + SPARE < _starts.size() else _end
	var piece := Piece.new()
	piece.bytes = _bytes.slice(_starts[0], end)
	piece.rate = _rate
	piece.samples = NEW * _samples
	piece.spare = SPARE * _samples
	_forget(last - OVERLAP)
	return piece


## Seconds of sound that are here and not taken yet.
func waiting() -> float:
	return float(_starts.size() - _old) * _samples / _rate if _rate else 0.0


func _forget(frames: int) -> void:
	var gone := _starts[frames]
	_bytes = _bytes.slice(gone)
	var kept: PackedInt32Array = []
	for start in _starts.slice(frames):
		kept.append(start - gone)
	_starts = kept
	_end -= gone
	_old = OVERLAP


func _skip() -> void:
	_end += 1
	_rubbish += 1
	is_rubbish = is_rubbish or _rubbish > MOST_RUBBISH


func _learn(at: int) -> void:
	_samples = SAMPLES if _is_new_kind(at) else SAMPLES / 2
	_rate = _rate_at(at)


## The length of the frame that starts here, or 0 if none does.
func _size_at(at: int) -> int:
	# Eleven bits that are all set, and then the third layer of mpeg.
	if _bytes[at] != 0xFF or (_bytes[at + 1] & 0xE0) != 0xE0 or (_bytes[at + 1] >> 1 & 3) != 1 or (_bytes[at + 1] >> 3 & 3) == 1:
		return 0
	var speed := _bytes[at + 2] >> 4
	if speed == 0 or speed == 15 or (_bytes[at + 2] >> 2 & 3) == 3:
		return 0
	var is_new := _is_new_kind(at)
	var bits := (SPEEDS[speed] if is_new else HALF_SPEEDS[speed]) * 1000
	return (144 if is_new else 72) * bits / _rate_at(at) + (_bytes[at + 2] >> 1 & 1)


func _is_new_kind(at: int) -> bool:
	return (_bytes[at + 1] >> 3 & 3) == 3


func _rate_at(at: int) -> int:
	var rate := RATES[_bytes[at + 2] >> 2 & 3]
	match _bytes[at + 1] >> 3 & 3:
		3:
			return rate
		2:
			return rate / 2
	return rate / 4
