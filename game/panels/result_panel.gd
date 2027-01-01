class_name ResultPanel
extends PanelContainer
## How the night went, and the money of the day.

signal closed
signal again

const STAR := preload("res://art/icons/star.png")
const STAR_OFF := preload("res://art/icons/star_off.png")
const ARRIVAL_SIZE := 64.0

var result: ShiftResult
var goal := ""
## The big night it was, as it is in the packs, or nothing.
var party: Dictionary = {}
## [[what, how much], ...]
var lines: Array = []
## Ids of what the shop has got tonight.
var arrivals: PackedStringArray = []


func _ready() -> void:
	%Title.text = "رزقه واسع!" if result.is_won else "الليلة ماكملتش"
	%Goal.text = goal
	if party:
		_show_party()
	for i in %Stars.get_child_count():
		%Stars.get_child(i).texture = STAR if i < result.stars() else STAR_OFF
	_add_line("أحسن كومبو", str(result.best_run))
	_add_line("الهيصة" if party else "رضا الزباين", "%d%%" % result.joy)
	for line: Array in lines:
		_add_line(line[0], "%s ج" % ShiftScreen.signed(line[1]))
	%Arrivals.visible = not arrivals.is_empty()
	for id in arrivals:
		_add_arrival(id)
	%Close.pressed.connect(closed.emit)
	%Again.pressed.connect(again.emit)


## Whoever booked it has the last word, and it cannot be played again.
func _show_party() -> void:
	var words: Array = party.happy if result.is_won else party.sad
	%Title.text = party.name if result.is_won else "الليلة عدّت والسلام"
	%Goal.text = "%s: «%s»" % [Content.person_name(words[0]), words[1]]
	%Again.visible = false


func _add_arrival(id: String) -> void:
	var cell := VBoxContainer.new()
	cell.add_child(NightRow.picture_of(Content.upgrade_picture(id), ARRIVAL_SIZE))
	var name_label := Label.new()
	name_label.text = Content.all.upgrades[id].name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(name_label)
	%Things.add_child(cell)


func _add_line(what: String, how_much: String) -> void:
	var name_label := Label.new()
	name_label.text = what
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_label := Label.new()
	value_label.text = how_much
	value_label.theme_type_variation = &"StrongLabel"
	%Lines.add_child(name_label)
	%Lines.add_child(value_label)
