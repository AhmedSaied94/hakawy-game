class_name DecorWindow
extends PanelContainer
## The shop window over the shelf of decoration: the player's own café, and one piece of it up
## close. What is not bought yet can be tried on here.

var _id := ""

@onready var _preview: CafePreview = %Preview


func _ready() -> void:
	Progress.changed.connect(_refresh)


## Goes over to something from the shelf.
func show_upgrade(id: String) -> void:
	_id = id
	_refresh()


func _refresh() -> void:
	if _id.is_empty() or not is_visible_in_tree():
		return
	var upgrade := Content.all.upgrades[_id]
	var is_mine: bool = Progress.upgrades.get(_id, 0) > 0
	var is_hidden := Progress.hidden.has(_id)
	var owned := Progress.upgrades.duplicate()
	owned[_id] = maxi(owned.get(_id, 0), 1)
	var setup := ShiftSetup.of_cafe(Content.all, owned)
	setup.put_away(Progress.hidden.keys().filter(func(id: String) -> bool: return id != _id))
	_preview.show_stage(setup.looks.get("stage", 0), Content.place_picture(Content.all.places_in_order()[0], "night"))
	_preview.show_decor(setup)
	_preview.look_at_piece(upgrade, not (is_mine and is_hidden))
	%DecorTag.text = ("متشالة" if is_hidden else "في قهوتك") if is_mine else "هتبقى كده"
