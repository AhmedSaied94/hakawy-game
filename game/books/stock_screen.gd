class_name StockScreen
extends MarginContainer
## The store room: what the drinks of the next night are made of.

signal left

const ROW := preload("res://game/books/stock_row.tscn")

## The night to buy for.
var night: Dictionary

var _goods: Dictionary = Content.all.accounts.goods
## How much of each good the night uses.
var _need: Dictionary[String, int] = {}
var _room := 0

@onready var _view: StockView = %View


func _ready() -> void:
	var setup := ShiftSetup.from_night(night, 0, Content.all, Progress.losses.get(night.id, 0), Progress.upgrades)
	_need = StockRoom.need(setup, Progress.accounts.orders)
	_room = StockRoom.room(setup.looks.get("stage", 0))
	for good in _need:
		var row: StockRow = ROW.instantiate()
		%Rows.add_child(row)
		row.bought.connect(_buy.bind([good], Accounts.WEEK, 1.0))
	%Leave.pressed.connect(left.emit)
	%Tonight.pressed.connect(_buy.bind(_need.keys(), 1, 1.0))
	%Week.pressed.connect(_buy.bind(_need.keys(), Accounts.WEEK, StockRoom.WEEK_PRICE))
	%Zika.text = "%s يشتري لوحده قبل كل ليلة (أغلى %d%%)" % [Content.person_name("waiter"), roundi((StockRoom.ZIKA_PRICE - 1.0) * 100.0)]
	%Zika.button_pressed = Progress.accounts.buys
	%Zika.toggled.connect(func(is_on: bool) -> void:
		Progress.accounts.buys = is_on
		Progress.save())
	Progress.changed.connect(_refresh)
	_refresh()
	Sounds.play("open")


## What is missing of some goods for so many nights.
func _missing(goods: Array, nights: int) -> Dictionary[String, int]:
	var need: Dictionary[String, int] = {}
	for good: String in goods:
		need[good] = _need[good]
	return StockRoom.missing(Progress.accounts.stock, need, nights, _room)


func _buy(goods: Array, nights: int, times: float) -> void:
	if StockRoom.buy(Progress, _missing(goods, nights), _goods, times):
		Sounds.play("coins")


func _refresh() -> void:
	%Money.text = "%d ج" % Progress.money
	var stock := Progress.accounts.stock
	var parts: Dictionary[String, float] = {}
	var ids := _need.keys()
	for i in ids.size():
		var good: String = ids[i]
		var amount: int = stock.get(good, 0)
		parts[good] = clampf(float(amount) / _room, 0.0, 1.0)
		var price := StockRoom.price_of(_missing([good], Accounts.WEEK), _goods)
		(%Rows.get_child(i) as StockRow).show_good(_goods[good], amount, _room, _need[good], price)
	_view.show_goods(parts, _goods)
	_show_price(%Tonight, "كفاية الليلة", StockRoom.price_of(_missing(ids, 1), _goods))
	_show_price(%Week, "كفاية الأسبوع", StockRoom.price_of(_missing(ids, Accounts.WEEK), _goods, StockRoom.WEEK_PRICE))


static func _show_price(button: Button, words: String, price: int) -> void:
	button.text = "%s\n%d ج" % [words, price] if price else "%s\nموجودة" % words
	button.disabled = price == 0 or price > Progress.money
