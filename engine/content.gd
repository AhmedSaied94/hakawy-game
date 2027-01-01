extends Node
## Everything there is to play, gathered from the packs. Autoloaded as Content.
##
## Packs come from two places: the ones inside the game, and the ones downloaded in the
## background. Each time, the newest version that this engine can play is used.

## New packs were added.
signal changed

const SOURCES_SETTING := "packs/sources"

var all := PackContent.new()
var downloader: PackDownloader

## The packs in use.
var _packs: Dictionary[String, PackInfo] = {}
var _files: Array[PackFiles] = []
var _pictures: Dictionary[String, Texture2D] = {}
var _models: Dictionary[String, PersonModel] = {}
## Bodies being read in the background: name to [task, holder].
var _reading: Dictionary[String, Array] = {}
var _store := PackStore.new()


func _ready() -> void:
	reload()
	downloader = PackDownloader.new(_store)
	downloader.sources = ProjectSettings.get_setting(SOURCES_SETTING, PackedStringArray())
	add_child(downloader)
	# Tests and tools run the tree with a script of their own. They play with what is here.
	if get_tree().get_script() == null:
		downloader.check()


## Puts newly downloaded packs to use. Call it between shifts, not during one.
func reload() -> void:
	var packs := _store.packs()
	while not _load(PackPicker.pick(packs, EngineInfo.LEVEL), packs):
		pass
	_store.remove_older_than(_packs)
	changed.emit()


## Is a pack here that is not in use yet?
func has_news() -> bool:
	var picked := PackPicker.pick(_store.packs(), EngineInfo.LEVEL)
	return picked.keys().any(func(id: String) -> bool:
		return not _packs.has(id) or _packs[id].version != picked[id].version)


func night(id: String) -> Dictionary:
	return all.nights.get(id, {})


func person_name(key: String) -> String:
	return all.people.get(key, {}).get("name", "")


func drink_name(key: String) -> String:
	return all.drinks.get(key, {}).get("name", "")


func person_picture(key: String) -> Texture2D:
	return _picture("art/people/" + key)


## Starts reading the bodies of people who are about to come in, without stopping the game.
## [param is_close] reads their fine bodies too.
func prepare_people(names: PackedStringArray, is_close := false) -> void:
	for key in names:
		var known: PersonModel = _models.get(key)
		if _reading.has(key) or (_models.has(key) and (known == null or not is_close or known.is_read_closely())):
			continue
		var bytes := PackedByteArray() if known else _body(key)
		var holder := []
		var task := WorkerThreadPool.add_task(func() -> void:
			var model := known if known else PersonModel.from_bytes(bytes)
			if model and is_close:
				model.read_closely()
			holder.append(model))
		_reading[key] = [task, holder]


## Can this person appear at once, without a pause to read their body?
func is_person_ready(key: String) -> bool:
	if _reading.has(key):
		return WorkerThreadPool.is_task_completed(_reading[key][0])
	return _models.get(key) != null


## The body of a person, or null if the pack that brought them has none.
func person_model(key: String) -> PersonModel:
	if _reading.has(key):
		_finish_reading(key)
	if not _models.has(key):
		_models[key] = PersonModel.from_bytes(_body(key))
	return _models[key]


## Downloads that leave the game with nothing to play are worth nothing.
func _drop_downloads(packs: Array[PackInfo]) -> bool:
	var downloads := packs.filter(func(pack: PackInfo) -> bool: return not pack.path.begins_with(PackStore.BUILT_IN))
	for pack: PackInfo in downloads:
		packs.erase(pack)
		_store.refuse(pack, EngineInfo.LEVEL)
	return not downloads.is_empty()


func _finish_reading(key: String) -> void:
	WorkerThreadPool.wait_for_task_completion(_reading[key][0])
	_models[key] = _reading[key][1][0]
	_reading.erase(key)


func _body(key: String) -> PackedByteArray:
	var file := "art/people/%s.person" % key
	for files in _files:
		if files.has(file):
			return files.read(file)
	return PackedByteArray()


## Something to eat or drink looks like itself.
func upgrade_picture(key: String) -> Texture2D:
	var drink: String = all.upgrades[key].get("adds", "")
	return CafeArt.drink_icon(drink) if drink else _picture("art/upgrades/" + key)


func place_picture(place: String, time: String) -> Texture2D:
	return _picture("art/places/%s_%s" % [place, time])


## The recording of one line of a night's story, or null if nobody recorded it.
func voice(night_id: String, line: int) -> AudioStream:
	for files in _files:
		var sound := files.sound("sound/%s-%d" % [night_id, line + 1])
		if sound:
			return sound
	return null


## Loads the picked packs. If one does not work it is dropped from [param packs] and the
## answer is false: pick again without it.
func _load(picked: Dictionary[String, PackInfo], packs: Array[PackInfo]) -> bool:
	var content := PackContent.new()
	var opened: Array[PackFiles] = []
	for pack in PackPicker.in_order(picked):
		var files := PackFiles.open(pack.path)
		var problems: PackedStringArray = PackChecker.check(files, content).problems if files else PackedStringArray(["cannot be opened"])
		if problems:
			push_error("Pack %s does not work: %s" % [pack.path, "; ".join(problems)])
			packs.erase(pack)
			if not pack.path.begins_with(PackStore.BUILT_IN):
				_store.refuse(pack, EngineInfo.LEVEL)
			return false
		content.add(files)
		opened.append(files)
	if content.nights.is_empty() and _drop_downloads(packs):
		return false
	all = content
	_files = opened
	_packs = picked
	_pictures.clear()
	_forget_people()
	CafeArt.added_drinks.clear()
	for key in content.drinks:
		if not CafeArt.DRINKS.has(key):
			CafeArt.added_drinks[key] = _picture("art/drinks/" + key)
	return true


func _forget_people() -> void:
	for key: String in _reading.keys():
		_finish_reading(key)
	_models.clear()


func _exit_tree() -> void:
	_forget_people()


func _picture(name: String) -> Texture2D:
	if not _pictures.has(name):
		_pictures[name] = null
		for files in _files:
			var found := files.picture(name)
			if found:
				_pictures[name] = found
				break
	return _pictures[name]
