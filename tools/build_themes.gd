extends SceneTree
## Writes the five colour themes to res://ui/themes. Run it after changing a colour or a style here:
##   godot --headless --path . --script tools/build_themes.gd

const WEAR := "res://art/ui/old/%s.webp"
const OUT := "res://ui/themes/%s.tres"
const NAMES: PackedStringArray = ["deep", "mid", "card", "card2", "hi", "dark", "line", "s1", "s2", "s3"]
## Colours that change with the theme, in the order of NAMES.
const PALETTES: Dictionary[String, String] = {
	"petrol": "0f3637 1a5759 206366 227174 349598 092829 4c9598 8a2a3a 3a0c16 b84a58",
	"burgundy": "3a1019 5e1b28 6b2230 7a2432 a03743 2b0a10 a0505a 1f7a74 0c3837 38a39a",
	"navy": "161e37 25315a 2d3b67 314175 485b9a 0f1529 5e6d9e 1f7a74 0c3837 38a39a",
	"brown": "2c1d15 482f23 52372a 5d3e2e 7b5542 20140e 7f6254 1f7a74 0c3837 38a39a",
	"purple": "2d1634 492455 552c61 60306e 804691 210f26 875b95 1f7a74 0c3837 38a39a",
}
## Colours that stay the same in every theme.
const FIXED: Dictionary[String, String] = {
	"cream": "f6e7c6", "ink": "2b1410", "gold_light": "ecca86", "sun": "f2c445", "amber": "d8963a",
	"red": "b13d29", "red_edge": "571810", "paper_red": "96291f", "bubble": "f8ecd0",
	"bubble_ring": "c26f30", "alert": "dc3420", "patience": "3c9456", "good": "2f8a5a",
	"selected": "c2481f", "label_ink": "5a1a10", "progress": "c8702a", "badge": "1f7a74",
}

var _colors: Dictionary[String, Color] = {}
var _theme: Theme
var _body: Font = load("res://fonts/NotoNaskhArabic-Regular.woff2")
var _bold: Font = load("res://fonts/NotoNaskhArabic-Bold.woff2")
var _painted: Font = load("res://fonts/Rakkas-Regular.woff2")


func _init() -> void:
	for id in PALETTES:
		var error := ResourceSaver.save(_build(id), OUT % id)
		print(id, ": ", error_string(error))
	quit()


func _build(id: String) -> Theme:
	_theme = Theme.new()
	_colors.clear()
	var values := PALETTES[id].split(" ")
	for i in NAMES.size():
		_colors[NAMES[i]] = Color(values[i])
	for key in FIXED:
		_colors[key] = Color(FIXED[key])
	for key in _colors:
		_theme.set_color(key, &"Palette", _colors[key])
	_theme.default_font = _body
	_theme.default_font_size = 17
	_add_labels()
	_add_surfaces()
	_add_buttons()
	_add_choices()
	_add_bars()
	_add_switch()
	_add_writing()
	_add_books()
	_add_tables()
	return _theme


func _add_labels() -> void:
	_theme.set_color(&"font_color", &"Label", _colors.cream)
	_label(&"Heading", _painted, 32, _colors.gold_light)
	_label(&"RowTitle", _painted, 24, _colors.cream)
	_label(&"Money", _painted, 23, _colors.cream)
	_label(&"TileLabel", _painted, 23, _colors.label_ink)
	_label(&"PaperLabel", _bold, 15, _colors.ink)
	_label(&"PaperText", _body, 16, _colors.ink)
	_label(&"PaperHeading", _bold, 17, _colors.paper_red)
	_label(&"NightHeading", _bold, 17, _colors.sun)
	_label(&"StrongLabel", _bold, 18, _colors.cream)
	_label(&"Badge", _bold, 13, Color.WHITE)
	_label(&"NewsTag", _bold, 13, _colors.cream)
	var tag := _flat(_colors.alert.darkened(0.15), 9, 1)
	tag.content_margin_left = 8
	tag.content_margin_right = 8
	_theme.set_stylebox(&"normal", &"NewsTag", tag)
	# The same where there is nothing new yet.
	_label(&"LockTag", _bold, 13, _colors.cream)
	var closed: StyleBoxFlat = tag.duplicate()
	closed.bg_color = Color("3b2a20")
	_theme.set_stylebox(&"normal", &"LockTag", closed)
	_label(&"SwitchWordOn", _bold, 15, _colors.gold_light)
	_label(&"SwitchWordOff", _body, 15, Color(_colors.cream, 0.85))


func _add_surfaces() -> void:
	var dark := _colors.dark
	_theme.set_stylebox(&"panel", &"PanelContainer", _aged("panel", 36, _colors.card, Vector4(14, 11, 15, 10), [24, 18, 24, 20], dark, 4))
	_panel(&"BoardRow", _aged("row", 20, _colors.card, Vector4.ONE * 16, [14, 12, 14, 12], dark, 3))
	_panel(&"PickedRow", _aged("row", 20, _colors.hi, Vector4.ONE * 16, [14, 12, 14, 12], _colors.amber, 4))
	_panel(&"NightCard", _aged("row", 20, Color("2c2042"), Vector4(3, 5, 2, 6), [18, 13, 18, 13]))
	_panel(&"Plank", _aged("row", 20, Color("6b3a22"), Vector4(16, 12, 17, 11), [16, 12, 16, 14], Color("2b1410"), 5))
	_panel(&"LockedRow", _aged("row", 20, Color(0, 0, 0, 0.22), Vector4.ONE * 16, [14, 12, 14, 12]))
	_panel(&"SegmentWell", _aged("row", 18, dark, Vector4.ONE * 15, [5, 5, 5, 5]))
	_panel(&"MoneyPill", _aged("btn", 22, Color("6e2a1f"), Vector4(10, 8, 11, 7), [18, 6, 24, 6], Color("24060a"), 4))
	_panel(&"PaperCard", _aged("paper", 42, Color.TRANSPARENT, Vector4.ZERO, [18, 13, 18, 13]))


func _add_buttons() -> void:
	_theme.set_font(&"font", &"Button", _painted)
	_button(&"Button", _colors.red, _colors.red_edge, _colors.cream, 25, [22, 7, 22, 9], 5)
	_button(&"SecondButton", _colors.s1, _colors.s2, _colors.cream, 25, [22, 7, 22, 9], 5)
	_button(&"PutButton", _colors.s1, _colors.s2, _colors.cream, 21, [18, 6, 18, 8], 4)
	_button(&"BuyButton", _colors.amber, Color("6e3f10"), Color("3a1c06"), 21, [18, 6, 18, 8], 4)
	# The radio: its own keys, and everything it can play.
	_button(&"IvoryKey", Color("eadcb8"), Color("5a4526"), _colors.ink, 23, [10, 6, 10, 9], 6)
	_button(&"ListKey", _colors.card, _colors.dark, _colors.cream, 19, [12, 4, 12, 6], 3)
	_button(&"PickedKey", _colors.hi, _colors.amber, _colors.cream, 19, [12, 4, 12, 6], 3)


## Toggle buttons: one paper card out of a grid, one brass key out of a well.
func _add_choices() -> void:
	_theme.set_type_variation(&"PickCard", &"Button")
	var paper := _aged("paper", 24, Color.TRANSPARENT, Vector4.ZERO, [10, 10, 10, 10])
	var picked := _aged("paper_on", 24, Color.TRANSPARENT, Vector4.ZERO, [10, 10, 10, 10])
	_states(&"PickCard", paper, paper, picked, paper)
	_text(&"PickCard", _bold, 15, _colors.ink, _colors.ink)
	_theme.set_constant(&"icon_max_width", &"PickCard", 56)

	_theme.set_type_variation(&"Segment", &"Button")
	var empty := StyleBoxEmpty.new()
	for side in 4:
		empty.set_content_margin(side, 9)
	var brass := _aged("btn", 16, _colors.amber, Vector4.ONE * 11, [9, 9, 9, 9])
	_states(&"Segment", empty, empty, brass, empty)
	_text(&"Segment", _bold, 16, _colors.cream, Color("3a1406"))

	# One step of a long way: behind the player, or still ahead.
	_button(&"StepDone", _colors.amber, Color("6e3f10"), Color("3a1c06"), 24, [6, 6, 6, 8], 4)
	_button(&"StepAhead", _colors.card2, _colors.dark, _colors.cream, 24, [6, 6, 6, 8], 4)
	for type: StringName in [&"StepDone", &"StepAhead"]:
		_theme.set_stylebox(&"pressed", type, picked)
		for key in ["font_pressed_color", "font_hover_pressed_color"]:
			_theme.set_color(key, type, _colors.ink)


func _add_bars() -> void:
	var knob: Texture2D = load("res://art/ui/knob.svg")
	for key in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_theme.set_icon(key, &"HSlider", knob)
	var track := _flat(_colors.dark, 7, 6)
	track.border_width_top = 2
	track.border_color = _colors.dark.darkened(0.4)
	var fill := _flat(Color("c9943c"), 7, 6)
	fill.border_width_top = 2
	fill.border_color = Color("8a5a20")
	_theme.set_stylebox(&"slider", &"HSlider", track)
	_theme.set_stylebox(&"grabber_area", &"HSlider", fill)
	_theme.set_stylebox(&"grabber_area_highlight", &"HSlider", fill)
	# Progress of a task, on paper
	var groove := _flat(Color("c9ae78"), 2, 5)
	groove.set_border_width_all(1)
	groove.border_color = Color(0.29, 0.13, 0.06, 0.45)
	_theme.set_stylebox(&"background", &"ProgressBar", groove)
	_theme.set_stylebox(&"fill", &"ProgressBar", _flat(_colors.progress, 2, 5))
	_theme.set_font_size(&"font_size", &"ProgressBar", 4)


func _add_switch() -> void:
	var on: Texture2D = load("res://art/ui/switch_on.svg")
	var off: Texture2D = load("res://art/ui/switch_off.svg")
	for suffix in ["", "_mirrored", "_disabled", "_disabled_mirrored"]:
		_theme.set_icon("checked" + suffix, &"CheckButton", on)
		_theme.set_icon("unchecked" + suffix, &"CheckButton", off)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_top = 4
	empty.content_margin_bottom = 4
	for state in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
		_theme.set_stylebox(state, &"CheckButton", empty)
	_theme.set_stylebox(&"focus", &"CheckButton", _focus_ring())
	_text(&"CheckButton", _bold, 17, _colors.cream, _colors.cream)
	_theme.set_constant(&"h_separation", &"CheckButton", 64)


## Where the player writes something, with the letters of an old sign.
func _add_writing() -> void:
	var board := _aged("row", 18, _colors.dark, Vector4.ONE * 12, [12, 4, 12, 4])
	for state in ["normal", "read_only"]:
		_theme.set_stylebox(state, &"LineEdit", board)
	_theme.set_stylebox(&"focus", &"LineEdit", _focus_ring())
	_theme.set_font(&"font", &"LineEdit", _painted)
	_theme.set_font_size(&"font_size", &"LineEdit", 24)
	_theme.set_color(&"font_color", &"LineEdit", _colors.gold_light)
	_theme.set_color(&"font_placeholder_color", &"LineEdit", Color(_colors.gold_light, 0.55))
	_theme.set_color(&"caret_color", &"LineEdit", _colors.cream)
	_theme.set_color(&"selection_color", &"LineEdit", Color(_colors.amber, 0.5))


## The ledger: what is written in it, its tabs, and who wants money on a payday.
func _add_books() -> void:
	_label(&"BookHeading", _painted, 24, _colors.paper_red)
	_label(&"BookTitle", _painted, 23, _colors.ink)
	_label(&"BookLine", _body, 18, _colors.ink)
	_label(&"BookSum", _bold, 18, _colors.ink)
	_panel(&"BookSlip", _aged("row", 18, Color("e4cd97"), Vector4(12, 9, 13, 8), [13, 7, 13, 9], Color("a9832f"), 3))
	for type: StringName in [&"BookTab", &"DueRow", &"BookChoice"]:
		_theme.set_type_variation(type, &"Button")
	var away := _aged("row", 18, Color("7a5a34"), Vector4(12, 10, 2, 2), [6, 7, 6, 9], Color("2b1410"), 3)
	var open := _aged("row", 18, Color("efdcae"), Vector4(12, 10, 2, 2), [6, 7, 6, 9])
	_states(&"BookTab", away, away, open, away)
	_text(&"BookTab", _painted, 21, _colors.cream, _colors.paper_red)
	var choice := _aged("row", 18, Color("dcc48a"), Vector4(11, 9, 12, 8), [4, 6, 4, 8], Color("7a5a34"), 3)
	var chosen := _aged("row", 18, _colors.red, Vector4(11, 9, 12, 8), [4, 6, 4, 8], Color("2b1410"), 3)
	_states(&"BookChoice", choice, choice, chosen, choice)
	_text(&"BookChoice", _painted, 19, _colors.ink, _colors.cream)
	var waits := _aged("paper", 24, Color.TRANSPARENT, Vector4.ZERO, [12, 8, 12, 8])
	waits.wear_tint = Color(0.78, 0.74, 0.68)
	var paid := _aged("paper_on", 24, Color.TRANSPARENT, Vector4.ZERO, [12, 8, 12, 8])
	_states(&"DueRow", waits, waits, paid, paid)
	# Up to six of them stand in one row on the home screen.
	_button(&"DockButton", _colors.amber, Color("6e3f10"), Color("3a1c06"), 20, [5, 6, 5, 8], 4)


## The games: a slate for the score, in chalk, and what somebody says.
func _add_tables() -> void:
	var chalk := Color("f3efe2")
	_panel(&"Slate", _framed(Color("2c3735"), Color("8a5a33"), 7, [7, 9, 6, 8], [12, 7, 12, 8]))
	_label(&"SlateTitle", _painted, 18, Color("d8d2bf"))
	_label(&"SlateName", _painted, 20, chalk)
	_label(&"SlateSum", _painted, 25, chalk)
	_label(&"SlateNote", _body, 15, chalk)
	_panel(&"Talk", _framed(Color("f2e4c8"), _colors.ink, 2, [14, 11, 13, 4], [12, 8, 12, 9]))
	_label(&"TalkText", _bold, 18, _colors.ink)
	_panel(&"Chip", _framed(Color(_colors.ink, 0.84), _colors.ink, 2, [10, 8, 7, 11], [13, 2, 13, 4]))
	_label(&"ChipText", _body, 18, _colors.cream)
	_label(&"ChipSign", _painted, 24, Color("f6d98c"))
	_panel(&"Call", _framed(Color("f2e4c8"), _colors.red, 6, [12, 12, 12, 12], [26, 0, 26, 8]))
	_label(&"CallText", _painted, 60, _colors.red)
	# Stamps of the games that were won for the next cup.
	_label(&"StampOn", _painted, 18, _colors.cream)
	_theme.set_stylebox(&"normal", &"StampOn", _framed(Color("5a1a22"), _colors.amber, 3, [6, 4, 7, 5], [4, 0, 4, 2]))
	_label(&"StampOff", _painted, 18, Color(_colors.cream, 0.5))
	_theme.set_stylebox(&"normal", &"StampOff", _framed(Color(0, 0, 0, 0.14), Color(_colors.cream, 0.3), 3, [5, 5, 5, 5], [4, 0, 4, 2]))
	# The telephone: five boxes for a number, and what the player has said at a table far away.
	_label(&"Digit", _bold, 40, _colors.ink)
	_theme.set_stylebox(&"normal", &"Digit", _framed(Color("f2e4c8"), _colors.ink, 2, [10, 13, 9, 12], [0, 0, 0, 0]))
	_label(&"DigitNext", _bold, 40, _colors.ink)
	_theme.set_stylebox(&"normal", &"DigitNext", _framed(Color("f2e4c8"), _colors.sun, 4, [10, 13, 9, 12], [0, 0, 0, 0]))
	_panel(&"MyTalk", _framed(Color("f6d98c"), _colors.ink, 2, [14, 11, 4, 13], [12, 8, 12, 9]))
	_button(&"SayKey", Color("f2e4c8"), _colors.ink, _colors.ink, 19, [14, 6, 14, 8], 3)


func _framed(ground: Color, line: Color, wide: int, corners: Array, margins: Array) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = ground
	box.border_color = line
	box.set_border_width_all(wide)
	box.corner_radius_top_left = corners[0]
	box.corner_radius_top_right = corners[1]
	box.corner_radius_bottom_right = corners[2]
	box.corner_radius_bottom_left = corners[3]
	for side in 4:
		box.set_content_margin(side, margins[side] + wide)
	return box


func _label(type: StringName, font: Font, size: int, color: Color) -> void:
	_theme.set_type_variation(type, &"Label")
	_theme.set_font(&"font", type, font)
	_theme.set_font_size(&"font_size", type, size)
	_theme.set_color(&"font_color", type, color)


func _panel(type: StringName, box: StyleBox) -> void:
	_theme.set_type_variation(type, &"PanelContainer")
	_theme.set_stylebox(&"panel", type, box)


func _button(type: StringName, ground: Color, edge: Color, text: Color, size: int, margins: Array, height: float) -> void:
	if type != &"Button":
		_theme.set_type_variation(type, &"Button")
	var normal := _aged("btn", 22, ground, Vector4(16, 12, 17, 11), margins, edge, height)
	var hover: AgedBox = normal.duplicate()
	hover.ground = ground.lightened(0.09)
	var pressed: AgedBox = normal.duplicate()
	pressed.push = 3
	pressed.ground = ground.darkened(0.1)
	pressed.content_margin_top += 3
	pressed.content_margin_bottom -= 3
	var disabled: AgedBox = normal.duplicate()
	var grey := ground.get_luminance() * 0.7
	disabled.ground = Color(grey, grey, grey).lerp(ground, 0.18)
	disabled.edge = Color("1c1512")
	disabled.wear_tint = Color(0.62, 0.6, 0.58)
	_states(type, normal, hover, pressed, disabled)
	_text(type, _painted, size, text, text)


func _states(type: StringName, normal: StyleBox, hover: StyleBox, pressed: StyleBox, disabled: StyleBox) -> void:
	_theme.set_stylebox(&"normal", type, normal)
	_theme.set_stylebox(&"hover", type, hover)
	_theme.set_stylebox(&"pressed", type, pressed)
	_theme.set_stylebox(&"disabled", type, disabled)
	_theme.set_stylebox(&"focus", type, _focus_ring())


func _text(type: StringName, font: Font, size: int, color: Color, pressed: Color) -> void:
	_theme.set_font(&"font", type, font)
	_theme.set_font_size(&"font_size", type, size)
	for key in ["font_color", "font_hover_color", "font_focus_color"]:
		_theme.set_color(key, type, color)
	for key in ["font_pressed_color", "font_hover_pressed_color"]:
		_theme.set_color(key, type, pressed)
	_theme.set_color(&"font_disabled_color", type, Color(color, 0.55))


func _aged(wear: String, border: float, ground: Color, corners: Vector4, margins: Array, edge := Color.TRANSPARENT,
		height := 0.0) -> AgedBox:
	var box := AgedBox.new()
	box.wear = load(WEAR % wear)
	box.wear_border = border
	box.ground = ground
	box.corners = corners
	box.edge = edge
	box.edge_height = height
	box.content_margin_left = margins[0]
	box.content_margin_top = margins[1]
	box.content_margin_right = margins[2]
	box.content_margin_bottom = margins[3]
	return box


func _flat(color: Color, radius: int, half_height: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_top = half_height
	box.content_margin_bottom = half_height
	return box


func _focus_ring() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.set_border_width_all(3)
	box.border_color = Color.WHITE
	box.set_corner_radius_all(16)
	box.set_expand_margin_all(4)
	return box
