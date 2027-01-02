extends Node
## Everything that can be heard. Autoloaded as Sounds. tools/sounds brings the recordings.
##
## The files are already as loud as they should be beside each other. Here they only get quieter:
## in another part of the game, and when somebody talks.

const FOLDER := "res://art/sounds/%s.ogg"
## How loud each part of the game has the theme, the radio, whoever performs in the café, and
## the people in the background, in decibels.
const PLACES: Dictionary[String, Dictionary] = {
	# Before the game asks for anything. Tools and tests start this file too.
	"": {"theme": SILENT, "radio": SILENT, "stage": SILENT, "murmur": SILENT},
	"map": {"theme": 0.0, "radio": SILENT, "stage": SILENT, "murmur": SILENT},
	"street": {"theme": -7.0, "radio": SILENT, "stage": SILENT, "murmur": -12.0},
	# Between two nights the theme stays, behind what is said.
	"card": {"theme": -12.0, "radio": SILENT, "stage": SILENT, "murmur": -8.0},
	"story": {"theme": SILENT, "radio": SILENT, "stage": SILENT, "murmur": -8.0},
	"shift": {"theme": SILENT, "radio": 0.0, "stage": 0.0, "murmur": 0.0},
	# A game in the café after work.
	"table": {"theme": SILENT, "radio": -7.0, "stage": SILENT, "murmur": -7.0},
	"pause": {"theme": SILENT, "radio": -10.0, "stage": -10.0, "murmur": -14.0},
	# In front of the radio itself.
	"radio": {"theme": SILENT, "radio": RADIO_ALONE, "stage": SILENT, "murmur": SILENT},
}
## Where a radio the player turned on is heard instead of the theme, nobody talks over it.
const RADIO_ALONE := 5.0
const SILENT := -60.0
## Decibels in a second, when the place changes.
const FADE := 55.0
## How much quieter everything gets while somebody talks, and how fast it goes and comes back.
const ASIDE: Dictionary[String, float] = {"theme": -9.0, "radio": -9.0, "stage": -8.0, "murmur": -5.0}
const ASIDE_DOWN := 7.0
const ASIDE_UP := 1.6
## A performance starts nearly as loud as it gets. The radio needs a moment to fall silent.
const FIRST_NOTE := -10.0

const THEME: PackedStringArray = ["theme"]
const RADIO: PackedStringArray = ["radio_1", "radio_2", "radio_3", "radio_4"]
const PARTY: PackedStringArray = ["party_1", "party_2"]
## Seconds without music between two songs, at least and at most.
const REST_OF_THEME := Vector2(3, 5)
const REST_OF_RADIO := Vector2(9, 18)
const REST_OF_PARTY := Vector2(1.5, 3)

## Sounds that can be heard at the same time. The oldest stops when one more is needed.
const PLAYERS := 8
## The same sound needs this many seconds before it starts again.
const SAME_SOUND_GAP := 0.07
## Nothing sounds exactly the same twice. Music and voices do.
const PITCH_SPREAD := 0.04

## These belong to the café. Going somewhere else closes it.
const CAFE: PackedStringArray = ["shift", "pause", "radio", "table"]

var speech := Speech.new()
var radio := Radio.new()
## The radio needs electricity.
var has_power := true

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _heard: Dictionary[String, float] = {}
var _clock := 0.0
var _held := AudioStreamPlayer.new()
var _theme := Playlist.new()
var _stage := AudioStreamPlayer.new()
var _is_performing := false
var _murmur := AudioStreamPlayer.new()
var _place := ""
## The volume before talk pushes it aside.
var _levels: Dictionary[String, float] = {"theme": SILENT, "radio": SILENT, "stage": SILENT, "murmur": SILENT}
var _aside := 0.0


func _ready() -> void:
	# The sounds of a pause are heard while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in PLAYERS:
		_players.append(_add(AudioStreamPlayer.new(), &"Sounds"))
	_add(_held, &"Sounds")
	_add(_murmur, &"Sounds")
	_add(_theme, &"Music")
	_add(radio, &"Music")
	_add(_stage, &"Music")
	add_child(speech)
	_stage.finished.connect(_play_again)
	radio.changed.connect(_let_music_in)
	_theme.tune(OwnSongs.instead_of(THEME, "theme"), REST_OF_THEME)
	radio.open(OwnSongs.instead_of(RADIO, "radio"), REST_OF_RADIO)
	_let_music_in()
	get_tree().node_added.connect(_listen_to)


func _process(delta: float) -> void:
	_clock += delta
	var is_talking := speech.is_talking() and not speech.is_held
	_aside = move_toward(_aside, 1.0 if is_talking else 0.0, delta * (ASIDE_DOWN if is_talking else ASIDE_UP))
	for layer: String in _levels:
		if layer == "radio" and not has_power:
			# It does not fade when the fuse blows.
			_levels.radio = SILENT
		else:
			_levels[layer] = move_toward(_levels[layer], _level_here(layer), FADE * delta)
		_set_level(layer)


func play(sound: String, decibels := 0.0) -> void:
	if _clock - _heard.get(sound, -SAME_SOUND_GAP) < SAME_SOUND_GAP:
		return
	_heard[sound] = _clock
	var player := _players[_next]
	_next = (_next + 1) % PLAYERS
	player.stream = load(FOLDER % sound)
	player.volume_db = decibels
	player.pitch_scale = randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD)
	player.play()


## Plays again and again until [method let_go].
func hold(sound: String) -> void:
	var stream: AudioStreamOggVorbis = load(FOLDER % sound).duplicate()
	stream.loop = true
	_held.stream = stream
	_held.volume_db = 0.0
	_held.play()


func let_go() -> void:
	_held.stop()


## Brings everything to what suits this part of the game: see [constant PLACES].
func go_to(place: String) -> void:
	_place = place
	speech.is_held = place in ["pause", "radio"]
	if place not in CAFE:
		speech.hush()
		stop_performing()
		radio.end_party()
		if not radio.is_everywhere():
			radio.stop()
	_let_music_in()


## No new song starts where it would not be heard.
func _let_music_in() -> void:
	_theme.set_process(_level_here("theme") > SILENT)
	radio.set_process(_level_here("radio") > SILENT)


## The volume of a layer in this part of the game.
func _level_here(layer: String) -> float:
	var here := PLACES[_place]
	if layer == _silent_layer():
		return SILENT
	if here.theme > SILENT and radio.is_everywhere() and layer != "murmur":
		return here.theme + RADIO_ALONE if layer == "radio" else SILENT
	return here[layer]


## The night belongs to whoever booked it: their song instead of the radio, or nothing if they
## have none.
func open_party(song: AudioStream) -> void:
	open_cafe(true, true)
	radio.open_party(song, REST_OF_PARTY)


## Somebody plays in the café until [method stop_performing]. The radio waits.
func perform(song: AudioStream) -> void:
	if song == null:
		return
	_stage.stream = song
	_stage.stream_paused = false
	_is_performing = true
	_levels.stage = FIRST_NOTE
	_stage.play()


func stop_performing() -> void:
	_is_performing = false


## Some songs are shorter than a performance.
func _play_again() -> void:
	if _is_performing:
		_stage.play()


## Only the radio or the stage has music, never both.
func _silent_layer() -> String:
	return "radio" if _is_performing else "stage"


## The café opens: what is on the radio, and who talks in the background.
func open_cafe(is_night: bool, is_party: bool) -> void:
	has_power = true
	if is_party:
		radio.open(OwnSongs.instead_of(PARTY, "radio_party"), REST_OF_PARTY)
	else:
		radio.open(OwnSongs.instead_of(RADIO, "radio"), REST_OF_RADIO)
	var crowd: AudioStreamOggVorbis = load(FOLDER % ("murmur_night" if is_night else "murmur_day"))
	crowd.loop = true
	if _murmur.stream != crowd:
		_murmur.stream = crowd
		_murmur.play(randf() * crowd.get_length())


func _set_level(layer: String) -> void:
	var player: AudioStreamPlayer = {"theme": _theme, "radio": radio, "stage": _stage, "murmur": _murmur}[layer]
	player.volume_db = _levels[layer] + ASIDE[layer] * _aside
	# A song waits where it was while nobody can hear it.
	player.stream_paused = _levels[layer] <= SILENT
	if layer == "radio":
		player.volume_db += radio.loudness()
		# A station goes on meanwhile.
		radio.live.volume_db = player.volume_db
		radio.live.is_heard = _levels[layer] > SILENT and radio.can_be_heard()


func _add(player: AudioStreamPlayer, bus: StringName) -> AudioStreamPlayer:
	player.bus = bus
	player.volume_db = SILENT
	add_child(player)
	return player


## Everything that can be pressed can be heard and felt. The drum and the glass to pour have sounds of
## their own, so their scenes say "is_heard" already.
func _listen_to(node: Node) -> void:
	if node is not BaseButton or node.has_meta(&"is_heard"):
		return
	node.set_meta(&"is_heard", true)
	node.pressed.connect(_press.bind("paper" if node is Banknote else "tap"))


func _press(sound: String) -> void:
	play(sound)
	Settings.buzz(Feel.TAP)
