class_name FarTable
extends FarLine
## A table in Firestore where two phones meet: with a friend who knows its number, or with anybody.
##
## tables/48213 has a and b, the names of the two phones, their letters, and when b sat down. Who is the
## host is drawn by lot: it depends on that moment, which is told by the clock of the server. Whoever could
## choose would always be the host, and the host's phone knows all the tiles.
##
## Whoever waits for anybody has a note in rooms/.../waiting, too. It is renewed all the time, so that
## nobody sits down at a table that was left.

## Somebody has sat down. Everything about the line is known now.
signal seated
## Nobody came. The table is gone.
signal gave_up

enum Trouble { NONE, NO_INTERNET, NO_SUCH_TABLE, TAKEN, OTHER_VERSION }

## Raise it when older games can no longer play with this one.
const VERSION := 1
const LOWEST := 10000
const HIGHEST := 99999
## Another number is tried this often if one is taken.
const TRIES := 5
## Seconds between two looks at the letter of the other one, or at who came.
const LOOK := 1.6
const LOOK_FOR_GUEST := 3.0
## Seconds to wait for somebody.
const FOR_FRIEND := 600.0
const FOR_ANYBODY := 900.0
## The same while the player has something else to do.
const FOR_MEANWHILE := 3600.0
## Seconds between two notes that somebody still waits, and how old the last one may be.
const NOTE := 12.0
const FRESH := 30.0
const FEW := 3
const RETRY := 1.5
const ABOUT_GUEST: PackedStringArray = ["b", "b_name", "sat"]
const ABOUT_HOST: PackedStringArray = ["a", "a_name", "b", "kind", "version"]

## Tests do not want to wait.
static var pace := 1.0

var number := ""

var _desk: Firestore
var _is_mine := false
var _is_seated := false
var _is_open := false
## Something was asked that decides where this phone sits. Nobody can leave before the answer is there.
var _is_moving := false
var _is_leaving := false
var _is_for_anybody := false
var _is_sending := false
var _has_news := false
var _heard := ""
var _last_word := 0
var _opened_at := 0
var _patience := 0.0


func _init(desk: Firestore) -> void:
	_desk = desk
	add_child(desk)


func silence() -> float:
	return (Time.get_ticks_msec() - _last_word) / 1000.0 if _is_seated else 0.0


## Opens a table for a friend and waits until they come. Returns as soon as it has a number.
func open() -> Trouble:
	if not await _open_table():
		return Trouble.NO_INTERNET
	_wait_for_guest(FOR_FRIEND)
	return Trouble.NONE


## Sits down at the table of a friend.
func sit(at: String) -> Trouble:
	_is_moving = true
	var trouble := await _sit(at)
	_is_moving = false
	if trouble == Trouble.NONE:
		_begin()
	return trouble


func _sit(at: String) -> Trouble:
	if not await _desk.sign_in():
		return Trouble.NO_INTERNET
	var there := await _desk.look("tables/" + at, ABOUT_HOST)
	var trouble := _trouble_with(there)
	if trouble != Trouble.NONE:
		return trouble
	var place := {"b": _desk.me, "b_name": me.to_text(), "b_letter": mine.to_text()}
	var sat := await _desk.write([_desk.put("tables/" + at, place, "sat", true)])
	if not sat.is_good():
		# Perhaps it did work, and only the answer was lost.
		var who := await _desk.look("tables/" + at, ABOUT_GUEST)
		if who.code == 0:
			return Trouble.NO_INTERNET
		if not who.is_good() or who.data.get("b") != _desk.me:
			return Trouble.TAKEN
		sat.data = _text(who.data, "sat")
	number = at
	_is_mine = false
	kind = clampi(_text(there.data, "kind").to_int(), 0, 1)
	_meet(there.data, "a", sat.data)
	return Trouble.NONE


## What speaks against sitting down at this table.
func _trouble_with(table: Wire.Answer) -> Trouble:
	match table.code:
		Firestore.NOT_THERE:
			return Trouble.NO_SUCH_TABLE
		Firestore.DENIED:
			return Trouble.TAKEN
	if not table.is_good():
		return Trouble.NO_INTERNET
	if _text(table.data, "version") != str(VERSION):
		return Trouble.OTHER_VERSION
	return Trouble.TAKEN if table.data.get("a") == _desk.me or table.data.has("b") else Trouble.NONE


## Looks for anybody who waits, and waits there too. Returns as soon as that has begun.
func seek() -> Trouble:
	_is_for_anybody = true
	if not await _desk.sign_in():
		return Trouble.NO_INTERNET
	if await _join_somebody("") or _is_leaving or not is_inside_tree():
		return Trouble.NONE
	if not await _open_table():
		return Trouble.NO_INTERNET
	_wait_for_guest(FOR_ANYBODY)
	_wait_for_anybody()
	return Trouble.NONE


## The player does something else meanwhile.
func wait_longer() -> void:
	_patience = FOR_MEANWHILE


## Gives up waiting. A table where somebody sits already goes on, even if they came just now.
func close() -> void:
	while _is_moving:
		await _wait(0.05)
	if not _is_open or _is_seated:
		return
	await _take_away()
	if not _is_seated:
		_is_open = false


func send() -> void:
	_has_news = true
	if _is_sending:
		return
	_is_sending = true
	while _has_news and is_inside_tree():
		_has_news = false
		var answer := await _desk.write([_desk.put("tables/" + number, {_letter(_is_mine): mine.to_text()}, "", true)])
		if answer.is_good():
			_last_word = Time.get_ticks_msec()
		elif answer.code in [Firestore.DENIED, Firestore.NOT_THERE]:
			# The table is gone. Trying again does not bring it back.
			break
		else:
			_has_news = true
			await _wait(RETRY)
	_is_sending = false


## Goes, whatever is going on: a table where nobody sits yet is taken away, and somebody who sits there
## is told.
func leave() -> void:
	_is_leaving = true
	await close()
	if _is_seated:
		stand_up()
		await close_when_told()
	_is_open = false
	queue_free()


## Waits until the last words are out.
func close_when_told() -> void:
	while _is_sending and is_inside_tree() and silence() < Wire.PATIENCE:
		await _wait(0.05)


func _open_table() -> bool:
	_is_moving = true
	var is_there := await _find_number()
	_is_moving = false
	return is_there


func _find_number() -> bool:
	if not await _desk.sign_in():
		return false
	var wanted := ""
	for i in TRIES:
		if wanted.is_empty():
			wanted = str(randi_range(LOWEST, HIGHEST))
		var fields := {"a": _desk.me, "a_name": me.to_text(), "a_letter": mine.to_text(), "kind": kind, "version": VERSION}
		var answer := await _desk.write([_desk.put("tables/" + wanted, fields, "made", false)])
		if answer.is_good():
			number = wanted
			_is_mine = true
			_is_open = true
			return true
		if answer.code == 0:
			return false
		# Somebody has this number. If it is an old table nobody needs, it goes now.
		var is_free := (await _desk.write([_desk.remove("tables/" + wanted)])).is_good()
		if not is_free:
			wanted = ""
	return false


func _wait_for_guest(patience: float) -> void:
	_opened_at = Time.get_ticks_msec()
	_patience = patience
	while _is_open and not _is_seated:
		await _wait(LOOK_FOR_GUEST)
		if _is_open and not _is_seated and not _is_moving:
			await _look_for_guest()
		if seconds_left() <= 0.0 and not _is_seated:
			await close()
			if not _is_seated:
				gave_up.emit()


## How long somebody will still be waited for.
func seconds_left() -> float:
	return _patience - (Time.get_ticks_msec() - _opened_at) / 1000.0


func _look_for_guest() -> void:
	var answer := await _desk.look("tables/" + number, ABOUT_GUEST)
	if _is_seated or not _is_open:
		return
	if answer.is_good() and answer.data.has("b"):
		_meet(answer.data, "b", _text(answer.data, "sat"))
		_begin()
	elif answer.code == Firestore.NOT_THERE and _is_for_anybody and not _is_moving:
		# It was taken away to join somebody else, but that came to nothing.
		await _open_table()


## Tells everybody that this table waits, and looks who else does.
func _wait_for_anybody() -> void:
	while _is_open and not _is_seated and not _is_leaving:
		await _desk.write([_desk.put(_note(), {"table": number}, "at")])
		if _is_open and not _is_seated and not _is_moving:
			await _join_somebody(number)
		await _wait(NOTE)
	if is_inside_tree():
		await _desk.write([_desk.remove(_note())])


## Sits down at a table that waits. If two wait, the one with the higher number comes to the other, or
## they would pass each other on the way.
func _join_somebody(own: String) -> bool:
	var answer := await _desk.newest(_room(), "at", FEW)
	if not answer.is_good() or _is_leaving:
		return false
	var now := seconds_of(answer.data.now)
	for note: Dictionary in answer.data.found:
		var table := _text(note, "table")
		if not table.is_valid_int() or table == own or now - seconds_of(_text(note, "at")) > FRESH or (own and table > own):
			continue
		if own and not await _take_away() or _is_leaving:
			return false
		if await sit(table) == Trouble.NONE:
			return true
		if own and not _is_leaving:
			# Somebody was quicker. Wait again, at a new table.
			await _open_table()
			return false
	return false


## Takes the own table away, and the note that somebody waits there. That is refused if somebody sat
## down just now: then it is them who the player plays with.
func _take_away() -> bool:
	_is_moving = true
	var answer := await _desk.write([_desk.remove("tables/" + number), _desk.remove(_note())])
	if answer.code == Firestore.DENIED:
		await _look_for_guest()
	_is_moving = false
	return answer.is_good()


## [param who] is a or b.
func _meet(table: Dictionary, who: String, sat: String) -> void:
	_is_seated = true
	_is_open = true
	_last_word = Time.get_ticks_msec()
	other = FarName.from_text(table.get(who + "_name"))
	other_id = _text(table, who)
	is_host = is_first_host(sat) == _is_mine


func _begin() -> void:
	seated.emit()
	_listen()


func _listen() -> void:
	var field := _letter(not _is_mine)
	while _is_open and is_inside_tree():
		var answer := await _desk.look("tables/" + number, [field])
		if answer.is_good():
			_last_word = Time.get_ticks_msec()
			var text := _text(answer.data, field)
			if text != _heard:
				_heard = text
				_take(text)
		elif answer.code in [Firestore.DENIED, Firestore.NOT_THERE]:
			# There is no such table anymore, so nobody sits there.
			theirs.left = FarLetter.Left.STOOD_UP
			heard.emit()
			return
		await _wait(LOOK)


## The lot: if the one who opened the table is the host. Nobody can choose the millisecond.
static func is_first_host(sat: String) -> bool:
	return int((sat.get_slice(".", 1).trim_suffix("Z") if "." in sat else "").rpad(3, "0").left(3)) % 2 == 0


## Seconds since 1970 of a time like 2027-01-02T10:20:30.123456Z.
static func seconds_of(time: String) -> float:
	return Time.get_unix_time_from_datetime_string(time.get_slice(".", 0).trim_suffix("Z")) if time else 0.0


## Whatever stands there. Others have written it.
static func _text(document: Dictionary, field: String) -> String:
	return str(document.get(field, ""))


static func _letter(is_first: bool) -> String:
	return "a_letter" if is_first else "b_letter"


func _room() -> String:
	return "rooms/%d-%d/waiting" % [VERSION, kind]


func _note() -> String:
	return "%s/%s" % [_room(), _desk.me]


func _wait(seconds: float) -> void:
	await create_tween().tween_interval(seconds * pace).finished
