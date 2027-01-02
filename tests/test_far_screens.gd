extends TestCase
## The telephone, the table with somebody far away, and the end of a match there.

const GAME := preload("res://game/game.tscn")
const PHONE := preload("res://game/online/phone_screen.tscn")
const At := PhoneScreen.At

var _server := FakeFirestore.new()


func _enter_tree() -> void:
	FarTable.pace = 0.05
	add_child(_server)
	FarService.address = _server.start()
	FarBook.file = "user://test_far.json"
	FarBook._book = FarBook.new()
	FarBook.ours().me = FarName.from_text("200")
	PhoneScreen.last_kind = 0
	HomeScreen._was_opened = true
	Progress._file = "user://test_far_screens.json"
	Progress.accounts = Accounts.new()
	Progress.street = Street.new()
	Progress.bookings = Bookings.new()
	for i in 10:
		Progress.stars["night-%d" % i] = 2


func _exit_tree() -> void:
	FarTable.pace = 1.0
	Sitting.pace = 1.0
	FarService.address = ""
	FarBook._book = null
	Progress.stars.clear()


func _phone() -> PhoneScreen:
	var phone: PhoneScreen = PHONE.instantiate()
	add_child(phone)
	return phone


func _text(screen: Control, of: String) -> String:
	return screen.get_node("%" + of).text


## Somebody on another phone.
func _stranger(kind := 0) -> FarTable:
	var table := FarTable.new(Firestore.new("test", "key", _server.address()))
	table.me = FarName.from_text("312")
	table.kind = kind
	add_child(table)
	return table


func test_a_table_for_a_friend() -> void:
	var phone := _phone()
	var lines := []
	phone.seated.connect(func(line: FarTable) -> void: lines.append(line))
	phone.get_node("%OpenTable").pressed.emit()
	is_true(phone.get_node("%Send").disabled, "there is no number to send yet")
	is_true(await wait_for(func() -> bool: return not phone.get_node("%Send").disabled), "now there is")
	var friend := _stranger()
	equal(await friend.sit(phone._line.number), FarTable.Trouble.NONE)
	is_true(await wait_for(func() -> bool: return lines.size() == 1), "the game goes on at the table")
	equal(_text(phone, "Waiting"), "الأسطى بطة وصلت!")
	lines[0].leave()


func test_closing_the_table_takes_it_away() -> void:
	var phone := _phone()
	phone._open_table()
	is_true(await wait_for(func() -> bool: return not phone.get_node("%Send").disabled), "it is open")
	equal(_server.documents.size(), 1)
	phone.go_back()
	equal(phone._at, At.DOOR)
	is_true(await wait_for(func() -> bool: return _server.documents.is_empty()), "it is gone")
	phone._open_table()
	is_true(await wait_for(func() -> bool: return _server.documents.size() == 1), "another one")
	phone.queue_free()
	is_true(await wait_for(func() -> bool: return _server.documents.is_empty()), "that goes with the screen, too")


func test_dialling() -> void:
	var friend := _stranger(1)
	await friend.open()
	var phone := _phone()
	var lines := []
	phone.seated.connect(func(line: FarTable) -> void: lines.append(line))
	phone._show_dial()
	for digit in friend.number:
		phone._dial(int(digit))
		phone._dial(7)
		equal(phone._dialled[-1], digit, "the dial must come back first:")
		is_true(await wait_for(func() -> bool: return not phone._is_turning), "it comes back")
	is_true(await wait_for(func() -> bool: return lines.size() == 1), "somebody answers")
	equal(_text(phone, "Word"), "الأسطى بطة ردّت! اتفضل اقعد.")
	equal(lines[0].kind, 1)
	lines[0].leave()


## The player reads who has answered. Going back then would leave the other one alone at the table.
func test_there_is_no_way_back_once_somebody_has_come() -> void:
	var friend := _stranger()
	await friend.open()
	var phone := _phone()
	var ways := []
	phone.left.connect(func() -> void: ways.append("left"))
	phone.seated.connect(func(line: FarTable) -> void: ways.append(line))
	phone._show_dial()
	phone._dialled = friend.number
	phone._ring()
	is_true(await wait_for(func() -> bool: return phone._is_answered), "somebody answers")
	phone.go_back()
	phone.go_back()
	is_true(await wait_for(func() -> bool: return not ways.is_empty()), "the game goes on")
	is_true(ways.size() == 1 and ways[0] is FarTable, "at the table: %s" % [ways])
	ways[0].leave()
	# And if the whole screen goes, so does the line.
	var other := _phone()
	await wait_for(func() -> bool: return friend.theirs.left != FarLetter.Left.NO)
	var second := _stranger()
	await second.open()
	other._show_dial()
	other._dialled = second.number
	other._ring()
	await wait_for(func() -> bool: return other._is_answered)
	other.queue_free()
	is_true(await wait_for(func() -> bool: return second.theirs.left == FarLetter.Left.STOOD_UP), "the other one is told")


func test_nobody_plays_on_with_somebody_who_left() -> void:
	var line := FarLine.new()
	add_child(line)
	line.matches = 1
	line.mine.wants = 2
	line.theirs.wants = 2
	is_true(line.is_agreed(), "both want to")
	line.theirs.left = FarLetter.Left.STOOD_UP
	is_true(not line.is_agreed(), "but one is gone")


func test_a_wrong_number_can_be_dialled_again() -> void:
	var phone := _phone()
	phone._show_dial()
	phone._dialled = "1234"
	phone._dial(5)
	is_true(await wait_for(func() -> bool: return _text(phone, "Word").begins_with("النمرة دي")), "nobody is there")
	phone.get_node("%Wipe").pressed.emit()
	equal(phone._dialled, "")
	equal(_text(phone, "Word"), "النمرة اللي صاحبك ادّهالك، خمس أرقام.")


func test_every_number_can_be_touched() -> void:
	var phone := _phone()
	phone._show_dial()
	phone._view.size = Vector2(508, 600)
	await get_tree().process_frame
	var seen := Rect2(Vector2.ZERO, phone._view.size)
	for digit in 10:
		var at := phone._view._camera.unproject_position(phone._view._phone.hole(digit))
		is_true(seen.has_point(at), "%d is at %s" % [digit, at])
		equal(phone._view._digit_at(at), digit)
		for other in digit:
			var away := at.distance_to(phone._view._camera.unproject_position(phone._view._phone.hole(other)))
			is_true(away > 40.0, "%d and %d are %d apart" % [digit, other, away])
	equal(phone._view._digit_at(Vector2(5, 5)), -1)


func test_without_internet_it_says_so() -> void:
	_server._server.stop()
	var phone := _phone()
	phone._seek()
	is_true(await wait_for(func() -> bool: return phone._at == At.DOOR), "back at the door")
	is_true(phone.get_node("%Trouble").visible, "and it says why")


func test_the_name_is_remembered() -> void:
	var phone := _phone()
	phone._show_names()
	phone._take_face(3)
	phone._step("title", -1)
	phone._step("name", 1)
	equal(FarBook.ours().me.full(), "الأستاذة سعاد")
	equal(_text(phone, "Title"), "الأستاذة")
	phone.go_back()
	equal(_text(phone, "Me"), "الأستاذة سعاد")
	FarBook._book = null
	equal(FarBook.ours().me.to_text(), "351", "the next day too:")


func test_the_score_between_two_is_kept() -> void:
	var book := FarBook.ours()
	book.write_down("one", true)
	book.write_down("one", true)
	equal(book.write_down("one", false), PackedInt32Array([2, 1]))
	for i in FarBook.MOST:
		book.write_down("phone %d" % i, true)
	equal(book.score_with("one"), PackedInt32Array([0, 0]), "the oldest one is forgotten:")
	FarBook._book = null
	equal(FarBook.ours().score_with("phone 5"), PackedInt32Array([1, 0]))


## Without a key there is nobody to call.
func test_the_way_to_the_phone() -> void:
	var corner: GamesScreen = load("res://game/tables/games_screen.tscn").instantiate()
	add_child(corner)
	corner._turn_to(TableRecords.DOMINO)
	is_true(corner.get_node("%Call").visible, "there is a telephone")
	corner._turn_to(TableRecords.TAWLA)
	is_true(not corner.get_node("%Call").visible, "but only for domino")
	FarService.address = ""
	corner._turn_to(TableRecords.DOMINO)
	equal(corner.get_node("%Call").visible, FarService.is_there(), "and only if somebody can answer:")


func test_through_the_whole_game() -> void:
	Sitting.pace = 0.0
	var game: Game = GAME.instantiate()
	add_child(game)
	game.show_games()
	game._screen.phone_opened.emit()
	is_true(game._screen is PhoneScreen, "at the telephone")
	game._screen._seek()
	await wait_for(func() -> bool: return game._screen._line and game._screen._line._is_open)
	game._screen._play_meanwhile()
	is_true(game._screen is TableScreen and game._screen is not FarTableScreen, "a match with somebody here until then")
	is_true(game._line.seconds_left() > FarTable.FOR_ANYBODY, "they wait longer now")
	var far := _stranger()
	await far.seek()
	is_true(await _comes(game, FarTableScreen), "somebody has come")
	await wait_for(func() -> bool: return not far.other_id.is_empty())
	var other := _table_of(far)
	is_true(await _comes(game, FarOverScreen, 60.0), "the match is played to its end")
	equal(Array(FarBook.ours().score_with(far._desk.me)).reduce(func(sum: int, part: int) -> int: return sum + part), 1, "it is written down:")
	equal(Progress.games.won.size() + Progress.games.lost.size(), 0, "but it brings nothing in the café:")
	var end: FarOverScreen = game._screen
	far.matches = 1
	far.want_more()
	is_true(await wait_for(func() -> bool: return end._about_them().ends_with("عشرة كمان.")), "the other one wants to go on")
	end.get_node("%Again").pressed.emit()
	is_true(await _comes(game, FarTableScreen), "another match")
	other.queue_free()
	far.stand_up()
	is_true(await _comes(game, FarOverScreen, 20.0), "the other one leaves")
	is_true(game._screen.is_won and game._screen.get_node("%Again").disabled, "so there is nobody to play with")
	game.go_back()
	is_true(game._screen is GamesScreen and game._line == null, "back in the corner")


func _comes(game: Game, screen: Script, patience := 5.0) -> bool:
	return await wait_for(func() -> bool: return is_instance_of(game._screen, screen), patience)


## The other phone, which plays by itself.
func _table_of(line: FarTable) -> SubViewport:
	var phone := SubViewport.new()
	phone.size = Vector2i(540, 960)
	phone.own_world_3d = true
	add_child(phone)
	var view := TableView.new()
	phone.add_child(view)
	var sitting := FarDominoSitting.new()
	sitting.view = view
	sitting.line = line
	view.add_child(sitting)
	sitting.play()
	return phone
