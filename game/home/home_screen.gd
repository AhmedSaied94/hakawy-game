class_name HomeScreen
extends Control
## The start of the game: the player's café, the night to play next, and the way to everything else.

## The shutter is up. Only the first home screen of all has one that is down.
signal opened
signal night_chosen(night_id: String)
signal map_opened
signal shop_opened
signal street_opened
signal party_opened
signal radio_opened
signal settings_opened
signal ledger_opened
signal games_opened

const APPEARS := 0.35
## The picture from before the game was loaded gives way to the real shutter.
const SPLASH_GOES := 0.4

## The shutter rolls up only once, when the game starts.
static var _was_opened := false

var _next := ""

@onready var _view: HomeView = %View
@onready var _frame: Control = %Frame


func _ready() -> void:
	%Play.pressed.connect(func() -> void: night_chosen.emit(_next))
	%Map.pressed.connect(map_opened.emit)
	%Shop.pressed.connect(shop_opened.emit)
	%Street.pressed.connect(street_opened.emit)
	%Party.pressed.connect(party_opened.emit)
	%Radio.pressed.connect(radio_opened.emit)
	%Ledger.pressed.connect(ledger_opened.emit)
	%Games.pressed.connect(games_opened.emit)
	%Top.settings_opened.connect(settings_opened.emit)
	_view.radio_tapped.connect(radio_opened.emit)
	_view.opened.connect(_show_signs)
	Content.changed.connect(refresh)
	Sounds.radio.changed.connect(_show_radio)
	_show_radio()
	refresh()
	_frame.visible = _was_opened
	%Splash.visible = not _was_opened
	create_tween().tween_property(%Splash, "modulate:a", 0.0, SPLASH_GOES)
	_view.open(not _was_opened)
	_was_opened = true


func refresh() -> void:
	_next = Journey.next_night()
	var night := Content.night(_next)
	var number := Content.all.nights_of(night.place).find(_next) + 1
	%Where.text = "%s، الليلة %d" % [Content.all.places[night.place].name, number]
	%Night.text = night.title
	%Play.text = "تاني" if Progress.stars.has(_next) else "العب"
	%Ledger.visible = Progress.accounts.is_open()
	%Games.visible = not TableRecords.open_games(Progress.stars.size()).is_empty()
	%Street.visible = Progress.street.is_open(Content.all, Progress.stars.size())
	_show_party()


## Is the shutter still on its way up?
func is_opening() -> bool:
	return _view.is_opening()


## A big night that was agreed on waits here until the player is ready for it.
func _show_party() -> void:
	# The pack may have changed since.
	Progress.bookings.check(Content.all)
	var plan := Progress.bookings.plan
	%Party.visible = plan != null
	if plan:
		%Party.text = "%s: %s" % [Content.all.parties[plan.id].title, "ابدأ" if plan.is_ready else "جهّزها"]


func _show_radio() -> void:
	var now := Sounds.radio.now()
	_view.show_radio(Sounds.radio.is_everywhere(), now.on_dial if now else 0.5)


func _show_signs() -> void:
	opened.emit()
	if _frame.visible:
		return
	_frame.visible = true
	_frame.modulate.a = 0.0
	create_tween().tween_property(_frame, "modulate:a", 1.0, APPEARS)
