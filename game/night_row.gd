class_name NightRow
extends PanelContainer
## One night of the map: its number, name, stars, what it brings to the shop, and the button that
## opens it.

signal chosen

const STAR := preload("res://art/icons/star.png")
const STAR_OFF := preload("res://art/icons/star_off.png")
const PRIZE_SIZE := 34.0
## What is still far away is only a shadow.
const DIMMED := Color(1, 1, 1, 0.45)

## Off where something else opens the night.
var has_button := true

@onready var _number: Label = %Number
@onready var _title: Label = %Title
@onready var _detail: Label = %Detail
@onready var _stars: HBoxContainer = %Stars
@onready var _prizes: HBoxContainer = %Prizes
@onready var _play: Button = %Play


func _ready() -> void:
	_play.pressed.connect(chosen.emit)


## [param prizes] are the pictures of what the shop gets when the night is won.
func show_night(number: int, night: Dictionary, prizes: Array[Texture2D] = []) -> void:
	var is_open := Progress.is_open(night.id, Content.all)
	var best: int = Progress.stars.get(night.id, 0)
	theme_type_variation = &"BoardRow" if is_open else &"LockedRow"
	_number.text = str(number)
	_title.text = night.title
	_play.visible = is_open and has_button
	_play.text = "تاني" if best else "يلا"
	_stars.visible = best > 0
	for i in _stars.get_child_count():
		_stars.get_child(i).texture = STAR if i < best else STAR_OFF
	if is_open:
		_detail.text = "محل %s يفتح" % night.shop
		_detail.visible = best == 0
	else:
		_detail.text = "خلّص الليلة اللي قبلها"
	_prizes.visible = best == 0 and not prizes.is_empty()
	_prizes.modulate = Color.WHITE if is_open else DIMMED
	for old in _prizes.get_children():
		old.queue_free()
	for prize in prizes:
		_prizes.add_child(picture_of(prize, PRIZE_SIZE))


static func picture_of(texture: Texture2D, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.custom_minimum_size = Vector2.ONE * side
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture
