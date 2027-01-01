class_name MapScreen
extends Control
## The way through one governorate: every night is a stop with a shop beside it. Also shows what is
## being downloaded.

signal night_chosen(night_id: String)
signal home_opened
signal shop_opened
signal settings_opened
signal street_opened

## The button stays this far from the signs when its stop is somewhere else.
const PLAY_ABOVE := 62.0
const PLAY_MARGIN := 10.0

## Remembers the open page between two visits, and the night that was next on the last one.
static var _place := ""
static var _next_before := ""

var _places: Array[String] = []
var _nights: PackedStringArray = []
## The night that is described on the card.
var _chosen := 0

@onready var _view: WayView = %View
@onready var _play: Button = %Play
@onready var _card: NightRow = %Card
@onready var _previous: Button = %Previous
@onready var _next: Button = %Next
@onready var _status: Label = %Status
@onready var _download: ProgressBar = %Download


func _ready() -> void:
	%Home.pressed.connect(home_opened.emit)
	%Shop.pressed.connect(shop_opened.emit)
	%Street.pressed.connect(street_opened.emit)
	%Top.settings_opened.connect(settings_opened.emit)
	_previous.pressed.connect(_turn.bind(-1))
	_next.pressed.connect(_turn.bind(1))
	_play.pressed.connect(func() -> void: night_chosen.emit(_nights[_chosen]))
	_card.has_button = false
	_view.tapped.connect(_choose)
	_view.swiped.connect(_turn)
	Content.changed.connect(_take_new_packs)
	Content.downloader.progressed.connect(_show_progress)
	Content.downloader.rested.connect(func(_is_complete: bool) -> void: _show_status())
	_refresh()


func _process(_delta: float) -> void:
	_play.visible = is_open()
	if not _play.visible:
		return
	var at := _view.place_of(_chosen) - Vector2(_play.size.x / 2.0, _play.size.y + PLAY_ABOVE)
	var highest: float = %Page.get_global_rect().end.y + PLAY_MARGIN
	var lowest := _card.get_global_rect().position.y - _play.size.y - PLAY_MARGIN
	_play.position = Vector2(clampf(at.x, PLAY_MARGIN, size.x - _play.size.x - PLAY_MARGIN), clampf(at.y, highest, maxf(highest, lowest)))


## Can any night of the place that is shown be played?
func is_open() -> bool:
	return not _nights.is_empty() and Progress.is_open(_nights[0], Content.all)


func _refresh() -> void:
	_places = Content.all.places_in_order()
	var next := Journey.next_night()
	# After something was won the way goes on, maybe in the next place.
	if next != _next_before or not Content.all.places.has(_place):
		_place = Content.night(next).place
	%Street.visible = Progress.street.is_open(Content.all, Progress.stars.size())
	_show_place()
	_show_status()
	_next_before = next


## Packs arrive one after the other. What the player looks at stays as it is meanwhile.
func _take_new_packs() -> void:
	_places = Content.all.places_in_order()
	if _place in _places and Content.all.nights_of(_place) == _nights:
		_show_names()
		_show_key()
	else:
		_refresh()


func _turn(by: int) -> void:
	var number := clampi(_places.find(_place) + by, 0, _places.size() - 1)
	if _places[number] == _place:
		return
	_place = _places[number]
	_show_place()


func _won_here() -> int:
	return Array(_nights).filter(func(id: String) -> bool: return Progress.stars.has(id)).size()


func _show_names() -> void:
	var number := _places.find(_place)
	%Place.text = Content.all.places[_place].name
	%Area.text = "%s، %d من %d" % [Content.all.places[_place].area, _won_here(), _nights.size()]
	_previous.disabled = number == 0
	_next.disabled = number == _places.size() - 1


func _show_place() -> void:
	_nights = Content.all.nights_of(_place)
	_show_names()
	_view.show_way(_place, _nights)
	%Locked.visible = not is_open()
	_card.visible = is_open()
	if is_open():
		_send_waiter(mini(_won_here(), _nights.size() - 1))
	else:
		_chosen = 0
		_view.go_to(0, true)
		_show_key()


## The waiter waits at the night to play next. If the player has just won one, he comes from there.
func _send_waiter(next: int) -> void:
	var before := _nights.find(_next_before)
	var is_new := before >= 0 and before < next
	_view.put_waiter(next, before if is_new else -1)
	_view.go_to(before if is_new else next, true)
	_choose(next)


func _show_key() -> void:
	var before := Journey.place_before(_place)
	var is_next_to_it := before and int(Content.all.places[before].order) == int(Content.all.places[_place].order) - 1
	%Key.text = "لسه فيه محافظة قبلها بتنزل"
	if is_next_to_it:
		%Key.text = "خلّص ليالي %s كلها، وباب %s يتفتح لك" % [Content.all.places[before].name, Content.all.places[_place].name]


func _choose(index: int) -> void:
	if not is_open():
		return
	# What is not open yet can be looked at, but not played.
	var is_playable := Progress.is_open(_nights[index], Content.all)
	_view.go_to(index)
	if is_playable:
		_chosen = index
	_play.text = "تاني" if Progress.stars.has(_nights[_chosen]) else "العب"
	var won_before := Content.all.all_nights().find(_nights[index])
	_card.show_night(index + 1, Content.night(_nights[index]), _prizes_after(won_before + 1))


func _prizes_after(nights_won: int) -> Array[Texture2D]:
	var prizes: Array[Texture2D] = []
	for id in Content.all.arrivals(nights_won):
		prizes.append(Content.upgrade_picture(id))
	return prizes


func _show_progress(pack: PackInfo, ratio: float) -> void:
	_status.text = "%s بتنزل" % pack.title
	_status.visible = true
	_download.value = ratio
	_download.visible = true


func _show_status() -> void:
	_download.visible = false
	var waiting := Content.downloader.newer_needs_update
	_status.visible = not waiting.is_empty()
	_status.text = "فيه جديد: %s. حدّث اللعبة عشان ينزل" % waiting[0].title if waiting else ""
