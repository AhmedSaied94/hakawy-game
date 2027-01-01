extends SceneTree
## Checks the packs in a folder and makes the files to publish:
##   godot --headless --path . --script tools/build_packs.gd -- <folder with packs> <output folder>
##
## The output is one zip for each pack and packs.json, the list the game reads. A version
## that was built before is never built again: raise "version" in pack.json to change a pack.

const LIST := "packs.json"
## Pictures, sounds and the bodies of people.
const KEEP_AS_IS: PackedStringArray = ["webp", "png", "mp3", "person"]

var _source := ""
var _output := ""
var _problems: PackedStringArray = []


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		printerr("Give the folder with the packs and the output folder.")
		quit(1)
		return
	_source = args[0]
	_output = args[1]
	DirAccess.make_dir_recursive_absolute(_output)
	_build()
	for problem in _problems:
		printerr("  ", problem)
	quit(1 if _problems else 0)


func _build() -> void:
	var list := _read_list()
	var content := PackContent.new()
	var built_in := PackStore.new("user://build_packs")
	var sources: Array[PackInfo] = built_in.packs()
	for name in DirAccess.get_directories_at(_source):
		var info := _read_info(_source.path_join(name))
		if info:
			sources.append(info)
	var picked := PackPicker.pick(sources, EngineInfo.LEVEL)
	for info in sources:
		if picked.get(info.id) != info:
			_problems.append("%s: a pack it needs is missing or too old" % info.id)
	for info in PackPicker.in_order(picked):
		_build_pack(info, content, list)
	if _problems.is_empty():
		_write_list(list, content)


func _read_info(folder: String) -> PackInfo:
	var files := PackFiles.open(folder)
	var info := PackInfo.from_json(files.read_json("pack.json")) if files else null
	if info == null or info.id != folder.get_file():
		_problems.append(folder + ": pack.json is missing or wrong, or the id is not the folder's name")
		return null
	info.path = folder
	return info


func _build_pack(info: PackInfo, content: PackContent, list: Array[PackInfo]) -> void:
	var files := PackFiles.open(info.path)
	var checker := PackChecker.check(files, content)
	for problem in checker.problems:
		_problems.append("%s: %s" % [info.id, problem])
	if checker.problems:
		return
	var is_fine := _check_bodies(info, files)
	content.add(files)
	if not is_fine or info.path.begins_with(PackStore.BUILT_IN):
		return
	info.engine = maxi(info.engine, checker.level)
	var contents := _contents(info)
	info.content = _fingerprint(contents)
	# A published version must never change: players who have it would not get the change.
	for published in list:
		if published.id == info.id and published.version == info.version:
			if published.content != info.content:
				_problems.append("%s: the content changed but the version did not. Raise it in pack.json" % info.id)
			return
	var path := _output.path_join(info.file_name())
	_zip(contents, path)
	info.size = FileAccess.get_file_as_bytes(path).size()
	info.sha256 = FileAccess.get_sha256(path)
	list.append(info)
	print("new  %s  %d KB  engine %d" % [info.file_name(), info.size / 1024, info.engine])


## The game only sees that a body is there until its owner walks in. Here it is read in full.
## A body that belongs to nobody would hide the one with the same name in another pack.
func _check_bodies(info: PackInfo, files: PackFiles) -> bool:
	var problems_before := _problems.size()
	var people: Variant = files.read_json("people.json")
	var keys: Array = people.keys() if people is Dictionary else []
	var folder := info.path.path_join("art/people")
	# Not every pack brings people.
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if file.get_extension() == "person" and file.get_basename() not in keys:
			_problems.append("%s: %s belongs to nobody in people.json" % [info.id, file])
	for key: String in keys:
		var model := PersonModel.from_bytes(files.read("art/people/%s.person" % key))
		if model == null or not model.is_whole():
			_problems.append("%s: the body of %s is damaged" % [info.id, key])
	return _problems.size() == problems_before


## File name to bytes. The engine level found by the checker goes into pack.json.
func _contents(info: PackInfo) -> Dictionary[String, PackedByteArray]:
	var contents: Dictionary[String, PackedByteArray] = {}
	var files := _files_in(info.path)
	files.sort()
	for file in files:
		contents[file] = FileAccess.get_file_as_bytes(info.path.path_join(file))
	contents["pack.json"] = JSON.stringify(info.to_json()).to_utf8_buffer()
	return contents


func _fingerprint(contents: Dictionary[String, PackedByteArray]) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	for file in contents:
		hashing.update(("%s %d\n" % [file, contents[file].size()]).to_utf8_buffer())
		hashing.update(contents[file])
	return hashing.finish().hex_encode()


func _zip(contents: Dictionary[String, PackedByteArray], path: String) -> void:
	var zip := ZIPPacker.new()
	zip.open(path)
	for file in contents:
		zip.start_file(file)
		zip.write_file(contents[file])
		zip.close_file()
	zip.close()


## Data and what [constant KEEP_AS_IS] lists. Nothing else belongs in a pack.
func _files_in(folder: String, below := "") -> PackedStringArray:
	var found: PackedStringArray = []
	var here := folder.path_join(below)
	for file in DirAccess.get_files_at(here):
		if file.get_extension() == "json" or file.get_extension() in KEEP_AS_IS:
			found.append(below.path_join(file))
		else:
			_problems.append("%s: %s does not belong in a pack" % [folder.get_file(), file])
	for name in DirAccess.get_directories_at(here):
		found.append_array(_files_in(folder, below.path_join(name)))
	return found


func _read_list() -> Array[PackInfo]:
	var list: Array[PackInfo] = []
	var path := _output.path_join(LIST)
	if FileAccess.file_exists(path):
		for entry: Variant in JSON.parse_string(FileAccess.get_file_as_string(path)).packs:
			list.append(PackInfo.from_json(entry))
	return list


## In the order the places are played, because the game downloads from the top.
func _write_list(list: Array[PackInfo], content: PackContent) -> void:
	var order := content.places_in_order()
	list.sort_custom(func(a: PackInfo, b: PackInfo) -> bool:
		var first := order.find(a.id) if a.id in order else order.size()
		var second := order.find(b.id) if b.id in order else order.size()
		return first < second or (first == second and [a.id, a.version] < [b.id, b.version]))
	var file := FileAccess.open(_output.path_join(LIST), FileAccess.WRITE)
	file.store_string(JSON.stringify({"packs": list.map(func(info: PackInfo) -> Dictionary: return info.to_json())}, "\t"))
	print("%d packs in %s" % [list.size(), LIST])
