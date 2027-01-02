class_name Padlock
extends Control
## Hangs on a button of the dock until the player has won enough nights for what is behind it, and
## says how many are missing.

const PICTURE := preload("res://art/icons/padlock.png")
const SIDE := 50.0
## The middle of the button's icon.
const TOP := 9.0
const TAG_TOP := -13.0
## How far it swings when somebody pulls at it, to one side and the other.
const SWINGS: PackedFloat32Array = [0.4, -0.3, 0.18, -0.08, 0.0]
const SWING := 0.07

@export var about := NewsTag.About.STREET

var _picture := TextureRect.new()
var _tag := Label.new()
var _rattle: Tween

@onready var _button: Button = get_parent()


## Nights the player has yet to win.
static func nights_left(what: NewsTag.About) -> int:
	var won := Progress.stars.size()
	match what:
		NewsTag.About.STREET:
			return maxi(0, int(Content.all.street.get("after", 0)) - won)
		NewsTag.About.BOOKS:
			if Progress.accounts.is_open() or Content.all.accounts.is_empty():
				return 0
			# They open when the player has read about them, and that may take an evening more.
			return maxi(1, int(Content.all.accounts.chapters[Accounts.WAGES].after) - won)
		NewsTag.About.GAMES:
			return maxi(0, TableRecords.OPENS_AFTER.values().min() - won)
	return 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_picture.texture = PICTURE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.size = Vector2.ONE * SIDE
	_picture.pivot_offset = Vector2(SIDE / 2.0, 0)
	add_child(_picture)
	_tag.theme_type_variation = &"LockTag"
	_tag.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_tag)
	# The name can still be read on a button that is closed.
	_button.add_theme_color_override(&"font_disabled_color", _button.get_theme_color(&"font_color"))
	resized.connect(_place)
	gui_input.connect(_pull)
	Progress.changed.connect(refresh)
	Content.changed.connect(refresh)
	refresh()


func refresh() -> void:
	visible = nights_left(about) > 0
	_button.disabled = visible
	_tag.text = words()
	_place()


func words() -> String:
	var left := nights_left(about)
	# There is no room for "ليلة واحدة".
	return "بعد ليلة" if left == 1 else "بعد " + ArabicCount.of(left, "ليلة", "ليلتين", "ليالي")


func is_rattling() -> bool:
	return _rattle != null and _rattle.is_running()


func _place() -> void:
	_picture.position = Vector2((size.x - SIDE) / 2.0, TOP)
	_tag.reset_size()
	_tag.position = Vector2((size.x - _tag.size.x) / 2.0, TAG_TOP)


## It stays closed, but whoever pulls at it can hear and see that.
func _pull(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap == null or not tap.pressed or is_rattling():
		return
	Sounds.play("tap")
	_rattle = create_tween()
	for angle in SWINGS:
		_rattle.tween_property(_picture, "rotation", angle, SWING).set_trans(Tween.TRANS_SINE)
