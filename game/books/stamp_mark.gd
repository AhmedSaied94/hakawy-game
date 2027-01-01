class_name StampMark
extends Control
## The stamp on a line of the payday sheet: paid, or later.

const PAID := "خالص"
const LATER := "بعدين"
const LATER_INK := Color("5d4a26")
const MARK := Vector2(70, 32)
const TILT := -0.12
const LINE := 3.0
const LETTERS := 20

var is_paid := true:
	set(value):
		is_paid = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = MARK + Vector2(10, 12)
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var ink := BookPaint.STAMP_INK if is_paid else LATER_INK
	draw_set_transform(size / 2.0, TILT)
	draw_rect(Rect2(-MARK / 2.0, MARK), ink, false, LINE)
	var base := Vector2(-MARK.x / 2.0, LETTERS * 0.34)
	draw_string(SignLetters.FONT, base, PAID if is_paid else LATER, HORIZONTAL_ALIGNMENT_CENTER, MARK.x, LETTERS, ink)
