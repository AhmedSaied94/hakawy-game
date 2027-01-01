class_name PartySounds
extends ShiftSounds
## What is heard at a big night besides the usual: the songs of whoever performs, what they say
## to the guests, the man who comments on a match, and the poem of the owner.
##
## The recordings are in "sound/parties" of the packs. What nobody recorded is left out.

const FOLDER := "parties/"
## Who says what. Two lines of the same person do not follow each other at once.
const COMMENTATOR := "commentator"
## Under the shouting of an attack, if the player paid for the drummers.
const DRUMMERS := "duffs-song"
const AFTER_SONG := 0.8
const AFTER_SHOVE := 0.7
const AFTER_GOAL := 0.4

var _party: Party


func _init(shift: Shift) -> void:
	super(shift)
	_party = shift.party
	_party.part_started.connect(_start)
	_party.part_ended.connect(_end)
	_party.goal_scored.connect(_goal)


## Of the night that was booked, to play instead of the radio. Null if it has none.
static func song_of(party: String) -> AudioStream:
	return _song(party + "-song")


static func _song(name: String) -> AudioStream:
	var own := OwnSongs.find(FOLDER + name)
	return own if own else Content.recording(FOLDER + name)


## Said by the owner of the café while everybody listens. Returns false if there is none.
func recite() -> bool:
	return _tell(_party.plan.id + "-poem", "boss", Speech.Urgency.ALERT)


func _exit_tree() -> void:
	Sounds.stop_performing()


func _welcome() -> void:
	if _party.is_match():
		_tell("start", COMMENTATOR)
	else:
		super()


func _farewell(result: ShiftResult) -> void:
	if _party.is_match() and result.stars() == 3:
		_tell("legend", "boss")
		return
	_tell(_party.plan.id + ("-happy" if result.is_won else "-sad"), _party.about.who)


func _finish(result: ShiftResult) -> void:
	Sounds.stop_performing()
	super(result)
	if _party.is_match():
		_tell("whistle", COMMENTATOR)


func _start(part: Dictionary) -> void:
	match part.kind:
		Party.ACT:
			_tell(part.id + "-hi", part.id)
			Sounds.perform(_song(part.id + "-song"))
		Party.ATTACK:
			_tell("attack", COMMENTATOR, Speech.Urgency.ALERT)
			if _party.has("is_loud"):
				Sounds.perform(_song(DRUMMERS))
		Party.MOMENT:
			Sounds.speech.hush()
			if _party.is_match():
				_tell("penalty", COMMENTATOR, Speech.Urgency.ALERT)


func _end(part: Dictionary) -> void:
	if part.kind == Party.MOMENT:
		Sounds.play("cheer")
		return
	Sounds.stop_performing()
	if part.kind == Party.ACT:
		Sounds.play("clap")
		_later(AFTER_SONG, _tell.bind(part.id + "-bye", part.id))


func _goal(is_ours: bool) -> void:
	Sounds.play("cheer" if is_ours else "sulk")
	_later(AFTER_GOAL, func() -> void:
		_tell("goal" if is_ours else "miss", COMMENTATOR, Speech.Urgency.ALERT)
		_tell("ours" if is_ours else "theirs", ""))


func _event(kind: String, table: Dictionary[String, Array], urgency: Speech.Urgency) -> void:
	super(kind, table, urgency)
	if kind != "quarrel":
		return
	if urgency == Speech.Urgency.ALERT:
		_tell("quarrel", "waiter", Speech.Urgency.ALERT)
		_tell("shove-1", "")
	elif is_same(table, SOLVED):
		Sounds.play("clap")
		_tell("peace", "boss")
		_later(AFTER_SHOVE, _tell.bind("friends", ""))
	else:
		Sounds.play("crash")
		_tell("shove-2", "")


func _tell(line: String, who: String, urgency := Speech.Urgency.ANSWER) -> bool:
	return Sounds.speech.say(Content.recording(FOLDER + line), who, urgency)
