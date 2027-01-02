class_name Luck
## Shuffling that can be repeated: the same seed brings the same tiles, dice and cards.


static func from_seed(number: int) -> RandomNumberGenerator:
	var luck := RandomNumberGenerator.new()
	luck.seed = number
	return luck


## Changes the order of [param list] in place.
static func shuffle(list: Array, luck: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var other := luck.randi_range(0, i)
		var kept: Variant = list[i]
		list[i] = list[other]
		list[other] = kept


static func die(luck: RandomNumberGenerator) -> int:
	return luck.randi_range(1, 6)
