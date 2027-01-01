class_name DeskThings
## What stands on the desk of the café, and on the wall behind it. One metre here is about 30 cm.

const CALENDAR := Vector2(0.84, 1.12)
const DAY_SHEET := Vector2(0.74, 0.92)
const PROVERB := "القرش الأبيض ينفع في اليوم الأسود"
const BILL := Vector2(0.4, 0.5)
const BILL_HEIGHT := 0.035
## More than that do not stay on the spike.
const MOST_BILLS := 20


static func desk() -> Node3D:
	var shapes := Shapes.new()
	shapes.plane(BookPaint.wall, Vector2(16, 1.5), Vector3(0, 0.2, -1.45), Vector3(PI / 2.0, 0, 0))
	shapes.box(CafePaint.dark_wood, Vector3(16, 0.08, 0.16), Vector3(0, 0.98, -1.48))
	shapes.box(CafePaint.plaster, Vector3(16, 6, 0.1), Vector3(0, 3.9, -1.52))
	shapes.box(CafePaint.wood, Vector3(10, 0.12, 3.2), Vector3(0, -0.06, 0.1))
	shapes.box(CafePaint.dark_wood, Vector3(10, 0.34, 0.08), Vector3(0, -0.22, 1.7))
	shapes.box(BookPaint.felt, Vector3(3.0, 0.012, 1.75), Vector3(0, 0.006, 0.55))
	for x: float in [-1.45, 1.45]:
		for z: float in [-0.27, 1.37]:
			shapes.box(CafePaint.brass, Vector3(0.2, 0.02, 0.2), Vector3(x, 0.008, z))
	return BookPaint.solid(shapes)


static func lamp() -> Node3D:
	var shapes := Shapes.new()
	shapes.lathe(CafePaint.brass, [Vector2(0.001, 0), Vector2(0.24, 0), Vector2(0.22, 0.05), Vector2(0.06, 0.09), Vector2(0.035, 0.12)])
	shapes.cylinder(CafePaint.brass, 0.025, 0.025, 0.95, Vector3(0, 0.58, 0), Vector3.ZERO, 8)
	shapes.cylinder(CafePaint.brass, 0.02, 0.02, 0.5, Vector3(0, 1.05, 0.1), Vector3(PI / 2.0, 0, 0), 8)
	shapes.ball(CafePaint.enamel_green, 0.36, Vector3(0, 1.04, 0.3), Vector3(1.45, 0.55, 0.62), 20)
	shapes.ball(CafePaint.lamp, 0.17, Vector3(0, 0.93, 0.32), Vector3(1.9, 0.5, 0.7))
	return BookPaint.solid(shapes)


static func stamp() -> Node3D:
	var shapes := Shapes.new()
	shapes.lathe(CafePaint.wood, [Vector2(0.001, 0), Vector2(0.1, 0), Vector2(0.1, 0.07), Vector2(0.05, 0.1), Vector2(0.035, 0.2),
		Vector2(0.06, 0.27), Vector2(0.05, 0.34), Vector2(0.001, 0.36)], Vector3(0, 0.03, 0), 1.0, 16)
	shapes.cylinder(CafePaint.leather, 0.1, 0.1, 0.03, Vector3(0, 0.015, 0), Vector3.ZERO, 16)
	return BookPaint.solid(shapes)


static func ink_pad() -> Node3D:
	var shapes := Shapes.new()
	shapes.box(CafePaint.tin, Vector3(0.42, 0.05, 0.3), Vector3(0, 0.025, 0))
	shapes.box(BookPaint.ink_pad, Vector3(0.36, 0.02, 0.24), Vector3(0, 0.05, 0))
	shapes.box(CafePaint.tin, Vector3(0.42, 0.02, 0.3), Vector3(0, 0.15, -0.19), Vector3(1.2, 0, 0))
	return BookPaint.solid(shapes)


static func inkwell() -> Node3D:
	var shapes := Shapes.new()
	shapes.box(BookPaint.ink_pad, Vector3(0.19, 0.09, 0.19), Vector3(0, 0.06, 0))
	shapes.cylinder(CafePaint.brass, 0.07, 0.07, 0.06, Vector3(0, 0.19, 0), Vector3.ZERO, 12)
	shapes.box(CafePaint.glass, Vector3(0.24, 0.16, 0.24), Vector3(0, 0.08, 0))
	return BookPaint.solid(shapes)


static func pen() -> Node3D:
	var shapes := Shapes.new()
	var lying := Vector3(0, 0.5, PI / 2.0)
	shapes.cylinder(CafePaint.ebony, 0.012, 0.02, 0.62, Vector3(0, 0.03, 0), lying, 8)
	shapes.cylinder(CafePaint.brass, 0.004, 0.012, 0.1, Vector3(-0.31, 0.03, 0.17), lying, 8)
	return BookPaint.solid(shapes)


## Paid bills on a spike, the way every old shop kept them.
static func spike(bills: int) -> Node3D:
	var shapes := Shapes.new()
	shapes.lathe(CafePaint.iron, [Vector2(0.001, 0), Vector2(0.2, 0), Vector2(0.19, 0.04), Vector2(0.05, 0.07), Vector2(0.001, 0.075)])
	shapes.cylinder(CafePaint.steel, 0.007, 0.013, 0.95, Vector3(0, 0.5, 0), Vector3.ZERO, 8)
	bills = mini(bills, MOST_BILLS)
	for i in bills:
		var at := Vector3(0.03 * sin(i * 2.3), 0.12 + i * BILL_HEIGHT, 0.04 * cos(i * 1.7))
		var turn := Vector3(0.05 * sin(i), i * 1.13, 0.05 * cos(i * 1.9))
		shapes.box(BookPaint.paper if i % 3 else BookPaint.old_paper, Vector3(BILL.x, 0.006, BILL.y), at, turn)
	var thing := BookPaint.solid(shapes)
	if bills:
		var top := (bills - 1) * 1.13
		var paid := BookPaint.seal(0.1)
		paid.transform = Transform3D(Basis.from_euler(Vector3(0, top, 0)) * Basis.from_euler(BookPaint.FLAT),
			Vector3(0.03 * sin((bills - 1) * 2.3), 0.13 + (bills - 1) * BILL_HEIGHT, 0.1))
		thing.add_child(paid)
	return thing


## The tear-off calendar: how many nights are left until everybody is paid. Nothing is left on the day itself.
static func calendar(nights: int) -> Node3D:
	var shapes := Shapes.new()
	shapes.box(CafePaint.wood, Vector3(CALENDAR.x, CALENDAR.y, 0.05), Vector3(0, CALENDAR.y / 2.0, 0))
	shapes.plane(BookPaint.sheet, DAY_SHEET, Vector3(0, 0.5, 0.032), Vector3(PI / 2.0, 0, 0))
	shapes.box(CafePaint.red_lac, Vector3(DAY_SHEET.x, 0.17, 0.006), Vector3(0, 0.875, 0.034))
	shapes.box(CafePaint.brass, Vector3(DAY_SHEET.x, 0.05, 0.03), Vector3(0, 1.0, 0.035))
	shapes.cylinder(CafePaint.iron, 0.03, 0.03, 0.05, Vector3(0, 1.1, 0.03), Vector3(PI / 2.0, 0, 0), 8)
	var thing := BookPaint.solid(shapes)
	BookPaint.write(thing, "يوم القبض", Vector2(0.58, 0.13), Vector3(0, 0.87, 0.045), Color("f8ecd0"))
	BookPaint.write(thing, "فاضل" if nights else "النهارده", Vector2(0.5, 0.12), Vector3(0, 0.71, 0.045))
	var number := BookPaint.in_old_digits(nights) if nights else "ادفع"
	BookPaint.write(thing, number, Vector2(0.6, 0.46 if nights else 0.3), Vector3(0, 0.45, 0.045), BookPaint.RED_INK)
	var unit: String = ["وقفّل الحساب", "ليلة", "ليلتين"][nights] if nights < 3 else "ليالي"
	BookPaint.write(thing, unit, Vector2(0.58, 0.12), Vector3(0, 0.2, 0.045))
	BookPaint.write(thing, PROVERB, Vector2(0.64, 0.055), Vector3(0, 0.08, 0.045), Color("5d4630"))
	return thing
