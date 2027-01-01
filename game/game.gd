class_name Game
extends Control
## Moves between the map, the shop, a night's story and its shift.

const MAP := preload("res://game/map_screen.tscn")
const SHOP := preload("res://game/shop_screen.tscn")
const STORY := preload("res://game/story_screen.tscn")
const SHIFT := preload("res://game/shift_screen.tscn")

var _screen: Control

@onready var _wall: Control = %Wall


func _ready() -> void:
	# Packs that arrive while the player looks at the map are put to use right away.
	Content.downloader.arrived.connect(func(_pack: PackInfo) -> void: _use_new_packs())
	show_map()


func show_map() -> void:
	var map: MapScreen = MAP.instantiate()
	_show(map)
	map.night_chosen.connect(show_story)
	map.shop_opened.connect(show_shop)
	_use_new_packs()


func show_shop() -> void:
	var shop: ShopScreen = SHOP.instantiate()
	_show(shop)
	shop.left.connect(show_map)


func show_story(night_id: String) -> void:
	var story: StoryScreen = STORY.instantiate()
	story.night = Content.night(night_id)
	_show(story)
	story.left.connect(show_map)
	story.finished.connect(show_shift.bind(night_id))


func show_shift(choice: int, night_id: String) -> void:
	var screen: ShiftScreen = SHIFT.instantiate()
	screen.night = Content.night(night_id)
	screen.choice = choice
	_show(screen)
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
