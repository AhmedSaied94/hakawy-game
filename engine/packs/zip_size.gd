class_name ZipSize
## Finds out how much a zip unpacks to, without unpacking it. A small file could otherwise
## fill the whole memory of a phone.

const END_MARK := 0x06054b50
const ENTRY_MARK := 0x02014b50
## Marks a zip that keeps its real sizes elsewhere, for files over 4 GB.
const BIG_ZIP_MARK := 0x07064b50
const BIG_ZIP_LENGTH := 20
const END_LENGTH := 22
const ENTRY_LENGTH := 46
## The end record may be followed by a comment of this length.
const LONGEST_COMMENT := 65535


## Is it a sound zip whose files together take at most [param limit] bytes?
static func is_within(path: String, limit: int) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < END_LENGTH:
		return false
	var tail_start := maxi(0, file.get_length() - END_LENGTH - LONGEST_COMMENT)
	file.seek(tail_start)
	var tail := file.get_buffer(file.get_length() - tail_start)
	var end := tail.size() - END_LENGTH
	while end >= 0 and tail.decode_u32(end) != END_MARK:
		end -= 1
	if end < 0:
		return false
	var count := tail.decode_u16(end + 10)
	var directory_size := tail.decode_u32(end + 12)
	var start := tail.decode_u32(end + 16)
	# The zip reader takes the table right before the end record, wherever the record says it is.
	# In a sound zip that is the same place.
	if start + directory_size != tail_start + end:
		return false
	if end >= BIG_ZIP_LENGTH and tail.decode_u32(end - BIG_ZIP_LENGTH) == BIG_ZIP_MARK:
		return false
	file.seek(start)
	return _sum(file.get_buffer(directory_size), count, limit)


## Adds up the sizes in the table of contents.
static func _sum(directory: PackedByteArray, count: int, limit: int) -> bool:
	var at := 0
	var total := 0
	for i in count:
		if at + ENTRY_LENGTH > directory.size() or directory.decode_u32(at) != ENTRY_MARK:
			return false
		total += directory.decode_u32(at + 24)
		if total > limit:
			return false
		at += ENTRY_LENGTH + directory.decode_u16(at + 28) + directory.decode_u16(at + 30) + directory.decode_u16(at + 32)
	return true
