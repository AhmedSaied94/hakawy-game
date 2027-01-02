class_name Game
extends Control
## Moves between the home screen, the map, the shop, the street, the books, the games, a night's story and its
## shift, and the big nights.

const HOME := preload("res://game/home/home_screen.tscn")
const MAP := preload("res://game/map_screen.tscn")
const SHOP := preload("res://game/shop_screen.tscn")
const STORY := preload("res://game/story_screen.tscn")
const SHIFT := preload("res://game/shift_screen.tscn")
const CARD := preload("res://game/street/card_screen.tscn")
const STREET := preload("res://game/street/street_screen.tscn")
const PREPARE := preload("res://game/party/prepare_screen.tscn")
const PAUSE := preload("res://game/pause_screen.tscn")
const RADIO := preload("res://game/radio/radio_screen.tscn")
const LEDGER := preload("res://game/books/ledger_screen.tscn")
const PAYDAY := preload("res://game/books/payday_screen.tscn")
const WEEK := preload("res://game/books/week_screen.tscn")
const STOCK := preload("res://game/books/stock_screen.tscn")
const GAMES := preload("res://game/tables/games_screen.tscn")
const TABLE := preload("res://game/tables/table_screen.tscn")
const MATCH_OVER := preload("res://game/tables/match_over_screen.tscn")
const PHONE := preload("res://game/online/phone_screen.tscn")
const FAR_TABLE := preload("res://game/online/far_table_screen.tscn")
const FAR_OVER := preload("res://game/online/far_over_screen.tscn")
## Seconds until the old man at the coals says welcome.
const UNTIL_WELCOME := 3.6

var _screen: Control
## The shop and the street lead back to where they were opened: the home screen or the map.
var _is_on_map := false
var _settings: PauseScreen
var _radio: RadioScreen
## The line to somebody far away, as long as there is one.
var _line: FarTable

@onready var _wall: Control = %Wall


func _ready() -> void:
	# Packs that arrive while the player looks at the home screen or the map are put to use right away.
	Content.downloader.arrived.connect(func(_pack: PackInfo) -> void: _use_new_packs())
	# The shutter rolls up first, even if somebody is waiting already.
	_open_home()
	Sounds.go_to("map")
	if _screen.is_opening():
		_screen.opened.connect(show_home, CONNECT_ONE_SHOT)
	else:
		show_home()
	get_tree().create_timer(UNTIL_WELCOME).timeout.connect(_welcome)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			go_back()
		NOTIFICATION_APPLICATION_PAUSED:
			# The player answers a call. Nobody should walk out of the café meanwhile.
			if _screen is ShiftScreen:
				_screen.pause()


func _welcome() -> void:
	var sayings := Content.sayings("coal", "intro")
	if sayings and _screen is HomeScreen:
		Sounds.speech.say(sayings[0], "coal")


## The back button of the phone: one step back, and out of the game from the home screen. A card
## and a payday wait until the game is opened again.
func go_back() -> void:
	if _radio:
		_close_radio()
	elif _settings:
		_close_settings()
	elif _screen is ShiftScreen or _screen is TableScreen or _screen is PhoneScreen:
		_screen.go_back()
	elif _screen is HomeScreen or _screen is CardScreen or _screen is PaydayScreen:
		get_tree().quit()
	elif _screen is MapScreen:
		show_home()
	elif _screen is MatchOverScreen:
		show_games()
	else:
		_return()


func show_settings() -> void:
	if _settings == null:
		_settings = PAUSE.instantiate()
		add_child(_settings)
		_settings.resumed.connect(_close_settings)
		_settings.radio_opened.connect(show_radio)


func _close_settings() -> void:
	_settings.queue_free()
	_settings = null


## Lies over the home screen or the map.
func show_radio() -> void:
	if _radio == null:
		_radio = RADIO.instantiate()
		add_child(_radio)
		_radio.left.connect(_close_radio)
		Sounds.go_to("radio")


func _close_radio() -> void:
	_radio.queue_free()
	_radio = null
	Sounds.go_to("map")


func show_home() -> void:
	_is_on_map = false
	if _screen is not HomeScreen or Progress.accounts.is_payday() or _next_card():
		_return()
	else:
		_use_new_packs()


func show_map() -> void:
	_is_on_map = true
	_return()


## Back to the home screen or the map, unless it is payday, or something happened in the street
## that the player should hear about first.
func _return() -> void:
	if Progress.accounts.is_payday():
		show_payday()
		return
	var card := _next_card()
	if card:
		show_card(card)
	elif _is_on_map:
		_open_map()
	else:
		_open_home()
	Sounds.go_to("card" if card else "map")
	_use_new_packs()


func _open_home() -> void:
	var home: HomeScreen = HOME.instantiate()
	_show(home)
	home.night_chosen.connect(show_story)
	home.map_opened.connect(show_map)
	home.shop_opened.connect(show_shop)
	home.street_opened.connect(show_street)
	home.party_opened.connect(show_party)
	home.settings_opened.connect(show_settings)
	home.radio_opened.connect(show_radio)
	home.ledger_opened.connect(show_ledger)
	home.games_opened.connect(show_games)


func _open_map() -> void:
	var map: MapScreen = MAP.instantiate()
	_show(map)
	map.night_chosen.connect(show_story)
	map.home_opened.connect(show_home)
	map.shop_opened.connect(show_shop)
	map.settings_opened.connect(show_settings)
	map.street_opened.connect(show_street)


## One card an evening: first the books, then what happens in the street. Whoever wants to book
## waits for a quiet evening.
func _next_card() -> EveningCard:
	var street := Progress.street
	Progress.bookings.check(Content.all)
	var card: EveningCard = null
	if street.last_card < street.evenings:
		card = Progress.accounts.next_card(Content.all, Progress.stars.size(), street.evenings, Progress.upgrades)
	if card == null:
		card = street.next_card(Content.all, Progress.stars.size())
	if card or street.last_card >= street.evenings:
		return card
	return Progress.bookings.next_card(Content.all, Progress.stars.size(), street.evenings, Progress.fame)


func show_shop() -> void:
	var shop: ShopScreen = SHOP.instantiate()
	_show(shop)
	shop.left.connect(_return)


func show_street() -> void:
	var street: StreetScreen = STREET.instantiate()
	_show(street)
	street.left.connect(_return)
	Sounds.open_cafe(true, false)
	Sounds.go_to("street")


## Everybody gets what is theirs, and the week is closed.
func show_payday() -> void:
	Sounds.go_to("card")
	var screen: PaydayScreen = PAYDAY.instantiate()
	_show(screen)
	screen.closed.connect(_show_week)


func _show_week(statement: Payday.Statement) -> void:
	var screen: WeekScreen = WEEK.instantiate()
	screen.statement = statement
	_show(screen)
	screen.left.connect(_return)


## [param page] is the one to open first: a chapter of [Accounts], or this week.
func show_ledger(page := LedgerScreen.WEEK) -> void:
	var ledger: LedgerScreen = LEDGER.instantiate()
	ledger.page = page
	_show(ledger)
	ledger.left.connect(_return)
	ledger.stock_opened.connect(show_stock)


func show_stock() -> void:
	var stock: StockScreen = STOCK.instantiate()
	stock.night = Content.night(Journey.next_night())
	_show(stock)
	stock.left.connect(_return)


## The corner where somebody waits for the player with a game.
func show_games() -> void:
	_hang_up()
	var corner: GamesScreen = GAMES.instantiate()
	_show(corner)
	corner.left.connect(_return)
	corner.chosen.connect(show_table)
	corner.phone_opened.connect(show_phone)
	Sounds.open_cafe(true, false)
	Sounds.go_to("table")


func show_table(game: String, kind: int, seats: int) -> void:
	var table: TableScreen = TABLE.instantiate()
	table.game = game
	table.kind = kind
	table.seats = seats
	_show(table)
	table.left.connect(show_games)
	table.over.connect(_show_match_over.bind(game, kind, seats))


func _show_match_over(is_won: bool, score: PackedInt32Array, prize: TableRecords.Prize, game: String, kind: int, seats: int) -> void:
	var screen: MatchOverScreen = MATCH_OVER.instantiate()
	screen.game = game
	screen.kind = kind
	screen.seats = seats
	screen.is_won = is_won
	screen.score = score
	screen.prize = prize
	_show(screen)
	screen.left.connect(show_games)
	screen.again.connect(show_table.bind(game, kind, seats))


## The telephone, to play with somebody far away.
func show_phone() -> void:
	var phone: PhoneScreen = PHONE.instantiate()
	_show(phone)
	phone.left.connect(show_games)
	phone.seated.connect(show_far_table)
	phone.meanwhile.connect(_play_meanwhile)


## A match with somebody of the café, until somebody far away sits down.
func _play_meanwhile(line: FarTable) -> void:
	show_table(TableRecords.DOMINO, line.kind, GamesScreen.ALONE)
	_line = line
	line.wait_longer()
	line.seated.connect(show_far_table.bind(line), CONNECT_ONE_SHOT)


func show_far_table(line: FarTable) -> void:
	_line = line
	var table: FarTableScreen = FAR_TABLE.instantiate()
	table.line = line
	table.kind = line.kind
	_show(table)
	table.left.connect(show_games)
	table.over.connect(_show_far_over.bind(line))


func _show_far_over(is_won: bool, score: PackedInt32Array, _prize: TableRecords.Prize, line: FarTable) -> void:
	var screen: FarOverScreen = FAR_OVER.instantiate()
	screen.line = line
	screen.is_won = is_won
	screen.score = score
	_show(screen)
	screen.left.connect(show_games)
	screen.again.connect(show_far_table.bind(line), CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _hang_up() -> void:
	if _line:
		_line.leave()
		_line = null


func show_card(card: EveningCard) -> void:
	var screen: CardScreen = CARD.instantiate()
	screen.card = card
	_show(screen)
	Sounds.open_cafe(true, false)
	Sounds.go_to("card")
	if card.is_booking():
		screen.left.connect(show_party)
		return
	if card.is_chapter():
		screen.left.connect(_show_chapter.bind(card.about_what()))
		return
	# The rival is new here. Show the player what it is about.
	var is_first_move := card.is_move() and Progress.street.answers.is_empty()
	screen.left.connect(show_street if is_first_move else _return)


## The player has read about a new chapter of the books. There it is.
func _show_chapter(chapter: String) -> void:
	if chapter == Accounts.STOCK and Progress.accounts.counts(chapter):
		show_stock()
	else:
		show_ledger(LedgerScreen.page_of(chapter))


## The big night that was agreed on: first it is prepared, then it is held.
func show_party() -> void:
	Progress.bookings.check(Content.all)
	var plan := Progress.bookings.plan
	if plan == null or Progress.accounts.is_payday():
		_return()
	elif plan.is_ready:
		_hold_party(plan)
	else:
		var screen: PrepareScreen = PREPARE.instantiate()
		screen.plan = plan
		_show(screen)
		Sounds.go_to("map")
		screen.left.connect(_return)
		screen.agreed.connect(show_party)


func _hold_party(plan: PartyPlan) -> void:
	var screen: ShiftScreen = SHIFT.instantiate()
	# It is as busy as the newest night the player can manage.
	screen.night = Content.night(Journey.newest_won_night())
	screen.plan = plan
	_show(screen)
	Sounds.open_party(PartySounds.song_of(plan.id))
	Sounds.go_to("shift")
	screen.left.connect(show_home)
	screen.again.connect(show_party)


func show_story(night_id: String) -> void:
	if Progress.accounts.is_payday():
		# Nobody works before they got their money.
		_return()
		return
	var story: StoryScreen = STORY.instantiate()
	story.night = Content.night(night_id)
	_show(story)
	Sounds.open_cafe(story.night.time == "night", story.night.get("mood", "") == "party")
	Sounds.go_to("story")
	story.left.connect(_return)
	story.finished.connect(show_shift.bind(night_id))


func show_shift(choice: int, night_id: String) -> void:
	var screen: ShiftScreen = SHIFT.instantiate()
	screen.night = Content.night(night_id)
	screen.choice = choice
	_show(screen)
	Sounds.go_to("shift")
	screen.left.connect(show_map)
	screen.again.connect(show_story.bind(night_id))


func _show(screen: Control) -> void:
	if _screen:
		_screen.queue_free()
	_screen = screen
	# The café, a table in it, the home screen and the map are places of their own. Every other screen
	# hangs on the old wall.
	var is_place := screen is ShiftScreen or screen is TableScreen or screen is HomeScreen or screen is MapScreen
	_wall.visible = not is_place
	add_child(screen)


## Never in the middle of a night: its people and drinks must not change under it.
func _use_new_packs() -> void:
	# Reading them takes a moment, and the shutter should not stop half way.
	var is_free: bool = _screen is MapScreen or (_screen is HomeScreen and not _screen.is_opening())
	if is_free and Content.has_news():
		Content.reload()
