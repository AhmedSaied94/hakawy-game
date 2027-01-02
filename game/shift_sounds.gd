class_name ShiftSounds
extends Node
## What can be heard of a [Shift], who talks about it, and what the hand feels.
##
## It leaves with the night, and stands still when the night does. Whoever performs is in
## "sound/parties" of the packs.

## [what is heard, who says something, for which moment].
const EVENTS: Dictionary[String, Array] = {
	"ball": ["hoof", "waiter", "ball"], "cat": ["glass", "waiter", "cat"], "dark": ["clink", "waiter", "dark"],
	"goat": ["hoof", "waiter", "busy"], "coal": ["sulk", "coal", "rush"], "wind": ["open", "waiter", "calm"],
	"inspector": ["open", "seha", "hello"], "hawi": ["hawi", "hawi", "hello"], "bus": ["motor", "boss", "rush"],
	"drum": ["clap", "", ""],
}
## The same when the player dealt with it in time.
const SOLVED: Dictionary[String, Array] = {
	"ball": ["glass", "", ""], "cat": ["tap", "coal", "idle"], "dark": ["win", "waiter", "light"],
	"goat": ["hoof", "", ""], "coal": ["shisha", "coal", "shisha"], "wind": ["glass", "", ""],
	"inspector": ["coins", "seha", "good"], "hawi": ["clap", "hawi", "good"],
}
## And when nobody did.
const MISSED: Dictionary[String, Array] = {
	"ball": ["crash", "", ""], "cat": ["crash", "", ""], "goat": ["crash", "", ""], "wind": ["crash", "", ""],
	"inspector": ["sulk", "seha", "bad"], "hawi": ["sulk", "hawi", "bad"],
}
## Lines for the three powers, in the order of [enum Shift.Power].
const POWER_LINES: PackedStringArray = ["fast", "calm", "big"]
## Whom the waiter calls "ya sitt el-koll".
const LADIES: PackedStringArray = ["hurry", "regular", "guest", "n2", "n4", "amthal", "bride"]
const DISHES: PackedStringArray = ["plate", "slice", "bowl"]

## A guest does not always say what they want before the waiter calls it out.
const ASK_CHANCE := 0.55
## Who talks when a drink arrives: the guest, or else the waiter.
const THANKS_CHANCE := 0.45
const TIP_CHANCE := 0.4
## How often somebody calls "ahwagi!" when they sit down, if there are recordings of it.
const CALL_CHANCE := 0.3
## Who has a song of their own is heard for this many seconds.
const SONG_OF_GUEST := 20.0
## Below this part of their patience somebody says that they are waiting.
const IMPATIENT := 0.42
## From this many orders in a row the waiter praises the work.
const GOOD_RUN := 6
## From this many good hits on the drum the guests cheer.
const GOOD_DRUMMING := 5
## Seconds until the answer to what was just heard.
const AFTER_DOOR := 1.6
const AFTER_COINS := 0.45
const AFTER_EVENT := 0.35
const AFTER_RESULT := 1.5

const FOLDER := "parties/"
const AFTER_SONG := 0.8

var _shift: Shift
## Who already complained in this round: the id of the party.
var _impatient: Dictionary[int, bool] = {}
## The recording used last for a moment, so that it is not the same twice.
var _last: Dictionary[String, int] = {}
## Who performs before the counter now, or an empty text.
var _act := ""
## Counts the songs of guests, so that the end of one does not silence the next.
var _songs := 0


func _init(shift: Shift) -> void:
	_shift = shift


func _ready() -> void:
	_listen_to_guests()
	_listen_to_work()
	add_child(SmallTalk.new(_shift))
	_shift.event_started.connect(_event.bind(EVENTS, Speech.Urgency.ALERT))
	_shift.event_solved.connect(_event.bind(SOLVED, Speech.Urgency.ANSWER))
	_shift.event_missed.connect(_event.bind(MISSED, Speech.Urgency.ANSWER))
	_shift.finished.connect(_finish)
	Sounds.play("open")
	_later(AFTER_DOOR, _welcome)


func _process(_delta: float) -> void:
	for guest in _shift.guests:
		if guest and guest.is_waiting() and guest.mood() < IMPATIENT and not _impatient.has(guest.id):
			if _say(guest.who, "wait"):
				_impatient[guest.id] = true


## Somebody performs before the counter. See [GuestShow].
func start_act(id: String) -> void:
	_act = id
	_tell(id + "-hi", id)
	var people: Array = _shift.setup.content.acts[id].get("people", [])
	var own := OwnSongs.find("people/" + people[0].who) if people else null
	Sounds.perform(own if own else _song(id + "-song"))


func end_act(id: String) -> void:
	_act = ""
	Sounds.stop_performing()
	if _shift.result == null:
		Sounds.play("clap")
		_later(AFTER_SONG, _tell.bind(id + "-bye", id))


func _exit_tree() -> void:
	Sounds.stop_performing()


func _welcome() -> void:
	_say("boss", "start", Speech.Urgency.ANSWER)


func _farewell(result: ShiftResult) -> void:
	_say("boss", "win" if result.is_won else "lose", Speech.Urgency.ANSWER)


## The player used a power.
func power(number: int) -> void:
	Sounds.play("coins")
	_say("waiter", POWER_LINES[number], Speech.Urgency.ANSWER)


## The player drummed with the wedding. [param hits] were on the beat.
func drummed(hits: int) -> void:
	Sounds.play("cheer" if hits >= GOOD_DRUMMING else "clap")


## The player poured an order by hand.
func poured(is_perfect: bool) -> void:
	_say("boss", "perfect" if is_perfect else "pour", Speech.Urgency.ANSWER)


func _listen_to_guests() -> void:
	_shift.guest_sat.connect(_greet)
	_shift.another_round.connect(func(guest: Guest) -> void:
		_impatient.erase(guest.id)
		_say(guest.who, "again"))
	_shift.guest_sulked.connect(func(guest: Guest) -> void: _complain(guest))
	_shift.guest_left.connect(func(guest: Guest, _table: int) -> void:
		_complain(guest)
		Settings.buzz(Feel.LOST))
	_shift.guest_paid.connect(func(guest: Guest, _table: int, tip: int) -> void:
		Sounds.play("coins")
		Settings.buzz(Feel.COINS)
		if tip > 0 and randf() < TIP_CHANCE:
			_later(AFTER_COINS, _say.bind(guest.who, "tip")))


func _greet(guest: Guest) -> void:
	if guest.is_vip:
		_say(guest.who, "hi", Speech.Urgency.ANSWER)
	elif randf() < CALL_CHANCE:
		Sounds.speech.say(OwnSongs.any("call"), guest.who, Speech.Urgency.CALL)
	# Whoever can perform does it later. At a party somebody else is singing.
	if _shift.party == null and _act.is_empty() and _shift.setup.content.act_of(guest.who).is_empty():
		_play_for(OwnSongs.find("people/" + guest.who))


func _play_for(song: AudioStream) -> void:
	if song == null:
		return
	_songs += 1
	var number := _songs
	Sounds.perform(song)
	_later(SONG_OF_GUEST, func() -> void:
		if number == _songs and _act.is_empty():
			Sounds.stop_performing())


func _listen_to_work() -> void:
	_shift.order_taken.connect(_take_order)
	_shift.order_ready.connect(_order_ready)
	_shift.order_served.connect(_serve)
	_shift.power_earned.connect(Sounds.play.bind("clap"))
	_shift.rush_started.connect(func() -> void:
		Sounds.play("motor")
		_say("boss", "rush", Speech.Urgency.ANSWER))


## The guest says it, then the waiter calls it out to the counter. When it is busy only he does.
func _take_order(guest: Guest) -> void:
	if not Sounds.speech.is_talking() and randf() < ASK_CHANCE:
		_say(guest.who, "ask", Speech.Urgency.CALL)
	_say("waiter", "order_" + guest.drinks[0], Speech.Urgency.CALL)


func _order_ready(order: DrinkOrder) -> void:
	var cup := _cup(order.drinks[0])
	if cup == "shisha":
		Sounds.play("shisha")
		_say("coal", "shisha")
		return
	if cup in DISHES:
		Sounds.play("clink")
	else:
		Sounds.play("pour" if randf() < 0.5 else "spoon")
	_say("boss", "ready")


func _serve(guest: Guest) -> void:
	Sounds.play("glass")
	Settings.buzz(Feel.RUN if _shift.run % Shift.RUN_FOR_POWER == 0 else Feel.SERVED)
	_impatient.erase(guest.id)
	if randf() < THANKS_CHANCE and _say(guest.who, "ok"):
		return
	if _shift.run > GOOD_RUN:
		_say("waiter", "combo")
	else:
		_say("waiter", "givef" if guest.who in LADIES else "givem")


func _complain(guest: Guest) -> void:
	Sounds.play("sulk")
	_say(guest.who, "bad", Speech.Urgency.ANSWER)


func _event(kind: String, table: Dictionary[String, Array], urgency: Speech.Urgency) -> void:
	var is_new := urgency == Speech.Urgency.ALERT
	if is_new:
		Settings.buzz(Feel.TROUBLE)
	elif is_same(table, SOLVED):
		Settings.buzz(Feel.SOLVED)
	elif Feel.MISSED_SHAKES.has(kind):
		# The bus only drives on.
		Settings.buzz(Feel.CRASH)
	if kind == "dark":
		Sounds.has_power = not is_new
	if not table.has(kind):
		return
	Sounds.play(table[kind][0])
	if table[kind][1]:
		_later(AFTER_EVENT, _say.bind(table[kind][1], table[kind][2], urgency))


func _finish(result: ShiftResult) -> void:
	Sounds.has_power = true
	Sounds.stop_performing()
	Sounds.speech.hush()
	Sounds.play("win" if result.is_won else "sulk")
	if result.is_won:
		Settings.buzz(Feel.WIN)
		if result.stars() == 3:
			_later(AFTER_RESULT / 3.0, Sounds.play.bind("cheer"))
	_later(AFTER_RESULT, _farewell.bind(result))


static func _song(name: String) -> AudioStream:
	var own := OwnSongs.find(FOLDER + name)
	return own if own else Content.recording(FOLDER + name)


func _tell(line: String, who: String, urgency := Speech.Urgency.ANSWER) -> bool:
	return Sounds.speech.say(Content.recording(FOLDER + line), who, urgency)


## Returns false if nobody will hear it, or nobody recorded it.
func _say(who: String, moment: String, urgency := Speech.Urgency.CHAT) -> bool:
	var sayings := Content.sayings(who, moment)
	if sayings.is_empty():
		return false
	var key := who + moment
	var number := randi() % sayings.size()
	if sayings.size() > 1 and number == _last.get(key, -1):
		number = (number + 1) % sayings.size()
	_last[key] = number
	return Sounds.speech.say(sayings[number], who, urgency)


## It is forgotten if the night is left before.
func _later(seconds: float, what: Callable) -> void:
	create_tween().tween_callback(what).set_delay(seconds)


func _cup(drink: String) -> String:
	return Content.all.drinks.get(drink, {}).get("cup", Furniture.USUAL_CUP)
