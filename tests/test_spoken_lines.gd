extends TestCase
## Everybody in Cairo is heard, whatever they say.

## These are played by their names during a big night. See PartySounds.
const BY_NAME: PackedStringArray = ["poem", "happy", "sad"]


func test_a_recording_is_found_by_the_words() -> void:
	var line: Array = Content.night("cairo-01").talk[0]
	is_true(Content.line(line[0], line[1]) != null, "the first words of the game")
	is_true(Content.line(line[0], line[1] + " ") == null, "other words")
	is_true(Content.line("sultan", line[1]) == null, "somebody else")


func test_every_line_of_cairo_is_recorded() -> void:
	var content := Content.all
	var nights := content.nights.values().filter(func(night: Dictionary) -> bool: return night.place == "cairo")
	var said := _said_in([nights, content.moves, content.parties, content.street, content.accounts])
	is_true(said.size() > 250, "only %d lines were found" % said.size())
	for line: Array in said:
		is_true(Content.line(line[0], line[1]) != null, "%s is not heard: %s" % line)


func test_nobody_says_the_same_twice_in_a_row() -> void:
	var content := Content.all
	for card: Dictionary in content.moves.values() + content.parties.values() + [content.street.beaten]:
		for i in range(1, card.talk.size()):
			is_true(card.talk[i] != card.talk[i - 1], "%s: %s" % [card.title, card.talk[i]])


## Every [who, words] in the data of a pack.
func _said_in(thing: Variant) -> Array:
	if thing is Dictionary:
		var keys: Array = thing.keys().filter(func(key: String) -> bool: return not BY_NAME.has(key))
		return _said_in(keys.map(func(key: String) -> Variant: return thing[key]))
	if thing is not Array:
		return []
	if thing.size() == 2 and thing[0] is String and thing[1] is String and Content.all.people.has(thing[0]):
		# Two people are a group and say nothing.
		return [] if Content.all.people.has(thing[1]) else [thing]
	return thing.reduce(func(found: Array, part: Variant) -> Array: return found + _said_in(part), [])
