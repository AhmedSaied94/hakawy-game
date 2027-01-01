extends TestCase
## Who books a big night, and for how much.

var _content := Content.all


func test_somebody_asks_when_the_cafe_is_known() -> void:
	var bookings := Bookings.new()
	is_true(bookings.next_card(_content, 3, 10, 5) == null, "nobody knows the café yet")
	var card := bookings.next_card(_content, 4, 10, 5)
	equal(card.key, "party/birthday")
	is_true(card.is_booking() and card.is_question() and not card.is_move(), "it is a booking")
	bookings.close_card(card, Bookings.Answer.YES, 10)
	equal(bookings.plan.id, "birthday")
	is_true(bookings.plan.price > 200, "a price was agreed on")
	is_true(bookings.next_card(_content, 30, 99, 5) == null, "one at a time")


func test_no_is_an_answer() -> void:
	var bookings := Bookings.new()
	bookings.close_card(bookings.next_card(_content, 4, 10, 5), Bookings.Answer.NO, 10)
	is_true(bookings.plan == null, "nothing was booked")
	is_true(bookings.next_card(_content, 4, 11, 5) == null, "nobody asks the next evening")
	is_true(bookings.next_card(_content, 4, 10 + Bookings.REST, 5) != null, "but some evenings later")


func test_asking_for_more_is_a_risk() -> void:
	var results: Dictionary[bool, int] = {true: 0, false: 0}
	for evening in range(10, 210):
		var choice: Dictionary = Bookings.new().next_card(_content, 4, evening, 40).choices[Bookings.Answer.MORE]
		results[choice.price > 0] += 1
		is_true(choice.reply == (_content.parties.birthday.more if choice.price else _content.parties.birthday.less), "the reply fits")
	is_true(results[true] > 70 and results[true] < 130, "about half the time with this fame, not %d of 200" % results[true])
	var same := func() -> int: return Bookings.new().next_card(_content, 4, 50, 40).choices[1].price
	equal(same.call(), same.call(), "starting the game again changes nothing:")


func test_every_party_gets_its_turn() -> void:
	var bookings := Bookings.new()
	var ids: PackedStringArray = []
	for i in _content.parties.size():
		var evening := 100 + i * Bookings.REST
		bookings.close_card(bookings.next_card(_content, 40, evening, 5), Bookings.Answer.YES, evening)
		ids.append(bookings.plan.id)
		bookings.finish(2, evening)
	for id in _content.parties:
		is_true(ids.has(id), id + " was held")


func test_a_party_from_a_lost_pack_is_forgotten() -> void:
	var bookings := Bookings.new()
	bookings.plan = party_plan("nowhere")
	bookings.check(_content)
	is_true(bookings.plan == null, "nobody can hold it")
	bookings.plan = party_plan("sebou", ["duffs", "nobody"])
	bookings.check(_content)
	equal(Array(bookings.plan.picks), ["duffs"], "who is still there:")


func test_bookings_survive_being_saved() -> void:
	var bookings := Bookings.new()
	bookings.held = {"match": 2}
	bookings.last = 9
	bookings.plan = party_plan("sebou", ["duffs"])
	equal(Bookings.from_json(JSON.parse_string(JSON.stringify(bookings.to_json()))).to_json(), bookings.to_json())
	for broken: Variant in [null, [], {"last": "x", "held": 4.0, "plan": []}, {"held": {"match": "x"}}]:
		equal(Bookings.from_json(broken).to_json(), Bookings.new().to_json(), "from %s:" % [broken])


func test_a_newer_pack_with_other_acts() -> void:
	var bookings := Bookings.new()
	var offered: Array = _content.parties.birthday.picks
	var other: String = _content.acts.keys().filter(func(id: String) -> bool: return not offered.has(id))[0]
	bookings.plan = party_plan("birthday", [offered[0], other])
	bookings.check(_content)
	equal(bookings.plan.picks, [offered[0]] as Array[String], "only what this host is offered:")
	var dearer := PackContent.new()
	dearer.parties = _content.parties
	dearer.acts = _content.acts.duplicate(true)
	dearer.acts[offered[0]].part = 0.9
	bookings.plan.is_ready = true
	bookings.check(dearer)
	equal(bookings.plan.picks.size(), 1, "what is paid for stays:")
	bookings.plan.is_ready = false
	bookings.check(dearer)
	is_true(bookings.plan.picks.is_empty() and bookings.plan.left(dearer.acts) >= 0, "the deposit is not enough any more")


func test_a_broken_date_does_not_stop_the_bookings() -> void:
	var bookings := Bookings.new()
	bookings.last = 99999
	is_true(bookings.next_card(_content, 30, 20, 0) == null, "not today")
	is_true(bookings.next_card(_content, 30, 20 + Bookings.REST, 0) != null, "but soon")
