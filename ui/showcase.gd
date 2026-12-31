extends Control
## Shows every piece of the café's look in one place, in any of the five colour themes. Run it with F6.

const THEME_PATH := "res://ui/themes/%s.tres"
const THEMES: Dictionary[String, String] = {
	"petrol": "بترولي",
	"burgundy": "نبيتي",
	"navy": "كحلي",
	"brown": "بُنّي",
	"purple": "بنفسجي",
}
const ICON_SIZE := Vector2(96, 96)
const CELL_WIDTH := 132.0

var _change := 0

@onready var _themes: HBoxContainer = %Themes
@onready var _notes: HFlowContainer = %Notes
@onready var _change_label: Label = %Change
@onready var _drinks: HFlowContainer = %Drinks
@onready var _objects: HFlowContainer = %Objects


func _ready() -> void:
	_add_theme_buttons()
	for note: Banknote in _notes.get_children():
		note.pressed.connect(_take_note.bind(note))
	for key in CafeArt.DRINKS:
		_drinks.add_child(_make_cell(CafeArt.drink_icon(key), CafeArt.DRINKS[key]))
	for key in CafeArt.OBJECTS:
		_objects.add_child(_make_cell(CafeArt.object_icon(key), CafeArt.OBJECTS[key]))


func _add_theme_buttons() -> void:
	var group := ButtonGroup.new()
	for id in THEMES:
		var button := Button.new()
		button.name = id.to_pascal_case()
		button.text = THEMES[id]
		button.theme_type_variation = &"Segment"
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = id == "petrol"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_use_theme.bind(id))
		_themes.add_child(button)


func _use_theme(id: String) -> void:
	theme = load(THEME_PATH % id)


func _take_note(note: Banknote) -> void:
	_change += note.value
	_change_label.text = "الباقي في إيدك: %d ج" % _change


func _make_cell(icon: Texture2D, title: String) -> PanelContainer:
	var picture := TextureRect.new()
	picture.texture = icon
	picture.custom_minimum_size = ICON_SIZE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var caption := Label.new()
	caption.text = title
	caption.theme_type_variation = &"PaperLabel"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var column := VBoxContainer.new()
	column.add_child(picture)
	column.add_child(caption)

	var cell := PanelContainer.new()
	cell.theme_type_variation = &"PaperCard"
	cell.custom_minimum_size.x = CELL_WIDTH
	# Let a swipe that starts on a card scroll the page.
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.add_child(column)
	return cell
