class_name PackStore
extends RefCounted
## The packs on this device: those built into the game and those that were downloaded.

const BUILT_IN := "res://packs"
const REFUSED_FILE := "refused.json"
## Packs that are being tried out right now. A name that is still here at the next start
## stopped the game.
const TRIALS_FILE := "trials.json"
## The player may have closed the game at that very moment, so a pack gets a second try.
const MOST_TRIALS := 2

var _folder: String
var _built_in: String


func _init(folder := "user://packs", built_in := BUILT_IN) -> void:
	_folder = folder
	_built_in = built_in
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	_end_broken_trials()


## Every pack that can be opened, in every version that is here.
func packs() -> Array[PackInfo]:
	var found: Array[PackInfo] = []
	for name in DirAccess.get_directories_at(_built_in):
		_add_pack(found, _built_in.path_join(name))
	for name in DirAccess.get_files_at(_folder):
		if name.ends_with(".zip"):
			_add_pack(found, _folder.path_join(name))
	return found


## Where a download is written while it is on its way.
func temporary_path(pack: PackInfo) -> String:
	return _folder.path_join(pack.file_name() + ".part")


## Takes in a finished download. Returns an empty text, or the reason it was turned away.
## A file that arrived whole but does not work is remembered, so it is not downloaded again
## until the game itself is updated.
func install(pack: PackInfo, engine_level: int) -> String:
	var temporary := temporary_path(pack)
	if FileAccess.get_sha256(temporary) != pack.sha256:
		DirAccess.remove_absolute(temporary)
		return "the file did not arrive whole"
	# The zip reader goes by the ending, so the file gets its real name before it is opened.
	var final := _folder.path_join(pack.file_name())
	var error := DirAccess.rename_absolute(temporary, final)
	if error != OK:
		return "cannot save the file: " + error_string(error)
	_start_trial(pack.file_name())
	var problem := _try_out(pack, final)
	_end_trial(pack.file_name())
	if problem:
		refuse(pack, engine_level)
	else:
		pack.path = final
	return problem


## Deletes a pack that does not work and remembers not to fetch it for this engine level.
func refuse(pack: PackInfo, engine_level: int) -> void:
	_refuse(pack.file_name(), engine_level)


func is_refused(pack: PackInfo, engine_level: int) -> bool:
	return _read(REFUSED_FILE).get(pack.file_name(), 0) == engine_level


func remove(pack: PackInfo) -> void:
	_remove(pack.file_name())


## Deletes downloads that a newer version, now in use, has replaced.
func remove_older_than(in_use: Dictionary[String, PackInfo]) -> void:
	for pack in packs():
		var used: PackInfo = in_use.get(pack.id)
		if used == null or pack.path == used.path or pack.path.begins_with(_built_in):
			continue
		if pack.version <= used.version:
			remove(pack)


func _add_pack(found: Array[PackInfo], path: String) -> void:
	var files := PackFiles.open(path)
	var info := PackInfo.from_json(files.read_json("pack.json")) if files else null
	if info == null:
		push_warning("Not a pack: " + path)
		return
	info.path = path
	found.append(info)


func _try_out(expected: PackInfo, path: String) -> String:
	var files := PackFiles.open(path)
	if files == null:
		return "the file is not a pack"
	var info := PackInfo.from_json(files.read_json("pack.json"))
	if info == null or info.id != expected.id or info.version != expected.version:
		return "the file is a different pack"
	return "; ".join(PackChecker.check(files).problems)


func _refuse(name: String, engine_level: int) -> void:
	_remove(name)
	_write(REFUSED_FILE, _read(REFUSED_FILE).merged({name: engine_level}, true))


func _remove(name: String) -> void:
	var path := _folder.path_join(name)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _start_trial(name: String) -> void:
	var trials := _read(TRIALS_FILE)
	_write(TRIALS_FILE, trials.merged({name: int(trials.get(name, 0)) + 1}, true))


func _end_trial(name: String) -> void:
	var trials := _read(TRIALS_FILE)
	trials.erase(name)
	_write(TRIALS_FILE, trials)


func _end_broken_trials() -> void:
	var trials := _read(TRIALS_FILE)
	for name: String in trials:
		if not name.is_valid_filename():
			continue
		_remove(name)
		if int(trials[name]) >= MOST_TRIALS:
			_refuse(name, EngineInfo.LEVEL)
			_end_trial(name)


func _read(file: String) -> Dictionary:
	var path := _folder.path_join(file)
	var data: Variant = PackFiles.parse(FileAccess.get_file_as_bytes(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}


func _write(name: String, data: Dictionary) -> void:
	var file := FileAccess.open(_folder.path_join(name), FileAccess.WRITE)
	if file == null:
		push_warning("Cannot write %s: %s" % [name, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify(data))
