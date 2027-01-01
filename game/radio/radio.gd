class_name Radio
extends Playlist
## The radio of the café. Until the player chooses something it plays any of the café's tapes, and
## only in the café. What the player chose is heard everywhere but in a story.

## Something else is on, or nothing any more.
signal changed

const SILENT := -60.0
## Decibels for what was not made for this game: stations and the player's songs are louder.
const LOUDNESS: Dictionary[Programme.Kind, float] = {Programme.Kind.TAPE: 0.0, Programme.Kind.STATION: -9.0, Programme.Kind.SONG: -11.0}
const REST_OF_CHOSEN := Vector2(1.5, 3)

var live := LiveRadio.new()

var _all: Array[Programme] = []
var _usual: PackedStringArray = []
var _usual_rest := Vector2.ZERO
var _is_party := false
## The tapes play until the station is there again.
var _is_replaced := false


func _ready() -> void:
	super()
	add_child(live)
	live.bus = bus
	live.changed.connect(_follow_station)
	started.connect(changed.emit)
	Content.changed.connect(refresh)
	refresh()


## Reads again what there is, after songs or packs came or went.
func refresh() -> void:
	_all = Programme.all()
	changed.emit()


func programmes() -> Array[Programme]:
	return _all


## The café opens. [param usual] are the sounds to play if the player wants nothing else.
func open(usual: PackedStringArray, rest: Vector2) -> void:
	_is_party = false
	_usual = usual
	_usual_rest = rest
	# What the player chose goes on.
	if chosen() == null or not (live.state != LiveRadio.State.OFF or playing_now()):
		_tune_in()


## Plays only this until [method end_party], or nothing at all.
func open_party(song: AudioStream, rest: Vector2) -> void:
	_is_party = true
	live.hang_up()
	tune([song] if song else [], rest)


func end_party() -> void:
	if _is_party:
		_is_party = false
		_tune_in()


## What the player chose, or null.
func chosen() -> Programme:
	return _find(Settings.radio_choice)


## Is it heard at home and on the map too?
func is_everywhere() -> bool:
	return Settings.has_radio and not _is_party and chosen() != null


## What is on: the choice of the player, or the tape that happens to play.
func now() -> Programme:
	if not _is_replaced and chosen() and chosen().kind == Programme.Kind.STATION:
		return chosen()
	for programme in _all:
		if programme.source == str(playing_now()):
			return programme
	return chosen()


func choose(id: String) -> void:
	Settings.choose_radio(true, id)
	_tune_in()


## The next programme, or the one before.
func turn(by: int) -> void:
	var at := _all.find(now())
	choose(_all[posmod(at + by, _all.size())].id)


func switch(is_on: bool) -> void:
	Settings.choose_radio(is_on, Settings.radio_choice)
	_tune_in()


## Decibels to add to the volume of the place: what is on, and how far the knob is turned.
func loudness() -> float:
	if _is_party:
		return 0.0
	var programme := now()
	return (LOUDNESS[programme.kind] if programme else 0.0) + maxf(SILENT, linear_to_db(Settings.radio_volume / Settings.RADIO_VOLUME))


## A station that nobody can hear must not use up mobile data.
func can_be_heard() -> bool:
	return Settings.is_on("music") and Settings.radio_volume > 0.0


## In words for the player.
func status() -> String:
	if not Settings.has_radio:
		return "مقفول"
	match live.state:
		LiveRadio.State.CALLING:
			return "بندوّر على المحطة…"
		LiveRadio.State.PLAYING:
			return "لايف دلوقتي"
		LiveRadio.State.LOST:
			return "المحطة مش بترد، خد شريط لحد ما ترجع"
	return "شغّال"


func _tune_in() -> void:
	_is_replaced = false
	var programme := chosen()
	if _is_party:
		return
	if not Settings.has_radio or programme == null:
		live.hang_up()
		tune(_usual if Settings.has_radio else PackedStringArray(), _usual_rest)
	elif programme.kind == Programme.Kind.STATION:
		tune([], REST_OF_CHOSEN)
		live.tune(programme.source)
	else:
		live.hang_up()
		var songs := _all.filter(func(other: Programme) -> bool: return other.kind == programme.kind)
		tune(songs.map(func(other: Programme) -> String: return other.source), REST_OF_CHOSEN, songs.find(programme))
	changed.emit()


func _follow_station() -> void:
	if live.state == LiveRadio.State.LOST and not _is_replaced:
		_is_replaced = true
		tune(_usual, _usual_rest)
	elif live.state == LiveRadio.State.PLAYING and _is_replaced:
		_is_replaced = false
		tune([], REST_OF_CHOSEN)
	changed.emit()


func _find(id: String) -> Programme:
	for programme in _all:
		if programme.id == id:
			return programme
	return null
