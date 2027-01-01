class_name ArabicCount
## A number with its noun, the way it is said: طلب واحد، طلبين، 3 طلبات، 11 طلب.


static func of(count: int, one: String, two: String, few: String) -> String:
	if count == 1:
		return one + (" واحدة" if one.ends_with("ة") else " واحد")
	if count == 2:
		return two
	return "%d %s" % [count, few if count >= 3 and count <= 10 else one]
