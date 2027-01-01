class_name LandChecker
extends PieceChecker
## Checks what the way through Egypt looks like, and the stations of the radio.

const SIGHT_KEYS: PackedStringArray = ["wide", "parts"]
const LAND_KEYS: PackedStringArray = ["ground", "water", "beside", "far"]
const STATION_KEYS: PackedStringArray = ["name", "url"]
const MOST_SIGHTS := 40
## About how many triangles one sight may have. Up to twenty stand along the way of a place.
const MOST_IN_SIGHT := 6000
## How far a sight may reach from its middle, in metres.
const WIDEST := 4.0
const MOST_BESIDE := 8
const MOST_STATIONS := 20
## Nobody in between can change or read what is heard.
const SAFE_ADDRESS := "https://"
const LONGEST_ADDRESS := 300
const LONGEST_NAME := 40

var _sights: Dictionary = {}


func read(own: PackContent, before: PackContent) -> void:
	_knows_names = before != null
	_sights = own.sights.merged(before.sights) if before else own.sights
	if own.sights.size() > MOST_SIGHTS:
		_problem("sights", "at most %d in one pack" % MOST_SIGHTS)
	if own.stations.size() > MOST_STATIONS:
		_problem("stations", "at most %d in one pack" % MOST_STATIONS)
	for key in own.sights:
		_check_sight(own.sights[key], "sight " + key)
	for key in own.lands:
		_check_land(own.lands[key], "land " + key)
	for key in own.stations:
		_check_station(own.stations[key], "station " + key)


func _check_sight(sight: Dictionary, where: String) -> void:
	_known_keys(sight, SIGHT_KEYS, "sight", where)
	_number(sight, "wide", where, 0.1, WIDEST)
	if _check_pieces(sight.get("parts"), where) > MOST_IN_SIGHT:
		_problem(where, "too much for a phone: more than %d triangles" % MOST_IN_SIGHT)


func _check_land(land: Dictionary, where: String) -> void:
	_known_keys(land, LAND_KEYS, "land", where)
	_uses("ground." + str(land.get("ground")), where)
	if land.has("water") and land.water is not bool:
		_problem(where, "water must be true or false")
	_names(land.get("beside"), _sights, where)
	if land.get("beside") is Array and land.beside.size() > MOST_BESIDE:
		_problem(where, "at most %d sights beside the way" % MOST_BESIDE)
	_known(land.get("far"), _sights, where)


func _check_station(station: Dictionary, where: String) -> void:
	_known_keys(station, STATION_KEYS, "station", where)
	_text(station, "name", where)
	_text(station, "url", where)
	if str(station.get("name")).length() > LONGEST_NAME:
		_problem(where, "the name is too long")
	var url := str(station.get("url"))
	if not url.begins_with(SAFE_ADDRESS) or url.length() > LONGEST_ADDRESS:
		_problem(where, "url must start with %s and have at most %d letters" % [SAFE_ADDRESS, LONGEST_ADDRESS])
