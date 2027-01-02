class_name SavedNumbers
## Reads what was saved, and leaves out whatever makes no sense. Nobody knows what happened to the file.

## No sum in a saved game is larger than this.
const LARGEST := 1 << 40


## Copies every number from [param from] that is not less than [param least] nor more than [param most].
static func take(from: Variant, to: Dictionary[String, int], least := 0, most := LARGEST) -> void:
	to.clear()
	for id: Variant in (from if from is Dictionary else {}):
		if id is String and from[id] is float and from[id] >= least and from[id] <= most:
			to[id] = int(from[id])


static func one(data: Dictionary, key: String, otherwise := 0, least := 0, most := LARGEST) -> int:
	return clampi(int(data[key]), least, most) if data.get(key) is float else otherwise


## The part of the saved game called [param key], or an empty one.
static func part(data: Dictionary, key: String) -> Dictionary:
	return data[key] if data.get(key) is Dictionary else {}
