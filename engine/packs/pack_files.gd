class_name PackFiles
extends RefCounted
## Reads the files of one pack, whether it is a folder in the game or a downloaded zip.
##
## A pack holds data, pictures and sounds. Nothing in it is ever run as code.

const PICTURE_TYPES: PackedStringArray = ["webp", "png"]
## The most a pack may unpack to, all files together. Real packs stay far below.
const MOST_BYTES := 128 << 20
## The longest side of any picture. [PackChecker] is stricter with small ones.
const MOST_PIXELS := 2048

var _folder := ""
var _zip: ZIPReader


## Opens a folder or a zip. Returns null if there is no such pack.
static func open(path: String) -> PackFiles:
	var files := PackFiles.new()
	if path.ends_with(".zip"):
		files._zip = ZIPReader.new()
		if not ZipSize.is_within(path, MOST_BYTES):
			return null
		return files if files._zip.open(path) == OK else null
	files._folder = path
	return files if files.has("pack.json") else null


func has(file: String) -> bool:
	if _zip:
		return _zip.file_exists(file)
	# Pictures and sounds of the game itself are only there in their imported form.
	return FileAccess.file_exists(_at(file)) or (_is_in_game() and ResourceLoader.exists(_at(file)))


func read(file: String) -> PackedByteArray:
	return _zip.read_file(file) if _zip else FileAccess.get_file_as_bytes(_at(file))


## Returns the parsed file, or null if it is missing or is not JSON.
func read_json(file: String) -> Variant:
	return parse(read(file)) if has(file) else null


## Turns bytes into data, or null if they are not JSON. Unlike JSON.parse_string it stays quiet.
static func parse(bytes: PackedByteArray) -> Variant:
	var parser := JSON.new()
	return parser.data if parser.parse(bytes.get_string_from_utf8()) == OK else null


## Finds a picture by its path without the ending: "art/places/alex_day".
func picture(name: String) -> Texture2D:
	for type in PICTURE_TYPES:
		var file := "%s.%s" % [name, type]
		if has(file):
			return load(_at(file)) if _is_in_game() else _make_picture(read(file), type)
	return null


func has_picture(name: String) -> bool:
	return Array(PICTURE_TYPES).any(func(type: String) -> bool: return has("%s.%s" % [name, type]))


## The size of a picture, without unpacking it. Zero if there is none that can be used.
func picture_size(name: String) -> Vector2i:
	for type in PICTURE_TYPES:
		var file := "%s.%s" % [name, type]
		if has(file):
			return Vector2i((load(_at(file)) as Texture2D).get_size()) if _is_in_game() else PictureSize.of(read(file), type)
	return Vector2i.ZERO


## Finds an MP3 by its path without the ending: "sound/cairo-01-1".
func sound(name: String) -> AudioStream:
	var file := name + ".mp3"
	if not has(file):
		return null
	return load(_at(file)) if _is_in_game() else AudioStreamMP3.load_from_buffer(read(file))


func _at(file: String) -> String:
	return _folder.path_join(file)


func _is_in_game() -> bool:
	return _folder.begins_with("res://")


func _make_picture(bytes: PackedByteArray, type: String) -> Texture2D:
	var pixels := PictureSize.of(bytes, type)
	if pixels.x < 1 or pixels.y < 1 or maxi(pixels.x, pixels.y) > MOST_PIXELS:
		return null
	var image := Image.new()
	var error := image.load_webp_from_buffer(bytes) if type == "webp" else image.load_png_from_buffer(bytes)
	if error != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
