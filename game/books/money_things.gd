class_name MoneyThings
## The cash box of the café, and the envelopes that money goes into.

const NOTES: Array[Texture2D] = [preload("res://art/money/note_10.webp"), preload("res://art/money/note_5.webp"),
	preload("res://art/money/note_1.webp")]
const BUNDLE := Vector2(0.46, 0.22)
const NOTE_HEIGHT := 0.035
const COIN := Vector2(0.062, 0.0165)
const RENT := Vector2(0.84, 0.52)
const WAGE := Vector2(0.6, 0.34)
## From here on notes look out of an envelope.
const SEEN := 0.08


## An iron cash box. [param full] goes from 0 to 1.
static func cash_box(full: float) -> Node3D:
	var shapes := Shapes.new()
	var green := CafePaint.enamel_green
	shapes.box(green, Vector3(1.06, 0.05, 0.72), Vector3(0, 0.03, 0))
	for side: float in [-1.0, 1.0]:
		shapes.box(green, Vector3(1.06, 0.26, 0.04), Vector3(0, 0.15, 0.34 * side))
		shapes.box(green, Vector3(0.04, 0.26, 0.72), Vector3(0.51 * side, 0.15, 0))
	shapes.box(BookPaint.felt, Vector3(0.98, 0.02, 0.64), Vector3(0, 0.06, 0))
	shapes.box(BookPaint.felt, Vector3(0.015, 0.2, 0.64), Vector3(0.06, 0.14, 0))
	shapes.box(green, Vector3(1.06, 0.05, 0.72), Vector3(0, 0.62, -0.5), Vector3(1.25, 0, 0))
	shapes.box(CafePaint.brass, Vector3(0.14, 0.12, 0.02), Vector3(0, 0.16, 0.37))
	shapes.cylinder(CafePaint.iron, 0.016, 0.016, 0.03, Vector3(0, 0.17, 0.38), Vector3(PI / 2.0, 0, 0), 8)
	_add_notes(shapes, full)
	_add_coins(shapes, ceili(full * 7), Vector3(0.17, 0.07, 0.17))
	_add_coins(shapes, ceili(full * 5), Vector3(0.33, 0.07, 0.14))
	_add_coins(shapes, ceili(full * 4) if full > 0.4 else 0, Vector3(0.2, 0.07, -0.02))
	_add_coins(shapes, ceili(full * 3), Vector3(0.35, 0.07, -0.06))
	return BookPaint.solid(shapes)


## The envelope for the rent gets thicker: [param full] goes from 0 to 1.
static func rent(full: float, landlord: String) -> Node3D:
	var thing := _envelope(RENT, full)
	var front := _front(full)
	BookPaint.write(thing, "الإيجار", Vector2(0.5, 0.2), Vector3(0.04, 0.33, front))
	BookPaint.write(thing, _for_whom(landlord), Vector2(0.56, 0.11), Vector3(0.04, 0.14, front), BookPaint.RED_INK)
	return thing


## The envelope for somebody who works here. Returns it, with the stamp as its child "Seal" once it is paid.
static func wage(who: String, is_paid: bool) -> Node3D:
	var full := 0.5 if is_paid else 0.0
	var thing := _envelope(WAGE, full)
	BookPaint.write(thing, who, Vector2(0.48, 0.16 if is_paid else 0.2), Vector3(0.05, 0.23, _front(full)) if is_paid
		else Vector3(0, 0.18, _front(full)))
	if is_paid:
		var seal := BookPaint.seal(0.085)
		seal.name = "Seal"
		seal.position = Vector3(-0.15, 0.085, _front(full) + 0.004)
		seal.rotation.z = 0.16
		thing.add_child(seal)
	return thing


## الحاج becomes للحاج.
static func _for_whom(who: String) -> String:
	return "لل" + who.substr(2) if who.begins_with("ال") else "ل" + who


static func _front(full: float) -> float:
	return 0.014 + full * 0.05


static func _envelope(size: Vector2, full: float) -> MeshInstance3D:
	var shapes := Shapes.new()
	var deep := 0.02 + full * 0.1
	shapes.box(BookPaint.dark_manila, Vector3(size.x, size.y, deep), Vector3(0, size.y / 2.0, 0))
	shapes.box(BookPaint.manila, Vector3(size.x - 0.03, size.y - 0.03, 0.004), Vector3(0, size.y / 2.0, deep / 2.0))
	if full > SEEN:
		var paints := [BookPaint.green_note, BookPaint.brown_note, BookPaint.blue_note]
		for i in paints.size():
			var at := Vector3(0.02 * i - 0.02, size.y + 0.02 - i * 0.015, 0.02 - i * 0.025 * (0.3 + full))
			shapes.box(paints[i], Vector3(size.x * 0.78, 0.2, 0.012), at, Vector3(0, 0, 0.03 * (i - 1)))
	return BookPaint.solid(shapes)


static func _add_notes(shapes: Shapes, full: float) -> void:
	_add_bundle(shapes, 0, ceili(full * 5), Vector3(-0.24, 0.07, 0.14), 0.04)
	if full > 0.3:
		_add_bundle(shapes, 1, ceili(full * 4), Vector3(-0.23, 0.07, -0.14), -0.05)
	if full > 0.6:
		_add_bundle(shapes, 2, 2, Vector3(-0.22, 0.07 + NOTE_HEIGHT * ceili(full * 5), 0.13), -0.1)


## Notes with a strip of paper around them.
static func _add_bundle(shapes: Shapes, note: int, count: int, at: Vector3, turn: float) -> void:
	if count == 0:
		return
	var high := NOTE_HEIGHT * count
	var middle := at + Vector3(0, high / 2.0, 0)
	var around := Vector3(0, turn, 0)
	shapes.box(BookPaint.old_paper, Vector3(BUNDLE.x, high, BUNDLE.y), middle, around)
	shapes.plane(CafePaint.cover(NOTES[note]), BUNDLE, at + Vector3(0, high + 0.001, 0), around)
	shapes.box(BookPaint.paper, Vector3(0.07, high + 0.006, BUNDLE.y + 0.006), middle, around)


static func _add_coins(shapes: Shapes, count: int, at: Vector3) -> void:
	for i in count:
		var place := at + Vector3(0.006 * sin(i * 3), 0.008 + i * COIN.y, 0.006 * cos(i * 2))
		shapes.cylinder(CafePaint.brass if i % 4 else CafePaint.steel, COIN.x, COIN.x, 0.016, place, Vector3.ZERO, 14)
