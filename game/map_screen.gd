class_name MapScreen
extends Control
## The nights of one governorate, and what is being downloaded.

signal night_chosen(night_id: String)
signal shop_opened
signal settings_opened
signal street_opened
signal party_opened

const NIGHT_ROW := preload("res://game/night_row.tscn")

## Remembers the open page between two visits.
static var _place := ""

var _places: Array[String] = []

@onready var _money: Label = %Money
@onready var _stars: Label = %Stars
@onready var _title: Label = %Place
@onready var _area: Label = %Area
@onready var _previous: Button = %Previous
@onready var _next: Button = %Next
@onready var _nights: VBoxContainer = %Nights
@onready var _status: Label = %Status
@onready var _download: ProgressBar = %Download


func _ready() -> void:
	%Shop.pressed.connect(shop_opened.emit)
	%Settings.pressed.connect(settings_opened.emit)
	%Street.pressed.connect(street_opened.emit)
	%Party.pressed.connect(party_opened.emit)
	_previous.pressed.connect(_turn.bind(-1))
	_next.pressed.connect(_turn.bind(1))
	Content.changed.connect(_refresh)
	Content.downloader.progressed.connect(_show_progress)
	Content.downloader.rested.connect(func(_is_complete: bool) -> void: _show_status())
	_refresh()


func _refresh() -> void:
	_places = Content.all.places_in_order()
	if not Content.all.places.has(_place):
		_place = newest_open_place()
	_money.text = "%d ج" % Progress.money
	_stars.text = str(Progress.all_stars())
	var news := Progress.news(Content.all).size()
	%News.visible = news > 0
	%News.text = "%d جديد" % news
	_show_street()
	_show_party()
	_show_place()
	_show_status()


## A big night that was agreed on waits here until the player is ready for it.
func _show_party() -> void:
	# The pack may have changed since.
	Progress.bookings.check(Content.all)
	var plan := Progress.bookings.plan
	%Party.visible = plan != null
	if plan:
		%PartyName.text = Content.all.parties[plan.id].title
		%PartyState.text = "ابدأ" if plan.is_ready else "جهّزها"


func _show_street() -> void:
	%Street.visible = Progress.street.is_open(Content.all, Progress.stars.size())
	%StreetBar.share = Progress.street.share
	%StreetPart.text = "زباينك %d%%" % (100 - Progress.street.share)


func _turn(by: int) -> void:
	_place = _places[clampi(_places.find(_place) + by, 0, _places.size() - 1)]
	_show_place()


func _show_place() -> void:
	var number := _places.find(_place)
	_title.text = Content.all.places[_place].name
	_area.text = Content.all.places[_place].area
	_previous.disabled = number == 0
	_next.disabled = number == _places.size() - 1
	for row in _nights.get_children():
		row.queue_free()
	var nights := Content.all.nights_of(_place)
	var won_before := Content.all.all_nights().find(nights[0]) if nights else 0
	for i in nights.size():
		var row: NightRow = NIGHT_ROW.instantiate()
		_nights.add_child(row)
		row.show_night(i + 1, Content.night(nights[i]), _prizes_after(won_before + i + 1))
		row.chosen.connect(night_chosen.emit.bind(nights[i]))


func _prizes_after(nights_won: int) -> Array[Texture2D]:
	var prizes: Array[Texture2D] = []
	for id in Content.all.arrivals(nights_won):
		prizes.append(Content.upgrade_picture(id))
	return prizes


## Where the player has got to.
static func newest_open_place() -> String:
	var places := Content.all.places_in_order()
	var newest := places[0]
	for place in places:
		var nights := Content.all.nights_of(place)
		if nights and Progress.is_open(nights[0], Content.all):
			newest = place
	return newest


func _show_progress(pack: PackInfo, ratio: float) -> void:
	_status.text = "%s بتنزل" % pack.title
	_download.value = ratio
	_download.visible = true


func _show_status() -> void:
	_download.visible = false
	var waiting := Content.downloader.newer_needs_update
	_status.text = "فيه جديد: %s. حدّث اللعبة عشان ينزل" % waiting[0].title if waiting else ""
	_status.visible = true
