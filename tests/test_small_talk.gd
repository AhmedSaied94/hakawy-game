extends TestCase
## Guests who talk to each other while the café is open.

const STEP := 0.05

var _speech := Speech.new()
var _shift: Shift
var _talk: SmallTalk


func _enter_tree() -> void:
	add_child(_speech)
	_speech.set_process(false)


## Two lines that were recorded for Cairo, [param at] some second of the night.
func _chat(at: float) -> Dictionary:
	return {"at": at, "talk": Content.night("cairo-05").talk.slice(0, 2)}


func _open(chats: Array) -> void:
	var night := Content.night("cairo-01").duplicate(true)
	night.shift.chats = chats
	_shift = Shift.new(ShiftSetup.from_night(night, 0, Content.all), 5)
	_talk = SmallTalk.new(_shift, _speech)
	_talk.set_process(false)
	add_child(_talk)


func _pass(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		_shift.time += STEP
		_speech.step(STEP)
		_talk.step()


func _speaker() -> String:
	return _speech._now.who if _speech._now else ""


func _length(line: Array) -> float:
	return Content.line(line[0], line[1]).get_length()


func test_one_says_something_and_the_other_answers() -> void:
	var chat := _chat(10)
	_open([chat])
	_pass(9.5)
	equal(_speaker(), "", "not before its time:")
	_pass(1.0)
	equal(_speaker(), chat.talk[0][0], "first:")
	_pass(_length(chat.talk[0]))
	equal(_speaker(), chat.talk[1][0], "then:")
	_pass(_length(chat.talk[1]) + 20.0)
	equal(_speaker(), "", "once is enough:")


func test_small_talk_waits_until_nobody_else_talks() -> void:
	var chat := _chat(5)
	_open([chat])
	_speech.say(Content.line(chat.talk[1][0], chat.talk[1][1]), "boss", Speech.Urgency.ANSWER)
	_shift.time = 5
	_talk.step()
	equal(_speaker(), "boss")
	_pass(_length(chat.talk[1]) + Speech.CHAT_GAP + 0.2)
	equal(_speaker(), chat.talk[0][0], "afterwards:")


func test_nobody_answers_when_something_happened() -> void:
	var chat := _chat(5)
	_open([chat])
	_pass(5.5)
	equal(_speaker(), chat.talk[0][0])
	_speech.say(Content.line(chat.talk[0][0], chat.talk[0][1]).duplicate(), "waiter", Speech.Urgency.ALERT)
	_pass(0.5)
	equal(_speaker(), "waiter", "the cat is on the counter:")
	_pass(_length(chat.talk[0]) + 10.0)
	equal(_speaker(), "", "the answer would make no sense now:")


func test_who_waited_long_takes_the_next_pause() -> void:
	var chat := _chat(5)
	_open([chat])
	var order := Content.line(chat.talk[0][0], chat.talk[0][1]).duplicate()
	# Somebody orders something all the time.
	for i in 200:
		if _speech.is_free() and _speech._silence > 0.5:
			_speech.say(order, "x1", Speech.Urgency.ANSWER)
		_pass(STEP * 4)
		if _speaker() == chat.talk[0][0]:
			break
	equal(_speaker(), chat.talk[0][0])
	is_true(_shift.time > 5.0 + SmallTalk.PATIENCE, "not before: %.1f" % _shift.time)


func test_small_talk_waits_if_something_is_about_to_happen() -> void:
	var chat := _chat(5)
	_open([chat])
	var length := _length(chat.talk[0]) + _length(chat.talk[1])
	_shift.setup.events = [{"kind": "cat", "at": 5.5 + length}]
	_pass(5.3)
	equal(_speaker(), "", "the cat would cut it short:")
	_pass(length + 0.5)
	equal(_speaker(), "", "somebody has something to say about the cat:")
	_pass(SmallTalk.ROOM)
	equal(_speaker(), chat.talk[0][0], "after the cat:")
	_open([_chat(5)])
	_shift.time = _shift.setup.seconds - length
	_speech.hush()
	_pass(4.0)
	equal(_speaker(), "", "too late for tonight:")


## Something short, such as "perfect!".
func _remark() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 8000
	var bytes := PackedByteArray()
	bytes.resize(8000)
	stream.data = bytes
	return stream


func test_what_others_say_in_the_meantime_is_not_lost() -> void:
	var chat := _chat(5)
	_open([chat])
	_pass(5.2)
	is_true(_speech.say(_remark(), "boss", Speech.Urgency.ANSWER), "she waits until they are done")
	_pass(_length(chat.talk[0]) + 0.5)
	equal(_speaker(), "boss", "her turn:")
	_pass(1.3)
	equal(_speaker(), chat.talk[1][0], "and then the reply:")


func test_a_reply_that_comes_too_late_is_left_out() -> void:
	var chat := _chat(5)
	_open([chat, _chat(6)])
	_pass(5.2 + _length(chat.talk[0]))
	for i in 12:
		_speech.say(_remark(), "boss", Speech.Urgency.ANSWER)
		_pass(0.6)
	is_true(_talk._lines.is_empty() or not _talk._is_reply, "nobody knows what it was about")
	_pass(Speech.CHAT_GAP + Speech.SAME_PERSON_GAP)
	equal(_talk._due.size(), 0, "the next talk has its turn:")


func test_nobody_chats_while_the_cat_is_on_the_counter() -> void:
	_open([_chat(5)])
	_shift.event = "cat"
	_pass(9.0)
	equal(_speaker(), "")
	_shift.event = ""
	_pass(0.2)
	equal(_speaker(), _chat(5).talk[0][0])


func test_what_nobody_recorded_is_left_out() -> void:
	var chat := _chat(5)
	chat.talk[1] = ["boss", "كلام ماحدش سجّله"]
	_open([chat, _chat(6)])
	_pass(5.5)
	equal(_speaker(), "", "a question without its answer:")
	_pass(1.5)
	equal(_speaker(), _chat(6).talk[0][0], "the next one is heard:")


func test_nobody_chats_when_the_night_is_over() -> void:
	_open([_chat(5)])
	_shift.result = ShiftResult.new()
	_pass(8.0)
	equal(_speaker(), "")


func test_the_earliest_comes_first_and_a_big_night_has_none() -> void:
	_open([_chat(30), _chat(5)])
	equal(_shift.setup.chats.map(func(chat: Dictionary) -> float: return chat.at), [5.0, 30.0] as Array)
	var night := Content.night("cairo-06").duplicate(true)
	night.shift.chats = [_chat(5)]
	is_true(ShiftSetup.from_party(party_plan("sebou", ["badria"]), night, Content.all).chats.is_empty(), "the stage is louder")


func test_what_is_wrong_with_small_talk() -> void:
	var talk := [["n1", "أهلًا"], ["waiter", "أهلين"]]
	equal(_problems([{"at": 5, "talk": talk}]), PackedStringArray())
	for chats: Variant in ["talk", ["talk"], [{"talk": talk}], [{"at": -1, "talk": talk}], [{"at": 5}], [{"at": 5, "talk": [talk[0]]}],
		[{"at": 5, "talk": talk + talk + talk}], [{"at": 5, "talk": [["nobody", "أهلًا"], talk[1]]}],
		[{"at": 5, "talk": talk, "who": "n1"}], range(9)]:
		is_true(not _problems(chats).is_empty(), "%s is refused" % [chats])


func _problems(chats: Variant) -> PackedStringArray:
	var checker := PackChecker.new()
	checker._knows_names = true
	checker._people = Content.all.people
	checker._check_chats(chats, "test")
	equal(checker.level, EngineInfo.level_of("shift.chats"), "older games leave it alone:")
	return checker.problems
