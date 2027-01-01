extends TestCase
## Who talks when.

const CHAT := Speech.Urgency.CHAT
const ANSWER := Speech.Urgency.ANSWER
const ALERT := Speech.Urgency.ALERT

var _speech := Speech.new()


func _enter_tree() -> void:
	add_child(_speech)
	_speech.set_process(false)


## A recording of some seconds.
func _line(seconds: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 8000
	var bytes := PackedByteArray()
	bytes.resize(int(seconds * 8000))
	stream.data = bytes
	return stream


func _pass(seconds: float) -> void:
	for i in roundi(seconds / 0.05):
		_speech.step(0.05)


func _speaker() -> String:
	return _speech._now.who if _speech._now else ""


func test_two_people_never_talk_at_the_same_time() -> void:
	is_true(_speech.say(_line(1), "miser", ANSWER), "the guest")
	is_true(_speech.say(_line(1), "waiter", ANSWER), "the waiter waits")
	equal(_speaker(), "miser")
	_pass(1.1)
	equal(_speaker(), "", "a breath between them:")
	_pass(0.3)
	equal(_speaker(), "waiter")


func test_small_talk_needs_a_quiet_moment() -> void:
	_speech.say(_line(1), "boss", ANSWER)
	is_true(not _speech.say(_line(1), "miser", CHAT), "not now")
	_pass(1.0 + Speech.CHAT_GAP - 0.5)
	is_true(not _speech.say(_line(1), "miser", CHAT), "not so soon")
	_pass(0.7)
	is_true(_speech.say(_line(1), "miser", CHAT), "now")


func test_nobody_chats_all_the_time() -> void:
	_pass(1.0)
	is_true(_speech.say(_line(1), "miser", CHAT), "once")
	_pass(1.0 + Speech.CHAT_GAP + 0.2)
	is_true(not _speech.say(_line(1), "miser", CHAT), "not again")
	is_true(_speech.say(_line(1), "hurry", CHAT), "somebody else")


func test_a_warning_cuts_the_rest_short() -> void:
	_speech.say(_line(5), "miser", ANSWER)
	_speech.say(_line(5), "waiter", ANSWER)
	_speech.say(_line(1), "waiter", ALERT)
	equal(_speech._now.urgency, ALERT, "at once:")
	_pass(1.5)
	equal(_speaker(), "", "what waited is forgotten:")


func test_an_old_answer_is_not_said() -> void:
	_speech.say(_line(10), "coal", ANSWER)
	_speech.say(_line(1), "waiter", ANSWER)
	_pass(11.0)
	equal(_speaker(), "", "too late:")


func test_a_newer_answer_is_the_one_that_matters() -> void:
	_speech.say(_line(1), "coal", ANSWER)
	_speech.say(_line(1), "miser", ANSWER)
	_speech.say(_line(1), "hurry", ANSWER)
	_pass(1.4)
	equal(_speaker(), "hurry")


func test_silence_when_the_place_is_left() -> void:
	_speech.say(_line(5), "miser", ANSWER)
	_speech.say(_line(5), "waiter", ANSWER)
	_speech.hush()
	_pass(6.0)
	equal(_speaker(), "")
	is_true(not _speech.say(null, "x1", ANSWER), "no recording, no words")


func test_there_is_more_to_hear_than_talk() -> void:
	var seconds_of_talk := 0.0
	for i in 1200:
		if i % 30 == 0:
			_speech.say(_line(2), "waiter", Speech.Urgency.CALL)
		_speech.step(0.05)
		seconds_of_talk += 0.05 if _speech.is_talking() else 0.0
	is_true(seconds_of_talk > 15.0 and seconds_of_talk < 36.0, "%d of 60 seconds" % seconds_of_talk)
	is_true(_speech.say(_line(1), "miser", ANSWER), "an answer is always heard")
