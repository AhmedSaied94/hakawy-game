class_name Game
extends Control
## Moves between the map, the shop, the street, a night's story and its shift, and the big nights.

const MAP := preload("res://game/map_screen.tscn")
const SHOP := preload("res://game/shop_screen.tscn")
const STORY := preload("res://game/story_screen.tscn")
const SHIFT := preload("res://game/shift_screen.tscn")
const CARD := preload("res://game/street/card_screen.tscn")
const STREET := preload("res://game/street/street_screen.tscn")
const PREPARE := preload("res://game/party/prepare_screen.tscn")
const PAUSE := preload("res://game/pause_screen.tscn")
## Seconds until the old man at the coals says welcome.
const UNTIL_WELCOME := 1.5

var _screen: Control
var _settings: PauseScreen

@onready var _wall: Control = %Wall


func _ready() -> void:
	# Packs that arrive while the player looks at the map are put to use right away.
	Content.downloader.arrived.connect(func(_pack: PackInfo) -> void: _use_new_packs())
	show_map()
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
	if sayings and _screen is MapScreen:
		Sounds.speech.say(sayings[0], "coal")


## The back button of the phone: one step back, and out of the game from the map. A card waits
## until the game is opened again.
func go_back() -> void:
	if _settings:
		_close_settings()
	elif _screen is ShiftScreen:
		_screen.go_back()
	elif _screen is MapScreen or _screen is CardScreen:
		get_tree().quit()
	else:
		show_map()


func show_settings() -> void:
	if _settings == null:
		_settings = PAUSE.instantiate()
		add_child(_settings)
		_settings.resumed.connect(_close_settings)


func _close_settings() -> void:
	_settings.queue_free()
	_settings = null


## The map, unless something happened in the street that the player should hear about first.
func show_map() -> void:
	var card := _next_card()
	if card:
		show_card(card)
		return
	var map: MapScreen = MAP.instantiate()
	_show(map)
	map.night_chosen.connect(show_story)
	map.shop_opened.connect(show_shop)
	map.settings_opened.connect(show_settings)
	map.street_opened.connect(show_street)
	map.party_opened.connect(show_party)
	Sounds.go_to("map")
	_use_new_packs()


## What happens in the street comes first. Whoever wants to book waits for a quiet evening.
func _next_card() -> EveningCard:
	var street := Progress.street
	Progress.bookings.check(Content.all)
	var card := street.next_card(Content.all, Progress.stars.size())
	if card or street.last_card >= street.evenings:
		return card
	return Progress.bookings.next_card(Content.all, Progress.stars.size(), street.evenings, Progress.fame)


func show_shop() -> void:
	var shop: ShopScreen = SHOP.instantiate()
	_show(shop)
	shop.left.connect(show_map)


func show_street() -> void:
	var street: StreetScreen = STREET.instantiate()
	_show(street)
	street.left.connect(show_map)
	Sounds.open_cafe(true, false)
	Sounds.go_to("street")


func show_card(card: EveningCard) -> void:
	var screen: CardScreen = CARD.instantiate()
	screen.card = card
	_show(screen)
	Sounds.open_cafe(true, false)
	Sounds.go_to("card")
	if card.is_booking():
		screen.left.connect(show_party)
		return
	# The rival is new here. Show the player what it is about.
	var is_first_move := card.is_move() and Progress.street.answers.is_empty()
	screen.left.connect(show_street if is_first_move else show_map)


## The big night that was agreed on: first it is prepared, then it is held.
func show_party() -> void:
	Progress.bookings.check(Content.all)
	var plan := Progress.bookings.plan
	if plan == null:
		show_map()
	elif plan.is_ready:
		_hold_party(plan)
	else:
		var screen: PrepareScreen = PREPARE.instantiate()
		screen.plan = plan
		_show(screen)
		Sounds.go_to("map")
		screen.left.connect(show_map)
		screen.agreed.connect(show_party)


func _hold_party(plan: PartyPlan) -> void:
	var screen: ShiftScreen = SHIFT.instantiate()
	# It is as busy as the newest night the player can manage.
	screen.night = Content.night(newest_won_night())
	screen.plan = plan
	_show(screen)
	Sounds.open_party(PartySounds.song_of(plan.id))
	Sounds.go_to("shift")
	screen.left.connect(show_map)
	screen.again.connect(show_party)


## The first night of all if none was won yet.
static func newest_won_night() -> String:
	var nights := Array(Content.all.all_nights())
	var won := nights.filter(func(id: String) -> bool: return Progress.stars.has(id))
	return won[-1] if won else nights[0]


func show_story(night_id: String) -> void:
	var story: StoryScreen = STORY.instantiate()
	story.night = Content.night(night_id)
	_show(story)
	Sounds.open_cafe(story.night.time == "night", story.night.get("mood", "") == "party")
	Sounds.go_to("story")
	story.left.connect(show_map)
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
	# The café is a room of its own. Every other screen hangs on the old wall.
	_wall.visible = screen is not ShiftScreen
	add_child(screen)


## Never in the middle of a night: its people and drinks must not change under it.
func _use_new_packs() -> void:
	if _screen is MapScreen and Content.has_news():
		Content.reload()
