class_name PartyChecker
extends PieceChecker
## Reads through the big nights of a pack, and through what can be hired for them. [Party] plays
## them, and the game's PartyStage shows them.

const PARTY_KEYS: PackedStringArray = ["name", "title", "who", "after", "price", "each_night", "talk", "question", "yes", "more", "less",
	"no", "loves", "banner", "colors", "hosts", "stand", "picks", "moment", "poem", "happy", "sad", "match"]
const ACT_KEYS: PackedStringArray = ["name", "note", "part", "joy", "is_extra", "is_calm", "is_loud", "is_decor", "people",
	"stand", "cheer", "throws"]
const PERSON_KEYS: PackedStringArray = ["who", "pose", "at", "turn", "is_seated", "holds"]
const MOMENT_KEYS: PackedStringArray = ["kind", "title", "hint", "at", "near", "count", "targets", "parts", "lit", "relights", "throws"]
const MATCH_KEYS: PackedStringArray = ["ours", "theirs", "board", "screen"]
const MOST_PARTIES := 20
const MOST_ACTS := 30
const COLORS := 4
## A whole person is a lot to draw, and there are the guests too.
const MOST_HOSTS := 4
const MOST_PERFORMERS := 3
## How far from the middle of the stage somebody or something can be.
const STAGE_SIZE := 2.5
const COUNTS := [3, 12]
const MOST_THROWN := 400
## The same for one candle, and for what somebody holds.
const MOST_IN_TARGET := 1200
const MOST_HELD := 3000
const SIGN_LETTERS := 32

var _acts: Dictionary = {}


## Checks [param own] parties and acts. [param before] is what the packs before it bring, if known.
func read(own: PackContent, before: PackContent) -> void:
	_knows_names = before != null
	if before:
		_people = own.people.merged(before.people)
		_acts = own.acts.merged(before.acts)
	for id in own.acts:
		_check_act(own.acts[id], id)
	for id in own.parties:
		_check_party(own.parties[id], id)
	if own.parties.size() > MOST_PARTIES or own.acts.size() > MOST_ACTS:
		_problem("parties", "at most %d, with %d acts, in one pack" % [MOST_PARTIES, MOST_ACTS])


func _check_party(party: Dictionary, id: String) -> void:
	var where := "party " + id
	if not id.is_valid_filename():
		_problem(where, "the id is unusable")
	_known_keys(party, PARTY_KEYS, "party", where)
	for key in ["name", "title", "who", "question", "banner"]:
		_text(party, key, where)
	if str(party.get("banner")).length() > SIGN_LETTERS:
		_problem(where, "the banner is too long")
	_known(party.get("who"), _people, where)
	_number(party, "after", where, 1, 10000)
	_check_price(party, where)
	_check_talk(party.get("talk"), where)
	for key in ["yes", "more", "less", "no", "happy", "sad"]:
		_check_line(party.get(key), where + ", " + key)
	if party.has("poem"):
		_check_line(party.poem, where + ", poem")
	_check_colors(party.get("colors"), where)
	_check_people(party.get("hosts"), MOST_HOSTS, where)
	_check_stand(party.get("stand"), where)
	_names(party.get("picks"), _acts, where)
	if party.has("loves") and (party.picks is not Array or not party.picks.has(party.loves)):
		_problem(where, "what they love must be one of the picks")
	_check_moment(party.get("moment"), where + ", moment")
	if party.has("match"):
		_check_match(party.match, where + ", match")


func _check_act(act: Dictionary, id: String) -> void:
	var where := "act " + id
	if not id.is_valid_filename():
		_problem(where, "the id is unusable")
	_known_keys(act, ACT_KEYS, "act", where)
	_text(act, "name", where)
	_text(act, "note", where)
	_number(act, "part", where, 0.01, PartyPlan.DEPOSIT)
	_number(act, "joy", where, 0, 40)
	for key in ["is_extra", "is_calm", "is_loud", "is_decor"]:
		if act.has(key) and act[key] is not bool:
			_problem(where, key + " must be true or false")
	if act.has("people"):
		_check_people(act.people, MOST_PERFORMERS, where)
	if act.has("stand"):
		_check_stand(act.stand, where)
	if act.get("is_extra") is bool and act.is_extra:
		return
	_text(act, "cheer", where)
	_check_small(act.get("throws"), MOST_THROWN, where + ", throws")
	if not act.has("people") and not act.has("stand"):
		_problem(where, "there is nobody and nothing to look at")


func _check_colors(colors: Variant, where: String) -> void:
	var is_right: bool = colors is Array and colors.size() == COLORS
	if not is_right or not colors.all(func(color: Variant) -> bool: return color is String and Color.html_is_valid(color)):
		_problem(where, "there must be %d colors, written like a8380e" % COLORS)


func _check_people(people: Variant, most: int, where: String) -> void:
	if people is not Array or people.is_empty() or people.size() > most:
		_problem(where, "there must be 1 to %d people" % most)
		return
	for person: Variant in people:
		if person is not Dictionary:
			_problem(where, "a person must be a group of fields")
			continue
		_known_keys(person, PERSON_KEYS, "performer", where)
		_known(person.get("who"), _people, where)
		_uses("pose." + str(person.get("pose")), where)
		_list_of_numbers(person.get("at"), 3, "at", where, STAGE_SIZE)
		_number(person, "turn", where, -PI, PI)
		if person.has("is_seated") and person.is_seated is not bool:
			_problem(where, "is_seated must be true or false")
		if not person.has("holds"):
			continue
		if person.holds is not Dictionary:
			_problem(where, "holds must be a group of fields")
			continue
		_uses("grip." + str(person.holds.get("grip")), where)
		_check_small(person.holds.get("parts"), MOST_HELD, where + ", holds")


func _check_stand(stand: Variant, where: String) -> void:
	if stand is not Dictionary:
		_problem(where, "stand must be a group of fields")
		return
	_check_thing(stand, where + ", stand")


## Something small that is there many times.
func _check_small(parts: Variant, most: int, where: String) -> void:
	if _check_pieces(parts, where) > most:
		_problem(where, "it has more than %d triangles" % most)


func _check_moment(moment: Variant, where: String) -> void:
	if moment is not Dictionary:
		_problem(where, "it is missing")
		return
	_known_keys(moment, MOMENT_KEYS, "moment", where)
	_uses("moment." + str(moment.get("kind")), where)
	_text(moment, "title", where)
	_text(moment, "hint", where)
	_list_of_numbers(moment.get("at"), 3, "at", where, STAGE_SIZE)
	_number(moment, "near", where, 0.5, 8)
	var is_beat: bool = moment.get("kind") == "beat"
	# The game uses whatever is there, for both kinds.
	if moment.has("parts"):
		_check_small(moment.parts, MOST_IN_TARGET, where + ", parts")
	if moment.has("throws") or is_beat:
		_check_small(moment.get("throws"), MOST_THROWN, where + ", throws")
	if moment.has("lit") or not is_beat:
		_check_small(moment.get("lit"), MOST_IN_TARGET, where + ", lit")
	if is_beat:
		_number(moment, "count", where, COUNTS[0], COUNTS[1])
		# One thing that falls on the beat, if there is any.
		_check_targets(moment.get("targets"), [1, 1] if moment.has("parts") else [0, 0], where)
		return
	_number(moment, "relights", where, 1, 60)
	_check_targets(moment.get("targets"), COUNTS, where)


func _check_targets(targets: Variant, counts: Array, where: String) -> void:
	var list: Array = targets if targets is Array else []
	if list.size() < counts[0] or list.size() > counts[1]:
		_problem(where, "there must be %d to %d targets" % counts)
		return
	for target: Variant in list:
		_list_of_numbers(target, 3, "a target", where, STAGE_SIZE)


func _check_match(game: Variant, where: String) -> void:
	if game is not Dictionary:
		_problem(where, "it must be a group of fields")
		return
	_known_keys(game, MATCH_KEYS, "match", where)
	_text(game, "ours", where)
	_text(game, "theirs", where)
	for key in ["board", "screen"]:
		_list_of_numbers(game.get(key), 3, key, where, STAGE_SIZE)
