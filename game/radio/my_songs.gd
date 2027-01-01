class_name MySongs
extends RefCounted
## The songs the player brings along from their own device. The game keeps a copy of each, so they
## can still be heard when the file is moved.

const MOST := 30
const LARGEST := 25 << 20
const LONGEST_NAME := 48
const KINDS: PackedStringArray = ["mp3", "ogg", "wav"]
## What the device's own window for files shows.
const FILTERS: PackedStringArray = ["*.mp3,*.ogg,*.wav;;audio/mpeg,audio/ogg,audio/wav,audio/x-wav"]
const PART := 1 << 20

## Tests have one of their own.
static var folder := "user://songs"


## Paths of all songs, by name.
static func paths() -> Array[String]:
	var found: Array[String] = []
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() in KINDS:
				found.append(folder.path_join(file))
	found.sort_custom(func(one: String, other: String) -> bool: return title(one).naturalnocasecmp_to(title(other)) < 0)
	return found


static func title(path: String) -> String:
	return path.get_file().get_basename()


## Not every device has a window to pick files.
static func can_pick() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)


## Copies a song into the game. Returns an empty text, or why it does not work, in words for the
## player.
static func add(from: String) -> String:
	if paths().size() >= MOST:
		return "الراديو شايل %d أغنية، وده آخره. شيل واحدة الأول" % MOST
	var file := FileAccess.open(from, FileAccess.READ)
	if file == null:
		return "مش عارفين نفتح الملف ده"
	var bytes: PackedByteArray = []
	while not file.eof_reached() and bytes.size() <= LARGEST:
		var part := file.get_buffer(PART)
		if part.is_empty():
			break
		bytes.append_array(part)
	if bytes.size() > LARGEST:
		return "الأغنية دي كبيرة أوي على الراديو"
	var kind := kind_of(bytes)
	if kind.is_empty() or read(bytes, kind) == null:
		return "ده مش ملف أغنية نعرف نشغّله. ينفع mp3 أو ogg أو wav"
	return _keep(bytes, _free_name(_name_for(from, bytes), kind))


static func remove(path: String) -> void:
	if path.begins_with(folder):
		DirAccess.remove_absolute(path)


## Looks at what is in the file, because its name may say something else. Empty if it is no song.
static func kind_of(bytes: PackedByteArray) -> String:
	match bytes.slice(0, 4).get_string_from_ascii():
		"OggS":
			return "ogg"
		"RIFF":
			return "wav"
	var is_mp3 := Id3.is_tagged(bytes) or (bytes.size() > 2 and bytes[0] == 0xFF and (bytes[1] & 0xE0) == 0xE0)
	return "mp3" if is_mp3 else ""


## Takes a moment for a long song. It may be done in the background.
static func read(bytes: PackedByteArray, kind: String) -> AudioStream:
	match kind:
		"mp3":
			var song := AudioStreamMP3.load_from_buffer(bytes)
			return song if song and song.get_length() > 0.0 else null
		"ogg":
			return AudioStreamOggVorbis.load_from_buffer(bytes)
		"wav":
			return AudioStreamWAV.load_from_buffer(bytes)
	return null


static func _keep(bytes: PackedByteArray, path: String) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var copy := FileAccess.open(path, FileAccess.WRITE)
	if copy == null or not copy.store_buffer(bytes):
		push_warning("Cannot keep a song: " + error_string(FileAccess.get_open_error()))
		copy = null
		remove(path)
		return "مفيش مكان على الجهاز للأغنية دي"
	return ""


## What the song calls itself, or else what its file is called. On a phone that may be a number.
static func _name_for(from: String, bytes: PackedByteArray) -> String:
	var name := Id3.title(bytes)
	if name.is_empty():
		name = from.uri_decode().get_file().get_slice(":", from.get_slice_count(":") - 1).get_basename()
	name = name.validate_filename().lstrip(". ").left(LONGEST_NAME).strip_edges()
	return name if name and not name.is_valid_int() else "أغنية %d" % (paths().size() + 1)


static func _free_name(name: String, kind: String) -> String:
	var path := folder.path_join("%s.%s" % [name, kind])
	var number := 2
	while FileAccess.file_exists(path):
		path = folder.path_join("%s %d.%s" % [name, number, kind])
		number += 1
	return path
