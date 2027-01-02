extends TestCase
## What the player has yet to win hangs in the dock with a padlock, and says how long it takes.

const HOME := "res://game/home/home_screen.tscn"
const MAP := "res://game/map_screen.tscn"


func _enter_tree() -> void:
	Progress._file = "user://test_padlock.json"
	Progress.seen.clear()
	Progress.bookings.plan = null
	Progress.accounts = Accounts.new()
	HomeScreen._was_opened = true


func _after(nights: int, path := HOME) -> Control:
	Progress.stars.clear()
	for i in nights:
		Progress.stars["night-%d" % i] = 1
	var screen: Control = load(path).instantiate()
	add_child(screen)
	return screen


func _lock(screen: Control, button: String) -> Padlock:
	return screen.get_node("%" + button).get_node("Lock")


func _tap(lock: Padlock) -> void:
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	lock.gui_input.emit(tap)


func test_a_new_player_sees_everything_that_will_come() -> void:
	var home := _after(0)
	for pair: Array in [["Street", "بعد 7 ليالي"], ["Ledger", "بعد 6 ليالي"], ["Games", "بعد 3 ليالي"]]:
		var button: Button = home.get_node("%" + pair[0])
		is_true(button.visible and button.disabled, "%s is there, and closed" % pair[0])
		var lock := _lock(home, pair[0])
		is_true(lock.visible and not button.get_node("News").visible, "only the padlock hangs on it")
		equal(lock.words(), pair[1])
	for name: String in ["Map", "Shop", "Radio"]:
		is_true(not (home.get_node("%" + name) as Button).disabled, "%s is open" % name)
	home.free()


func test_it_counts_down() -> void:
	for pair: Array in [[1, "بعد ليلتين"], [2, "بعد ليلة"]]:
		var home := _after(pair[0])
		equal(_lock(home, "Games").words(), pair[1])
		home.free()


func test_it_is_gone_when_enough_was_won() -> void:
	var home := _after(3)
	var games: Button = home.get_node("%Games")
	is_true(not games.disabled and not _lock(home, "Games").visible, "the games are open")
	is_true(games.get_node("News").visible, "and new")
	is_true(home.get_node("%Street").disabled, "the street is not")
	home.free()


func test_it_goes_while_the_screen_is_open() -> void:
	var home := _after(2)
	Progress.stars["night-2"] = 1
	Progress.changed.emit()
	is_true(not home.get_node("%Games").disabled and not _lock(home, "Games").visible, "open at once")
	home.free()


func test_the_ledger_opens_once_the_player_has_read_about_it() -> void:
	var home := _after(9)
	equal(_lock(home, "Ledger").words(), "بعد ليلة")
	Progress.accounts.chapters[Accounts.WAGES] = 1
	Progress.changed.emit()
	is_true(not home.get_node("%Ledger").disabled, "now it is open")
	home.free()


func test_a_new_pack_can_change_it() -> void:
	var map := _after(5, MAP)
	var street := Content.all.street
	Content.all.street = street.merged({"after": 5}, true)
	Content.changed.emit()
	is_true(not map.get_node("%Street").disabled and map.get_node("%Street/News").visible, "open at once")
	Content.all.street = street
	map.free()


func test_without_accounts_there_is_no_ledger() -> void:
	var accounts := Content.all.accounts
	Content.all.accounts = {}
	var home := _after(0)
	is_true(not home.get_node("%Ledger").visible, "nothing to open")
	Content.all.accounts = accounts
	home.free()


func test_a_tap_only_rattles_it() -> void:
	var home := _after(0)
	var opened := [0]
	home.games_opened.connect(func() -> void: opened[0] += 1)
	var lock := _lock(home, "Games")
	_tap(lock)
	is_true(lock.is_rattling(), "it swings")
	_tap(lock)
	equal(opened[0], 0)
	home.free()


func test_the_street_on_the_map_has_one_too() -> void:
	var map := _after(0, MAP)
	is_true(map.get_node("%Street").visible and map.get_node("%Street").disabled, "closed")
	equal(_lock(map, "Street").words(), "بعد 7 ليالي")
	map.free()
	map = _after(7, MAP)
	is_true(not map.get_node("%Street").disabled and not _lock(map, "Street").visible, "open")
	map.free()


func test_games_that_are_closed_have_one_on_their_tab() -> void:
	var corner: GamesScreen = _after(3, "res://game/tables/games_screen.tscn")
	is_true(corner._tabs[TableRecords.DOMINO].icon == null, "domino is open")
	for game: String in [TableRecords.TAWLA, TableRecords.CARDS]:
		is_true(corner._tabs[game].icon == Padlock.PICTURE, "%s is not" % game)
	corner.free()
