class_name BookPage
extends VBoxContainer
## A page of the ledger, on paper: headings, lines with their sums, and a button here and there.

const BUTTON_HEIGHT := 54.0
const SPACE := 8
const CHOICE_HEIGHT := 46.0
const CHOICE_ROOM := 62.0
const OFFER_ROOM := 158.0
const RULE := Color("b79f6c")
const PROFIT := Color("1d5a3c")


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 3)


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


func heading(words: String) -> void:
	if get_child_count():
		space()
	_word(words, &"BookHeading", self)


## One line: what it is, and how much.
func line(what: String, amount: int, ink := BookPaint.INK) -> void:
	_row(what, "%d ج" % amount, ink, &"BookLine")
	var rule := ColorRect.new()
	rule.color = RULE
	rule.custom_minimum_size.y = 1
	add_child(rule)


func total(what: String, amount: int, ink := BookPaint.INK) -> void:
	_row(what, "%d ج" % amount, ink, &"BookSum")


func text(words: String) -> void:
	var label := _word(words, &"BookLine", self)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func space() -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = SPACE
	add_child(gap)


## Buttons beside each other: [[words, what to do, whether it can be pressed], ...].
func buttons(list: Array) -> void:
	space()
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", SPACE)
	add_child(row)
	for entry: Array in list:
		var button := SignButton.new()
		button.text = entry[0]
		button.theme_type_variation = &"BuyButton"
		button.custom_minimum_size.y = BUTTON_HEIGHT
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.disabled = not entry[2]
		button.pressed.connect(entry[1])
		row.add_child(button)
	space()


## How much of something is there, from 0 to 1.
func bar(part: float, meaning: String) -> void:
	space()
	var progress := ProgressBar.new()
	progress.max_value = 1.0
	progress.step = 0.0
	progress.value = part
	progress.show_percentage = false
	progress.custom_minimum_size.y = 20
	progress.accessibility_name = meaning
	add_child(progress)


## Words on both sides of a line, where no sum stands.
func note(what: String, words: String, ink := PROFIT) -> void:
	_row(what, words, ink, &"BookLine")


## One out of a few: [param on_pick] gets the number of it.
func choice(what: String, names: Array, chosen: int, on_pick: Callable) -> void:
	var around := MarginContainer.new()
	around.add_theme_constant_override(&"margin_bottom", 4)
	add_child(around)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 5)
	around.add_child(row)
	_word(what, &"BookSum", row).custom_minimum_size.x = CHOICE_ROOM
	for i in names.size():
		var button := Button.new()
		button.text = names[i]
		button.theme_type_variation = &"BookChoice"
		button.toggle_mode = true
		button.custom_minimum_size.y = CHOICE_HEIGHT
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.set_pressed_no_signal(i == chosen)
		button.accessibility_name = "%s: %s" % [what, names[i]]
		button.pressed.connect(on_pick.call.bind(i))
		row.add_child(button)


## Something that can be paid for, with what comes of it.
func offer(what: String, comes_of_it: String, words: String, on_press: Callable, can_press: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", SPACE)
	add_child(row)
	_two_lines(what, comes_of_it, row)
	var button := SignButton.new()
	button.text = words
	button.theme_type_variation = &"BuyButton"
	button.custom_minimum_size = Vector2(OFFER_ROOM, BUTTON_HEIGHT)
	button.disabled = not can_press
	button.pressed.connect(on_press)
	row.add_child(button)


## Somebody who works here, how they feel, and what they get.
func worker(who: String, feeling: String, tone: Color, words: String, amount: int) -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var lines := _two_lines(who, words, row)
	if feeling:
		var first := HBoxContainer.new()
		var name_label := lines.get_child(0)
		name_label.reparent(first)
		_word(feeling, &"BookSum", first).add_theme_color_override(&"font_color", tone)
		lines.add_child(first)
		lines.move_child(first, 0)
	_word("%d ج" % amount, &"BookSum", row).add_theme_color_override(&"font_color", BookPaint.RED_INK)


## What somebody says or thinks, on a slip of paper of its own.
func saying(words: String) -> void:
	space()
	var slip := PanelContainer.new()
	slip.theme_type_variation = &"BookSlip"
	add_child(slip)
	var label := _word(words, &"BookLine", slip)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	space()


## The old light switch of the settings.
func switch(words: String, is_on: bool, on_toggle: Callable) -> void:
	var button := CheckButton.new()
	button.text = words
	button.button_pressed = is_on
	for key: StringName in [&"font_color", &"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(key, BookPaint.PENCIL)
	button.toggled.connect(on_toggle)
	add_child(button)


## A chapter of the ledger, and since when, or from when on, there is one.
func chapter(title: String, words: String, state: String, is_open: bool) -> void:
	var row := HBoxContainer.new()
	row.modulate.a = 1.0 if is_open else 0.65
	add_child(row)
	_two_lines(title, words, row, &"BookTitle")
	_word(state, &"BookSum", row).add_theme_color_override(&"font_color", PROFIT if is_open else BookPaint.PENCIL)
	space()


## Everything of one week. What is left of it stands first.
func week(book: WeekBook, result: String) -> void:
	if book.sums.is_empty():
		text("لسه مفيش حاجة اتكتبت الأسبوع ده. العب ليلة وارجع.")
		return
	var profit := book.profit()
	_row(result if profit >= 0 else "خسارة الأسبوع", "%d ج" % absi(profit), PROFIT if profit >= 0 else BookPaint.RED_INK, &"BookTitle")
	for part: Array in [["داخل", book.came_in(), BookPaint.INK], ["خارج", book.went_out(), BookPaint.RED_INK]]:
		if part[1].is_empty():
			continue
		heading(part[0])
		for entry: Array in part[1]:
			line(entry[0], entry[1], part[2])
		total("المجموع", WeekBook.total(part[1]), part[2])


func _row(what: String, how_much: String, ink: Color, type: StringName) -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var name_label := _word(what, type, row)
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sum := _word(how_much, &"BookTitle" if type == &"BookTitle" else &"BookSum", row)
	sum.add_theme_color_override(&"font_color", ink)


static func _two_lines(title: String, words: String, on: Container, type := &"BookLine") -> VBoxContainer:
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.add_theme_constant_override(&"separation", -3)
	on.add_child(lines)
	_word(title, type, lines)
	_word(words, &"PaperText", lines).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lines


static func _word(words: String, type: StringName, on: Container) -> Label:
	var label := Label.new()
	label.text = words
	label.theme_type_variation = type
	on.add_child(label)
	return label
