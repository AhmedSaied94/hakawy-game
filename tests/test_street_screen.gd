extends TestCase
## The street with both cafés, the cards between two nights, and the way to them.

var _rival: Dictionary = Content.all.street


func _enter_tree() -> void:
	Progress._file = "user://test_street_screen.json"
	for list: Dictionary in [Progress.stars, Progress.upgrades, Progress.seen, Progress.hidden]:
		list.clear()
	Progress.street = Street.new()
	Progress.accounts = read_books()
	Progress.money = 1000
	Progress.fame = 0
	Progress.cafe_name = ""


func _win(count: int) -> void:
	for id in Content.all.all_nights().slice(0, count):
		Progress.stars[id] = 2


func _card_screen(card: EveningCard) -> CardScreen:
	var screen: CardScreen = load("res://game/street/card_screen.tscn").instantiate()
	screen.card = card
	add_child(screen)
	return screen


func _street_screen() -> StreetScreen:
	var screen: StreetScreen = load("res://game/street/street_screen.tscn").instantiate()
	add_child(screen)
	return screen


func _press(screen: TalkScreen, number := 0) -> void:
	(screen._buttons.get_child(number) as Button).pressed.emit()


func _game() -> Game:
	# The shutter is up already.
	HomeScreen._was_opened = true
	var game: Game = load("res://game/game.tscn").instantiate()
	add_child(game)
	return game


func test_there_is_a_way_to_the_street_once_he_is_there() -> void:
	for pair: Array in [[6, false], [7, true]]:
		Progress.stars.clear()
		_win(pair[0])
		for path: String in ["res://game/home/home_screen.tscn", "res://game/map_screen.tscn"]:
			var screen: Control = load(path).instantiate()
			add_child(screen)
			equal(not screen.get_node("%Street").disabled, pair[1], "%s after %d nights:" % [screen.name, pair[0]])
			screen.free()


func test_he_introduces_himself_and_then_the_street_opens() -> void:
	_win(7)
	var game := _game()
	is_true(game._screen is CardScreen, "he comes in first")
	var screen: CardScreen = game._screen
	equal(screen.card.key, "move/arrival")
	screen._decide()
	_press(screen, 1)
	equal(Progress.street.answers, {"arrival": 2} as Dictionary[String, int], "the answer is kept at once:")
	_press(screen)
	is_true(game._screen is StreetScreen, "then the player sees what it is about")
	(game._screen as StreetScreen).left.emit()
	is_true(game._screen is HomeScreen, "and gets home")


func test_all_lines_are_read_before_the_choice() -> void:
	_win(7)
	var card := Progress.street.next_card(Content.all, 7)
	var screen := _card_screen(card)
	for i in card.talk.size():
		equal(screen._words.text, card.talk[i][1], "line %d:" % i)
		equal(screen._buttons.get_child_count(), 1, "only going on:")
		_press(screen)
	equal(screen._words.text, card.question)
	equal(screen._buttons.get_child_count(), card.choices.size(), "the answers:")


func test_what_is_too_dear_cannot_be_chosen() -> void:
	_win(7)
	Progress.money = 10
	var screen := _card_screen(Progress.street.next_card(Content.all, 7))
	screen._decide()
	is_true((screen._buttons.get_child(0) as Button).disabled, "30 pounds are not there")
	is_true(not (screen._buttons.get_child(1) as Button).disabled, "the other one is free")


func test_a_result_from_back_then() -> void:
	Progress.street.due["night/cairo-01/0"] = 1
	Progress.street.evenings = 3
	var card := Progress.street.next_card(Content.all, 3)
	var screen := _card_screen(card)
	is_true(screen.get_node("%Goal").text.contains(Content.night("cairo-01").choices[0].text), "it says what it came of")
	var is_left := [false]
	screen.left.connect(func() -> void: is_left[0] = true)
	equal(Progress.money, 1000, "nothing before it is read:")
	_press(screen)
	equal(Progress.money, 1040, "then the money comes:")
	is_true(is_left[0], "and the screen closes")
	is_true(Progress.street.due.is_empty(), "once")


func test_the_sum_of_an_answer() -> void:
	equal(CardScreen.sum_up({}), "")
	var sum := CardScreen.sum_up({"money": -30.0, "fame": 3.0, "street": -4.0})
	for part: String in ["-30", "+3", "+4"]:
		is_true(sum.contains(part), "%s in %s" % [part, sum])


func test_a_trick_moves_guests() -> void:
	_win(7)
	var screen := _street_screen()
	equal(screen.get_node("%Tricks").get_child_count(), _rival.tricks.size(), "tricks:")
	var ours := screen._view._guests._is_ours.count(true)
	(screen.get_node("%Tricks").get_child(2) as TrickRow).played.emit()
	equal(Progress.street.share, Street.START - int(_rival.tricks[2].pull), "his part:")
	is_true(screen._view._guests._is_ours.count(true) > ours, "somebody gets up")
	for row: TrickRow in screen.get_node("%Tricks").get_children():
		is_true((row.get_node("%Play") as Button).disabled, "one trick an evening")


func test_who_changes_sides_sits_down_on_the_other_one() -> void:
	var names := PackedStringArray(_rival.guests)
	Content.prepare_people(names)
	for name in names:
		Content.person_model(name)
	var guests := StreetGuests.new(names, 2)
	add_child(guests)
	guests.set_process(false)
	guests._process(0.1)
	var person: Person3D = guests._patrons[2].person
	is_true(person.position.x < 0.0 and guests._patrons[2].is_seated(), "sits at his tables")
	guests.show_ours(3)
	for i in 400:
		guests._process(0.05)
	is_true(person.position.x > 0.0 and guests._patrons[2].is_seated(), "and now at ours: %s" % person.position)
	equal(guests._patrons[2].person, person, "the same person:")


func test_nobody_sits_on_a_taken_chair() -> void:
	var names := PackedStringArray(_rival.guests)
	for name in names:
		Content.person_model(name)
	for ours in 7:
		var guests := StreetGuests.new(names, ours)
		add_child(guests)
		guests._process(0.1)
		var seats := {}
		for patron in guests._patrons:
			seats[patron.person.position.snappedf(0.01)] = 1
		equal(seats.size(), names.size(), "chairs with %d of ours:" % ours)
		guests.free()


func test_a_body_that_cannot_be_read_leaves_a_chair_empty() -> void:
	var names := PackedStringArray(_rival.guests)
	names[1] = "nobody"
	for name in names:
		Content.person_model(name)
	var guests := StreetGuests.new(names, 3)
	add_child(guests)
	for i in 3:
		guests._process(0.1)
	equal(guests._patrons.count(null), 1, "one chair:")
	guests.show_ours(0)
	guests._process(0.1)
	equal(guests.get_child_count(), names.size() - 1, "all others came:")


func test_the_guests_are_divided_like_the_street() -> void:
	for pair: Array in [[100, 0], [60, 2], [50, 3], [20, 5], [0, 6]]:
		equal(StreetGuests.count_of(pair[0]), pair[1], "with %d%% his:" % pair[0])


func test_he_shows_the_flag_when_nobody_is_left() -> void:
	_win(20)
	Progress.street.share = 10
	var screen := _street_screen()
	is_true(not screen._view._flag.visible, "not yet")
	(screen.get_node("%Tricks").get_child(1) as TrickRow).played.emit()
	is_true(screen._view._flag.visible, "now")
	screen.free()
	var game := _game()
	equal((game._screen as CardScreen).card.key, Street.BEATEN, "and he comes over at once:")


func test_the_back_button_leads_out_of_the_street() -> void:
	_win(7)
	Progress.street.last_card = 0
	var game := _game()
	is_true(game._screen is HomeScreen, "one card an evening")
	for place: Array in [[game.show_home, HomeScreen], [game.show_map, MapScreen]]:
		place[0].call()
		game.show_street()
		game.go_back()
		is_true(is_instance_of(game._screen, place[1]), "back where the player was")
