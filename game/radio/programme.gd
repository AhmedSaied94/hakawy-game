class_name Programme
extends RefCounted
## Something the radio can be tuned to.

enum Kind { TAPE, STATION, SONG }

const NAMES: Dictionary[Kind, String] = {Kind.TAPE: "tape", Kind.STATION: "station", Kind.SONG: "song"}
## The tapes of the café, as the sounds are called.
const TAPES: Dictionary[String, String] = {"radio_1": "قعدة طرب", "radio_2": "تقسيم عود",
	"radio_3": "ليلة على البحر", "radio_4": "بلدي يا واد"}
## Where the needle stands: the stations share the first part, then come the tapes, then the songs.
const PARTS: Dictionary[Kind, Vector2] = {Kind.STATION: Vector2(0.05, 0.72), Kind.TAPE: Vector2(0.81, 0.87), Kind.SONG: Vector2(0.94, 0.99)}

## Stays the same for the same programme, so that the settings can remember it.
var id := ""
var title := ""
var kind := Kind.TAPE
## The name of a sound, a path, or an address.
var source := ""
## From 0 to 1.
var on_dial := 0.0


static func make(of_kind: Kind, name: String, titled: String, from: String) -> Programme:
	var programme := Programme.new()
	programme.kind = of_kind
	programme.id = "%s/%s" % [NAMES[of_kind], name]
	programme.title = titled
	programme.source = from
	return programme


## Everything there is, in the order of the radio's buttons.
static func all() -> Array[Programme]:
	var found := tapes()
	var stations: Array[Programme] = []
	for key in Content.all.stations:
		stations.append(make(Kind.STATION, key, Content.all.stations[key].name, Content.all.stations[key].url))
	var songs: Array[Programme] = []
	for path in MySongs.paths():
		songs.append(make(Kind.SONG, path.get_file(), MySongs.title(path), path))
	for group: Array[Programme] in [found, stations, songs]:
		_spread(group)
	return found + stations + songs


static func tapes() -> Array[Programme]:
	var found: Array[Programme] = []
	for path in OwnSongs.instead_of([], "radio"):
		var name := path.get_file().get_basename()
		found.append(make(Kind.TAPE, name, OwnSongs.title(name, "شريط %d" % (found.size() + 1)), path))
	for name in TAPES:
		found.append(make(Kind.TAPE, name, TAPES[name], name))
	return found


## The middle of the part of the dial where these are.
static func middle(of_kind: Kind) -> float:
	return (PARTS[of_kind].x + PARTS[of_kind].y) / 2.0


static func _spread(group: Array[Programme]) -> void:
	for i in group.size():
		var part := PARTS[group[i].kind]
		group[i].on_dial = lerpf(part.x, part.y, float(i) / maxi(1, group.size() - 1))
