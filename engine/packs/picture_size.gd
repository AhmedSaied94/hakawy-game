class_name PictureSize
## Reads the width and height of a PNG or WebP from its first bytes, before it is unpacked.


## Returns zero if the bytes are not such a picture.
static func of(bytes: PackedByteArray, type: String) -> Vector2i:
	if bytes.size() < 30:
		return Vector2i.ZERO
	return _webp(bytes) if type == "webp" else _png(bytes)


static func _png(bytes: PackedByteArray) -> Vector2i:
	if bytes.decode_u32(0) != 0x474e5089:
		return Vector2i.ZERO
	# PNG writes its numbers the other way around.
	var header := bytes.slice(16, 24)
	header.reverse()
	return Vector2i(header.decode_u32(4), header.decode_u32(0))


static func _webp(bytes: PackedByteArray) -> Vector2i:
	match bytes.slice(12, 16).get_string_from_ascii():
		"VP8 ":
			return Vector2i(bytes.decode_u16(26) & 0x3fff, bytes.decode_u16(28) & 0x3fff)
		"VP8L":
			var packed := bytes.decode_u32(21)
			return Vector2i((packed & 0x3fff) + 1, (packed >> 14 & 0x3fff) + 1)
		"VP8X":
			return Vector2i((bytes.decode_u32(24) & 0xffffff) + 1, (bytes.decode_u32(26) >> 8) + 1)
	return Vector2i.ZERO
