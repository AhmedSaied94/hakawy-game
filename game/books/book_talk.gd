class_name BookTalk
## What people say about the books: see "words" in the accounts of the packs.


## A line the way it is written everywhere: «words» and who said them.
static func quote(line: Array) -> String:
	return "«%s» %s" % [line[1], Content.person_name(line[0])]


## Plays the recording of a line. Two are heard one after the other.
static func say(key: String) -> void:
	var words: Dictionary = Content.all.accounts.words
	speak(words[key])


## Plays the recording of what somebody says: [who, words].
static func speak(line: Array) -> void:
	Sounds.speech.say(Content.line(line[0], line[1]), line[0], Speech.Urgency.ALERT)
