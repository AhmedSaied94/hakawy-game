class_name Id3
## Reads the title out of the note that many mp3 files begin with.

const HEADER := 10
## More than any title needs. Pictures come later and are skipped.
const MOST_FRAMES := 60
const LONGEST := 400


static func is_tagged(bytes: PackedByteArray) -> bool:
	return bytes.size() > HEADER and bytes.slice(0, 3).get_string_from_ascii() == "ID3"


## Empty if there is none, or if it is written in a way that cannot be told for sure.
static func title(bytes: PackedByteArray) -> String:
	if not is_tagged(bytes):
		return ""
	var version := bytes[3]
	# The second version has shorter names and sizes.
	var is_short := version == 2
	var head := 6 if is_short else 10
	var end := mini(bytes.size(), HEADER + _number(bytes, 6, 4, 7))
	var at := HEADER
	for i in MOST_FRAMES:
		if at + head > end:
			return ""
		var name := bytes.slice(at, at + (3 if is_short else 4)).get_string_from_ascii()
		var size := _number(bytes, at + 3, 3, 8) if is_short else _number(bytes, at + 4, 4, 7 if version == 4 else 8)
		at += head
		if size <= 0 or at + size > end:
			return ""
		if name in ["TIT2", "TT2"]:
			return _text(bytes.slice(at, at + mini(size, LONGEST)))
		at += size
	return ""


static func _number(bytes: PackedByteArray, at: int, count: int, bits: int) -> int:
	var number := 0
	for i in count:
		number = number << bits | bytes[at + i]
	return number


static func _text(bytes: PackedByteArray) -> String:
	var words := bytes.slice(1)
	match bytes[0]:
		0:
			# Meant for western letters. Arabic in it was written in one of several ways.
			for letter in words:
				if letter > 127:
					return ""
			return words.get_string_from_ascii().strip_edges()
		1:
			return words.get_string_from_utf16().strip_edges()
		3:
			return words.get_string_from_utf8().strip_edges()
	return ""
