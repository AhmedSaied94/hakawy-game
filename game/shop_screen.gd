class_name ShopScreen
extends MarginContainer
## Where the money of the nights is spent. What is for sale comes from the packs.

signal left

const ROW := preload("res://game/shop_row.tscn")
const SHELVES: Dictionary[String, String] = {"tools": "الأدوات", "menu": "المنيو", "decor": "الديكور", "cafe": "القهوة"}
## The shelf with a window instead of rows.
const CAFE := "cafe"
## The shelf with a window over its rows.
const DECOR := "decor"
## Something that comes after more nights than this is still a secret.
const SOON := 12

var shelf := ""

## What the player sees here for the first time.
var _fresh: PackedStringArray = []

@onready var _money: Label = %Money
@onready var _goods: VBoxContainer = %Goods
@onready var _shelves: HBoxContainer = %Shelves
@onready var _page: CafePage = %CafePage
@onready var _window: DecorWindow = %DecorWindow


func _ready() -> void:
	%Leave.pressed.connect(left.emit)
	_fresh = Progress.news(Content.all)
	Progress.see_all(Content.all)
	_add_shelves()
	_page.bought.connect(func() -> void: _rebuild(goods_on(CAFE)[0]))
	Progress.changed.connect(_show_money)
	_show_money()
	open_shelf(_shelf_of(_fresh[0]) if _fresh else SHELVES.keys()[0])


func open_shelf(name: String) -> void:
	shelf = name
	_shelves.get_node(name).button_pressed = true
	for row in _goods.get_children():
		_goods.remove_child(row)
		row.queue_free()
	_page.visible = name == CAFE
	_window.visible = name == DECOR
	%Scroll.visible = not _page.visible
	if _page.visible:
		_page.show_upgrade(goods_on(name)[0])
		return
	for id in goods_on(name):
		var row: ShopRow = ROW.instantiate()
		row.name = id
		_goods.add_child(row)
		row.show_upgrade(id, _fresh.has(id))
		row.bought.connect(_buy.bind(id))
		if name == DECOR:
			row.bought.connect(_pick.bind(id))
			row.moved.connect(_move.bind(id))
			row.picked.connect(_pick.bind(id))
	if name == DECOR:
		_pick(goods_on(name)[0])


## What can be had now comes first, then what comes soon, then what is complete.
func goods_on(name: String) -> PackedStringArray:
	var ids := Content.all.upgrades.keys().filter(func(id: String) -> bool:
		return _shelf_of(id) == name and (name == CAFE or Progress.nights_until(id, Content.all) <= SOON))
	ids.sort_custom(func(a: String, b: String) -> bool: return _rank(a) < _rank(b))
	return PackedStringArray(ids)


func _buy(id: String) -> bool:
	var is_bought := Progress.buy(id, Content.all)
	if is_bought:
		Sounds.play("win")
	return is_bought


## Shows a piece of decoration in the window.
func _pick(id: String) -> void:
	for row: ShopRow in _goods.get_children():
		row.is_picked = row.name == id
	_window.show_upgrade(id)


func _move(id: String) -> void:
	_pick(id)
	Progress.show_thing(id, Progress.hidden.has(id))


## The boss is proud of the new café.
func _rebuild(id: String) -> void:
	var words := Content.sayings("boss", "grew")
	if _buy(id) and words:
		Sounds.speech.say(words[0], "boss", Speech.Urgency.ANSWER)


func _rank(id: String) -> Array:
	var price := Progress.price_of(id, Content.all)
	if price < 0:
		return [2, 0, 0]
	return [0 if Progress.is_for_sale(id, Content.all) else 1, Progress.nights_until(id, Content.all), price]


func _shelf_of(id: String) -> String:
	return Content.all.upgrades[id].get("shelf", SHELVES.keys()[0])


## A shelf stays a secret until something is on it, or soon will be.
func _add_shelves() -> void:
	var group := ButtonGroup.new()
	for name in SHELVES:
		if goods_on(name).is_empty():
			continue
		var button := Button.new()
		var news := Array(_fresh).filter(func(id: String) -> bool: return _shelf_of(id) == name).size()
		button.name = name
		button.text = SHELVES[name] + (" (%d)" % news if news else "")
		button.theme_type_variation = &"Segment"
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(open_shelf.bind(name))
		_shelves.add_child(button)


func _show_money() -> void:
	_money.text = "%d ج" % Progress.money
