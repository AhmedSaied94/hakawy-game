class_name OwnSongs
extends RefCounted
## Songs that are only in the copy of whoever owns them, in the folder "private" that is not part
## of the public game. tools/sounds/take_private.py fills it. Everything works without them.

const FOLDER := "res://private/"
const KIND := ".ogg"
const NAMES := FOLDER + "names.json"


## One song by its name, such as "parties/birthday-song", or null.
static func find(name: String) -> AudioStream:
	var path := FOLDER + name + KIND
	return load(path) if ResourceLoader.exists(path) else null


## Any recording from a folder, or null.
static func any(folder: String) -> AudioStream:
	var paths := _paths_in(folder)
	return load(paths[randi() % paths.size()]) if paths else null


## The songs of a folder, or the one song of that name, for a [Playlist]. Otherwise
## [param usual], which everybody has.
static func instead_of(usual: PackedStringArray, name: String) -> PackedStringArray:
	if ResourceLoader.exists(FOLDER + name + KIND):
		return [FOLDER + name + KIND]
	var paths := _paths_in(name)
	return paths if paths else usual


## What the owner calls a song, in a file "names.json" beside them, or [param otherwise].
static func title(name: String, otherwise: String) -> String:
	if not FileAccess.file_exists(NAMES):
		return otherwise
	var names: Variant = JSON.parse_string(FileAccess.get_file_as_string(NAMES))
	return str(names[name]) if names is Dictionary and names.has(name) else otherwise


static func _paths_in(folder: String) -> PackedStringArray:
	var paths: PackedStringArray = []
	# Without the folder there is nothing to list, and that is not an error.
	if DirAccess.dir_exists_absolute(FOLDER + folder):
		for file in ResourceLoader.list_directory(FOLDER + folder):
			if file.ends_with(KIND):
				paths.append(FOLDER.path_join(folder).path_join(file))
	return paths
