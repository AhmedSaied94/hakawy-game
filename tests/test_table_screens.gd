extends TestCase
## The corner of games, the end of a match, and the way there and back.

const GAME := preload("res://game/game.tscn")
const DOMINO := TableRecords.DOMINO
const TAWLA := TableRecords.TAWLA
const CARDS := TableRecords.CARDS


func _enter_tree() -> void:
	HomeScreen._was_opened = true
	GamesScreen.last = {"game": DOMINO, "kind": 0, "seats": 2}
	Progress._file = "user://test_table_screens.json"
	Progress.street = Street.new()
	Progress.bookings = Bookings.new()
	Progress.accounts = Accounts.new()
	Progress.games = TableRecords.new()
	Progress.money = 1000
	Progress.fame = 50
	_win(20)


func _exit_tree() -> void:
	Progress.games = TableRecords.new()
	Progress.stars.clear()


func _win(nights: int) -> void:
	Progress.stars.clear()
	for i in nights:
		Progress.stars["night-%d" % i] = 2


func _corner() -> GamesScreen:
	var corner: GamesScreen = load("res://game/tables/games_screen.tscn").instantiate()
	add_child(corner)
	return corner


func _table(game: String, kind := 0, seats := 2) -> TableScreen:
	var table: TableScreen = load("res://game/tables/table_screen.tscn").instantiate()
	table.game = game
	table.kind = kind
	table.seats = seats
	add_child(table)
	return table


## Ends a match at its table and goes on to the last screen.
func _over(game: String, is_won: bool, kind := 0, seats := 2) -> MatchOverScreen:
	var table := _table(game, kind, seats)
	table.sitting.decided.emit(is_won)
	table.queue_free()
	var screen: MatchOverScreen = load("res://game/tables/match_over_screen.tscn").instantiate()
	screen.game = game
	screen.kind = kind
	screen.seats = seats
	screen.is_won = is_won
	screen.score = [104, 88]
	screen.prize = table._prize
	add_child(screen)
	return screen


func _text(screen: Control, of: String) -> String:
	return screen.get_node("%" + of).text


func test_a_game_opens_after_enough_nights() -> void:
	_win(5)
	var corner := _corner()
	is_true(not corner.get_node("%Play").disabled and corner.get_node("%Talk").visible, "domino is open")
	corner._turn_to(TAWLA)
	is_true(corner.get_node("%Play").disabled, "tawla is not")
	equal(_text(corner, "Play"), "اكسب 3 ليالي كمان")
	is_true(not corner.get_node("%Talk").visible, "nobody asks the player to play")
	equal(Progress.games.seen, {DOMINO: 1} as Dictionary[String, int], "only what is open was seen:")


func test_the_player_chooses_a_table() -> void:
	var corner := _corner()
	var chosen := []
	corner.chosen.connect(func(game: String, kind: int, seats: int) -> void: chosen.append([game, kind, seats]))
	corner.get_node("%Four").pressed.emit()
	corner._pick(1)
	corner.get_node("%Play").pressed.emit()
	corner._turn_to(TAWLA)
	is_true(not corner.get_node("%Seats").visible, "only domino is for four or two")
	equal(corner.get_node("%Kinds").get_child_count(), 3)
	corner._pick(2)
	corner.get_node("%Play").pressed.emit()
	corner._turn_to(CARDS)
	corner._pick(TableScreen.SHAYEB)
	corner.get_node("%Play").pressed.emit()
	equal(chosen, [[DOMINO, 1, 4], [TAWLA, 2, 2], [CARDS, 1, 4]])
	corner.free()
	corner = _corner()
	equal([corner._game, corner._kind], [CARDS, 1], "it remembers:")


func test_a_match_that_waits_goes_on() -> void:
	Progress.games.keep(TAWLA, {"kind": 1, "seats": 2, "mine": 2, "theirs": 1, "starter": 0, "carried": 0})
	var corner := _corner()
	equal(_text(corner, "Play"), "اقعد العب")
	corner._turn_to(TAWLA, 1)
	equal(_text(corner, "Play"), "كمّل العشرة: 2 - 1")


func test_the_record_speaks_to_a_man_and_a_woman() -> void:
	Progress.games.won = {DOMINO: 4, CARDS: 2}
	Progress.games.lost = {DOMINO: 6}
	var corner := _corner()
	equal(_text(corner, "Record"), "كسبته 4، وكسبك 6")
	corner._turn_to(CARDS)
	equal(_text(corner, "Record"), "كسبتها 2، وكسبتك 0")


func test_the_first_win_of_an_evening_is_paid() -> void:
	Progress.street.evenings = 21
	var screen := _over(DOMINO, true)
	equal(Progress.money, 1000 + TableRecords.FIRST_WIN)
	equal(_text(screen, "Heading"), "كسبت العشرة!")
	is_true("100 ج" in _text(screen, "Prize") and "ختم الدومينو" in _text(screen, "Prize"), _text(screen, "Prize"))
	equal([_text(screen, "MySum"), _text(screen, "TheirSum")], ["104", "88"])
	screen.free()
	screen = _over(DOMINO, true)
	equal(Progress.money, 1000 + TableRecords.FIRST_WIN, "only once:")
	is_true(not _text(screen, "Prize").is_empty(), "the player reads why")


func test_all_three_bring_the_cup() -> void:
	for game: String in [DOMINO, TAWLA]:
		_over(game, true).free()
	var money := Progress.money
	var screen := _over(CARDS, true)
	equal(Progress.games.cups.size(), 1)
	is_true("كاس القاهرة" in _text(screen, "Prize"), _text(screen, "Prize"))
	equal(Progress.money, money + TableRecords.MONEY_OF_CUP)
	equal(Progress.fame, 50 + TableRecords.FAME_OF_CUP)
	# There is no other place yet.
	var corner := _corner()
	equal(_text(corner, "CupName"), "كل الكاسات عندك!")
	screen.free()
	screen = _over(CARDS, true)
	is_true(not _text(screen, "Prize").is_empty(), "a win without a cup to win")


func test_losing_costs_nothing() -> void:
	var screen := _over(TAWLA, false)
	equal([Progress.money, Progress.fame], [1000, 50])
	equal(_text(screen, "Heading"), "راحت عليك")
	equal(Progress.games.lost.get(TAWLA), 1)


func test_the_old_king_is_only_for_fun() -> void:
	var screen := _over(CARDS, true, TableScreen.SHAYEB, 4)
	equal([Progress.money, Progress.games.stamps.size()], [1000, 0])
	is_true(not screen.get_node("%Board").visible, "there is no score")
	equal(Progress.games.won.get(CARDS), 1)


func test_every_line_at_the_table_is_recorded() -> void:
	for who: String in TableTalk.LINES:
		for lines: Array in TableTalk.LINES[who].values():
			for words: String in lines:
				is_true(Content.line(who, words) != null, "%s: %s" % [who, words])


func test_the_way_to_the_table_and_back() -> void:
	_win(2)
	var game: Game = GAME.instantiate()
	add_child(game)
	var games: Button = game._screen.get_node("%Games")
	is_true(games.disabled, "nobody plays after two nights")
	_win(3)
	game._screen.refresh()
	Progress.changed.emit()
	is_true(not games.disabled and games.get_node("News").visible, "after the third somebody does")
	games.pressed.emit()
	is_true(game._screen is GamesScreen and game._wall.visible, "the corner")
	equal(Sounds._place, "table")
	is_true(Progress.games.news(3).is_empty(), "the player knows it now")
	game._screen.get_node("%Play").pressed.emit()
	is_true(game._screen is TableScreen and not game._wall.visible, "a table")
	game._screen.get_node("%Help").pressed.emit()
	game.go_back()
	is_true(game._screen is TableScreen and not game._screen.get_node("%HelpOver").visible, "back closes the rules first")
	game.go_back()
	is_true(game._screen is GamesScreen, "then the player stands up")
	game.go_back()
	is_true(game._screen is HomeScreen, "and goes home")
	equal(Sounds._place, "map")


func test_a_match_ends_on_its_own_screen() -> void:
	var game: Game = GAME.instantiate()
	add_child(game)
	game.show_table(DOMINO, 1, 4)
	var table: TableScreen = game._screen
	table.sitting.scored.emit(105, 60)
	table.sitting.round_ended.emit()
	table.sitting.decided.emit(true)
	equal([Progress.games.won.get(DOMINO), Progress.money], [1, 1000 + TableRecords.FIRST_WIN], "it counts before it is shown:")
	is_true(Progress.games.match_of(DOMINO, 1, 4).is_empty(), "and nothing waits anymore")
	table.sitting.finished.emit(true)
	equal(Progress.games.won.get(DOMINO), 1, "only once:")
	var over: MatchOverScreen = game._screen
	equal([over.game, over.kind, over.seats, over.is_won, over.score], [DOMINO, 1, 4, true, PackedInt32Array([105, 60])])
	over.get_node("%Again").pressed.emit()
	is_true(game._screen is TableScreen and game._screen.seats == 4, "the same again")
	game._screen.sitting.finished.emit(false)
	game.go_back()
	is_true(game._screen is GamesScreen, "or back to the corner")


func test_the_score_is_kept_after_every_round() -> void:
	var table := _table(TAWLA)
	await wait_for(func() -> bool: return table.sitting.game != null)
	table.sitting.round_ended.emit()
	is_true(not Progress.games.match_of(TAWLA, 0, 2).is_empty(), "it can go on")
	is_true(Progress.games.match_of(TAWLA, 1, 2).is_empty(), "but not as another kind")


## A table where somebody has played already.
func _busy_table(game: String, kind := 0, seats := 2) -> TableScreen:
	var table := _table(game, kind, seats)
	await wait_for(func() -> bool: return table.sitting.table_game() != null)
	table.sitting._has_begun = true
	return table


func test_leaving_a_round_asks_first() -> void:
	Progress.games.keep(DOMINO, {"kind": 0, "seats": 2, "mine": 30, "theirs": 40, "starter": 0, "carried": 0})
	var table := await _busy_table(DOMINO)
	var left := [0]
	table.left.connect(func() -> void: left[0] += 1)
	var over: Control = table.get_node("%LeaveOver")
	table.get_node("%Leave").pressed.emit()
	is_true(over.visible and left[0] == 0, "the player is asked")
	var points: int = Domino.pips(table.sitting.game.hands[0])
	is_true(str(points) in _text(table, "LeaveNote"), _text(table, "LeaveNote"))
	table.get_node("%Stay").pressed.emit()
	is_true(not over.visible and table.sitting.is_in_a_round(), "and plays on")
	table.go_back()
	is_true(over.visible, "the back button asks too")
	table.go_back()
	is_true(not over.visible and left[0] == 0, "and takes the question away")
	table.go_back()
	table.get_node("%StandUp").pressed.emit()
	equal(left[0], 1)
	var kept := Progress.games.match_of(DOMINO, 0, 2)
	equal([kept.mine, kept.theirs, kept.starter], [30, 40 + points, 1], "the round went to the other one:")


func test_leaving_can_lose_the_match() -> void:
	Progress.games.keep(TAWLA, {"kind": 0, "seats": 2, "mine": 2, "theirs": 2, "starter": 0, "carried": 0})
	var table := await _busy_table(TAWLA)
	table.go_back()
	is_true("العشرة تخلص" in _text(table, "LeaveNote"), _text(table, "LeaveNote"))
	is_true("نقطة واحدة" in _text(table, "LeaveNote"), _text(table, "LeaveNote"))
	# While the player thinks, the other one brings the last piece home.
	var theirs: PackedInt32Array = table.sitting.game.pieces[1]
	theirs.fill(0)
	theirs[1] = Tawla.PIECES
	table.sitting.game.pieces[1] = theirs
	table.sitting.scored.emit(2, 2)
	is_true("نقطتين" in _text(table, "LeaveNote"), _text(table, "LeaveNote"))
	table.get_node("%StandUp").pressed.emit()
	equal(Progress.games.lost.get(TAWLA), 1)
	is_true(Progress.games.match_of(TAWLA, 0, 2).is_empty(), "nothing waits anymore")
	equal(Progress.money, 1000)


func test_every_game_says_what_leaving_costs() -> void:
	for choice: Array in [[DOMINO, 0, 2], [DOMINO, 1, 4], [TAWLA, 2, 2], [CARDS, 0, 2], [CARDS, TableScreen.SHAYEB, 4]]:
		var table := await _busy_table(choice[0], choice[1], choice[2])
		table.go_back()
		is_true(table.get_node("%LeaveOver").visible and "الدور" in _text(table, "LeaveNote"), str(choice))
		table.sitting.stand_up()
		is_true(not table.get_node("%LeaveOver").visible, "the question goes when the round is over")
		table.queue_free()
		await get_tree().process_frame
