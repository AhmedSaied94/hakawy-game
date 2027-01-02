extends TestCase
## Two phones meet at a table in Firestore. The server here only pretends to be it.

const Trouble := FarTable.Trouble

var _server := FakeFirestore.new()
var _address := ""


func _enter_tree() -> void:
	FarTable.pace = 0.03
	add_child(_server)
	_address = _server.start()


func _exit_tree() -> void:
	FarTable.pace = 1.0


func _phone(name := "000", kind := 0) -> FarTable:
	var table := FarTable.new(Firestore.new("test", "key", _address))
	table.me = FarName.from_text(name)
	table.kind = kind
	add_child(table)
	return table


## A table with both of them at it.
func _pair() -> Array[FarTable]:
	var first := _phone("123")
	var second := _phone("405")
	await first.open()
	equal(await second.sit(first.number), Trouble.NONE)
	is_true(await wait_for(func() -> bool: return not first.other_id.is_empty()), "the first one sees them come")
	return [first, second]


func test_a_friend_comes_to_the_table_with_the_number() -> void:
	var first := _phone("123", 1)
	equal(await first.open(), Trouble.NONE)
	equal(first.number.length(), 5)
	var second := _phone("405")
	equal(await second.sit(first.number), Trouble.NONE)
	equal(second.kind, 1, "the table says what is played:")
	equal(second.other.to_text(), "123")
	is_true(await wait_for(func() -> bool: return not first.other_id.is_empty()), "the first one sees them come")
	equal(first.other.to_text(), "405")
	equal([first.other_id, second.other_id], ["phone2", "phone1"])
	is_true(first.is_host != second.is_host, "one of them is the host")


func test_the_lot_falls_on_either() -> void:
	for lot in 2:
		_server.milliseconds = 120 + lot
		var pair := await _pair()
		equal(pair.map(func(table: FarTable) -> bool: return table.is_host), [lot == 0, lot == 1])
	equal(FarTable.is_first_host("2027-01-02T10:20:30.121456Z"), false)
	equal(FarTable.is_first_host("2027-01-02T10:20:30.5Z"), true, "zeros at the end are left out:")
	equal(FarTable.is_first_host("2027-01-02T10:20:30Z"), true)


func test_letters_arrive() -> void:
	var pair := await _pair()
	for i in 2:
		pair[i].mine.begin(1)
		pair[i].mine.turns.append("0-")
		pair[i].mine.said = i + 1
		pair[i].send()
	for i in 2:
		var other := pair[1 - i]
		is_true(await wait_for(func() -> bool: return other.theirs.said == i + 1), "the other one hears it")
		equal(other.theirs.turns, PackedStringArray(["0-"]))
	# Many at once are one: the last one has everything.
	_server.asked.clear()
	for i in 20:
		pair[0].mine.said += 1
		pair[0].send()
	is_true(await wait_for(func() -> bool: return pair[1].theirs.said == 21), "the last one arrives")
	is_true(_server.asked.count(":commit") <= 3, "not every one is sent")


func test_wrong_numbers() -> void:
	var guest := _phone()
	equal(await guest.sit("12345"), Trouble.NO_SUCH_TABLE)
	var pair := await _pair()
	equal(await guest.sit(pair[0].number), Trouble.TAKEN, "two sit there:")
	var own := _phone()
	await own.open()
	equal(await own.sit(own.number), Trouble.TAKEN, "nobody plays against themselves:")
	_server.documents["tables/" + own.number].version = {"integerValue": "99"}
	equal(await guest.sit(own.number), Trouble.OTHER_VERSION)


func test_without_internet() -> void:
	_server.is_silent = true
	_server._server.stop()
	var table := _phone()
	equal(await table.open(), Trouble.NO_INTERNET)
	equal(await table.sit("12345"), Trouble.NO_INTERNET)
	equal(await table.seek(), Trouble.NO_INTERNET)


func test_two_strangers_find_each_other() -> void:
	var first := _phone("111")
	var second := _phone("222")
	var other_game := _phone("333", 1)
	await other_game.seek()
	# At the same moment: neither sees the other one wait yet.
	first.seek()
	second.seek()
	is_true(await wait_for(func() -> bool: return first.other_id and second.other_id), "they meet")
	equal(first.other.to_text(), "222")
	equal(second.other.to_text(), "111")
	equal(first.number, second.number, "at one table:")
	equal(other_game.other_id, "", "somebody who wants another game still waits:")
	var is_tidy := func() -> bool:
		return not _server.documents.keys().any(func(path: String) -> bool: return path.begins_with("rooms/1-0"))
	is_true(await wait_for(is_tidy), "nobody waits there anymore")


func test_five_strangers_make_two_pairs() -> void:
	var all: Array[FarTable] = []
	for i in 5:
		all.append(_phone())
		all[i].seek()
	var seated := func() -> int: return all.filter(func(table: FarTable) -> bool: return not table.other_id.is_empty()).size()
	is_true(await wait_for(func() -> bool: return seated.call() == 4, 20.0), "two pairs, and one waits. They are %d" % seated.call())
	for table in all:
		if table.other_id:
			var partner: FarTable = all.filter(func(other: FarTable) -> bool:
				return other != table and other.number == table.number and other.other_id)[0]
			equal(partner.other_id, table._desk.me, "both know each other:")
			is_true(partner.is_host != table.is_host, "and one is the host")


func test_nobody_sits_down_at_a_table_that_was_left() -> void:
	_server.documents["rooms/1-0/waiting/gone"] = {"table": {"stringValue": "10001"}, "at": {"timestampValue": _server.now(60.0)}}
	_server.documents["tables/10001"] = {"a": {"stringValue": "gone"}, "version": {"integerValue": "1"}}
	var table := _phone()
	await table.seek()
	is_true(table.number != "10001", "it waits at a table of its own")
	await table.close()
	equal(_server.documents.has("tables/" + table.number), false, "which goes when nobody wants to wait:")


## Somebody sits down, and the first one wants to leave before they have seen it.
func test_a_table_is_not_taken_away_under_a_guest() -> void:
	# So slow that nobody looks by themselves.
	FarTable.pace = 1.0
	for is_leaving: bool in [false, true]:
		var first := _phone()
		var second := _phone()
		await first.open()
		await second.sit(first.number)
		is_true(first.other_id.is_empty(), "it was not seen yet")
		var path := "tables/" + first.number
		if is_leaving:
			first.leave()
			is_true(await wait_for(func() -> bool: return second.theirs.left == FarLetter.Left.STOOD_UP), "the guest is told")
		else:
			await first.close()
			equal(first.other_id, second._desk.me, "so they play:")
		is_true(_server.documents.has(path), "the table is still there")


## The own table is given up already to go to another one, and then the player does not want to anymore.
func test_leaving_on_the_way_to_another_table() -> void:
	FarTable.pace = 1.0
	var tables: Array[FarTable] = [_phone(), _phone()]
	for table in tables:
		await table.open()
	tables.sort_custom(func(one: FarTable, two: FarTable) -> bool: return one.number < two.number)
	var goes := tables[1]
	_server.documents["rooms/1-0/waiting/first"] = {"table": {"stringValue": tables[0].number}, "at": {"timestampValue": _server.now()}}
	goes._join_somebody(goes.number)
	is_true(await wait_for(func() -> bool: return goes._is_moving), "on the way")
	var id := goes.get_instance_id()
	goes.leave()
	is_true(await wait_for(func() -> bool: return not is_instance_id_valid(id)), "gone")
	equal(_server.documents.keys().filter(func(path: String) -> bool: return path.begins_with("tables/")), ["tables/" + tables[0].number])
	is_true(not _server.documents["tables/" + tables[0].number].has("b"), "and the other table is still free")


## Whenever somebody stops looking for others, nobody is left with a ghost.
func test_leaving_at_any_moment() -> void:
	var all: Array[FarTable] = []
	for i in 8:
		var stays := _phone()
		var goes := _phone()
		stays.seek()
		goes.seek()
		all.append(stays)
		await get_tree().create_timer(0.02 * i).timeout
		goes.leave()
		var id := goes.get_instance_id()
		await wait_for(func() -> bool: return not is_instance_id_valid(id))
	var is_fine := func(table: FarTable) -> bool:
		if table.other_id.is_empty() or table.theirs.left != FarLetter.Left.NO:
			return true
		return all.any(func(other: FarTable) -> bool: return other._desk.me == table.other_id and other.number == table.number)
	is_true(await wait_for(func() -> bool: return all.all(is_fine)), "whoever sits with somebody knows if they are gone")


func test_a_table_that_is_gone_is_made_new() -> void:
	var table := _phone()
	await table.seek()
	var old := table.number
	_server.documents.erase("tables/" + old)
	is_true(await wait_for(func() -> bool: return _server.documents.has("tables/" + table.number)), "it waits at another one")
	var pair := await _pair()
	_server.documents.erase("tables/" + pair[0].number)
	for one in pair:
		is_true(await wait_for(func() -> bool: return one.theirs.left == FarLetter.Left.STOOD_UP), "nobody can be there")


func test_strange_documents_do_no_harm() -> void:
	var pair := await _pair()
	var letter: String = _server.documents["tables/" + pair[0].number].a_letter.stringValue
	_server.documents["tables/" + pair[0].number].a_letter = {"integerValue": "5"}
	await get_tree().create_timer(0.3).timeout
	pair[0].mine.said = 4
	_server.documents["tables/" + pair[0].number].a_letter = {"stringValue": letter}
	pair[0].send()
	is_true(await wait_for(func() -> bool: return pair[1].theirs.said == 4), "it still listens")
	_server.documents["tables/10002"] = {"a": {"integerValue": "1"}, "version": {"stringValue": "x"}, "kind": {"stringValue": "y"}}
	equal(await _phone().sit("10002"), Trouble.OTHER_VERSION)
	_server.documents["rooms/1-0/waiting/odd"] = {"table": {"integerValue": "10003"}, "at": {"integerValue": "7"}}
	var table := _phone()
	equal(await table.seek(), Trouble.NONE)


func test_a_phone_keeps_its_name_when_the_server_is_busy() -> void:
	var table := _phone()
	await table.open()
	var me := table._desk.me
	_server.ended = [me]
	_server.renewal_code = 429
	is_true(not await table._desk.sign_in() or table._desk.me == me, "busy")
	table._desk._pass = ""
	equal(await table._desk.sign_in(), false)
	equal(table._desk.me, me, "nobody gets a new name for that:")
	_server.renewal_code = 400
	equal(await table._desk.sign_in(), true)
	is_true(table._desk.me != me, "but if nobody knows the phone anymore")


func test_a_pass_that_ended_is_made_new() -> void:
	var pair := await _pair()
	_server.ended = ["phone1"]
	pair[0].mine.said = 7
	pair[0].send()
	is_true(await wait_for(func() -> bool: return pair[1].theirs.said == 7), "the letter still arrives")
	equal(pair[0]._desk.me, "phone1", "and it is the same phone:")


func test_a_server_that_hangs_up_is_called_again() -> void:
	_server.hangs_up = true
	var pair := await _pair()
	pair[1].mine.said = 3
	pair[1].send()
	is_true(await wait_for(func() -> bool: return pair[0].theirs.said == 3), "the letter arrives")


func test_silence_is_noticed() -> void:
	var pair := await _pair()
	_server.is_silent = true
	pair[0]._last_word = Time.get_ticks_msec() - 9000
	is_true(pair[0].silence() > 8.9, "nothing came for nine seconds")
	_server.is_silent = false


func test_strange_letters_are_left_alone() -> void:
	for text: String in ["", "x", "[]", "5", "{\"turns\": 3}", "{\"turns\": [5]}", "{\"turns\": [\"%s\"]}" % "x".repeat(50),
			"{}" + " ".repeat(7000)]:
		is_true(FarLetter.from_text(text) == null, "'%s' is no letter" % text.left(30))
	var letter := FarLetter.from_text("{\"turns\": [], \"number\": -4, \"said\": 1e30, \"left\": 9, \"deal\": 5}")
	equal([letter.number, letter.said, letter.left, letter.deal], [0, FarLetter.LARGEST, FarLetter.Left.TIRED_OF_WAITING, {}])


func test_names() -> void:
	equal(FarName.from_text("200").full(), "الكابتن ميشو")
	equal(FarName.from_text("312").full(), "الأسطى بطة")
	equal(FarName.from_text("999").face, 3, "whatever comes, it is somebody:")
	for text: Variant in [null, 5, "", "abc", "12", "-12"]:
		is_true(not FarName.from_text(text).full().is_empty(), "%s is somebody too" % text)
