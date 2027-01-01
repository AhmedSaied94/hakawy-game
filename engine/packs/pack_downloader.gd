class_name PackDownloader
extends Node
## Fetches new packs in the background, one at a time, whenever there is internet.
##
## A source is a web folder with packs.json and the zip files beside it: a GitHub release,
## Firebase Hosting, or any other. If the first source fails the next one is tried.

## How much of a pack is here, from 0 to 1.
signal progressed(pack: PackInfo, ratio: float)
## A new pack is on the device and ready to use.
signal arrived(pack: PackInfo)
## The online list was read. [member newer_needs_update] is up to date.
signal list_read
## Nothing more to do for now. [param is_complete] is false if something failed.
signal rested(is_complete: bool)
## Either the server's answer, or what [method _give_up] says in its place.
signal _answered(response: Array)

const LIST_FILE := "packs.json"
const LIST_LIMIT := 1024 * 1024
const LIST_TIMEOUT := 20.0
## Bytes read in one frame at most.
const PART_SIZE := 128 << 10
## Seconds to wait after a failure. Every failure in a row waits for the next one.
const RETRY_WAITS: Array[float] = [15.0, 60.0, 300.0, 900.0]
## A file that is wrong this often is left alone until the game starts again. It costs the
## player's mobile data every time.
const MOST_MISFITS := 3
## Seconds between two looks at the list when all is well.
const REST := 6.0 * 3600.0

var sources: PackedStringArray = []
var engine_level := EngineInfo.LEVEL
var retry_waits := RETRY_WAITS
## Seconds without a single new byte after which a request is given up. A phone that changes
## from wifi to mobile data leaves the old connection silent for ever.
var stall_limit := 30.0
## The pack that is being downloaded, or null.
var current: PackInfo
## Packs that this copy of the game cannot play in any version. Updating the game brings them.
var newer_needs_update: Array[PackInfo] = []

var _store: PackStore
var _http := HTTPRequest.new()
var _timer := Timer.new()
var _is_busy := false
var _failures := 0
## File name to how often it arrived and was not what the list promised.
var _misfits: Dictionary[String, int] = {}
var _is_waiting := false
var _last_bytes := 0
var _last_news := 0


func _init(store: PackStore) -> void:
	_store = store
	_timer.one_shot = true
	_timer.timeout.connect(check)
	# Not in a thread of its own: giving up on a silent server would wait for that thread,
	# and so freeze the game. A part per frame is quick enough.
	_http.use_threads = false
	_http.download_chunk_size = PART_SIZE
	_http.accept_gzip = false
	_http.request_completed.connect(func(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
		_answered.emit([result, code, headers, body]))


func _ready() -> void:
	add_child(_http)
	add_child(_timer)


func _process(_delta: float) -> void:
	if _is_waiting:
		_watch_for_stalls()
	if current and current.size > 0:
		progressed.emit(current, clampf(float(_http.get_downloaded_bytes()) / current.size, 0.0, 1.0))


func _notification(what: int) -> void:
	# The player came back to the game: the internet may be back too.
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		check()


## Looks for new packs now and downloads what is missing. Safe to call at any time.
func check() -> void:
	if _is_busy or sources.is_empty():
		return
	_is_busy = true
	_timer.stop()
	var is_complete := false
	for source in sources:
		is_complete = await _update_from(source)
		if is_complete:
			break
	_is_busy = false
	_failures = 0 if is_complete else _failures + 1
	_timer.start(REST if is_complete else retry_waits[mini(_failures, retry_waits.size()) - 1])
	rested.emit(is_complete)


func _update_from(source: String) -> bool:
	if not is_safe(source):
		push_warning("Packs may only come over HTTPS: " + source)
		return false
	var online := await _fetch_list(source.path_join(LIST_FILE))
	if online.is_empty():
		return false
	_find_what_needs_update(online)
	list_read.emit()
	var is_complete := true
	for pack in _missing(online):
		if await _download(pack, source.path_join(pack.file_name())):
			arrived.emit(pack)
		else:
			is_complete = false
	return is_complete


func _fetch_list(url: String) -> Array[PackInfo]:
	_http.download_file = ""
	_http.body_size_limit = LIST_LIMIT
	_http.timeout = LIST_TIMEOUT
	var body := await _request(url)
	# A hotel or airport network may answer with a web page of its own.
	var data: Variant = PackFiles.parse(body)
	var packs: Array[PackInfo] = []
	if data is not Dictionary or data.get("packs") is not Array:
		return packs
	for entry: Variant in data.packs:
		# An entry this game cannot read was written for a later one. Leave it.
		var pack := PackInfo.from_json(entry)
		if pack and pack.sha256.length() == 64:
			packs.append(pack)
	return packs


## The packs worth downloading, in the order of the online list.
func _missing(online: Array[PackInfo]) -> Array[PackInfo]:
	var usable := online.filter(func(pack: PackInfo) -> bool:
		return not _store.is_refused(pack, engine_level) and _misfits.get(pack.file_name(), 0) < MOST_MISFITS)
	usable.append_array(_store.packs())
	var picked := PackPicker.pick(usable, engine_level)
	return online.filter(func(pack: PackInfo) -> bool: return picked.get(pack.id) == pack)


func _find_what_needs_update(online: Array[PackInfo]) -> void:
	var all := online.duplicate()
	all.append_array(_store.packs())
	var picked := PackPicker.pick(all, engine_level)
	var by_id: Dictionary[String, PackInfo] = {}
	for pack in online:
		if not picked.has(pack.id):
			by_id[pack.id] = pack
	newer_needs_update.assign(by_id.values())


func _download(pack: PackInfo, url: String) -> bool:
	var temporary := _store.temporary_path(pack)
	_http.download_file = temporary
	_http.body_size_limit = pack.size
	_http.timeout = 0.0
	current = pack
	await _request(url)
	current = null
	_http.download_file = ""
	if not FileAccess.file_exists(temporary):
		return false
	var problem := _store.install(pack, engine_level)
	if problem:
		_misfits[pack.file_name()] = _misfits.get(pack.file_name(), 0) + 1
		push_warning("Pack %s was turned away: %s" % [pack.file_name(), problem])
	return problem.is_empty()


func _watch_for_stalls() -> void:
	var bytes := _http.get_downloaded_bytes()
	if bytes != _last_bytes:
		_last_bytes = bytes
		_last_news = Time.get_ticks_msec()
	elif Time.get_ticks_msec() - _last_news > stall_limit * 1000.0:
		_give_up()


func _give_up() -> void:
	_http.cancel_request()
	_answered.emit([HTTPRequest.RESULT_TIMEOUT, 0, PackedStringArray(), PackedByteArray()])


## Returns the body, which stays empty when something goes wrong or when it goes to a file.
func _request(url: String) -> PackedByteArray:
	var error := _http.request(url)
	if error != OK:
		return []
	_is_waiting = true
	_last_bytes = 0
	_last_news = Time.get_ticks_msec()
	var response: Array = await _answered
	_is_waiting = false
	var is_good: bool = response[0] == HTTPRequest.RESULT_SUCCESS and response[1] == 200
	if not is_good and _http.download_file and FileAccess.file_exists(_http.download_file):
		DirAccess.remove_absolute(_http.download_file)
	return response[3] if is_good else PackedByteArray()


## HTTPS only. A server on this computer is allowed too, but only in development builds.
static func is_safe(url: String) -> bool:
	return url.begins_with("https://") or (OS.is_debug_build() and url.begins_with("http://127.0.0.1:"))
