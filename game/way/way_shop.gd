class_name WayShop
## A shop beside the way. It opens when its night can be played. Until then its iron shutter is down.

const WIDTH := 2.3
const DEEP := 1.8
## Heights of the houses. The low one leaves the view on the water free.
const HEIGHTS: Array[float] = [2.9, 3.4, 3.9]
const LOW := 2.5
const SIGN_AT := Vector3(0, 2.14, 0.085)
const SIGN_WIDTH := 1.8
const STRIPES := 6
const FRUITS := 10
const SIGNS: Array[Color] = [Color("96291f"), Color("2b6d66"), Color("8a5a1c"), Color("2c4f6e"), Color("6a1f38"), Color("4d6a35")]


## Builds it where [member Shapes.frame] is. [param index] decides what it looks like.
static func add(shapes: Shapes, index: int, is_open: bool, is_low: bool) -> void:
	var walls: Array[Material] = [CafePaint.plaster, CafePaint.sand_plaster, CafePaint.rose_plaster,
		CafePaint.blue_plaster, CafePaint.green_plaster]
	var wall := walls[index % walls.size()]
	var height := LOW if is_low else HEIGHTS[index * 7 % HEIGHTS.size()]
	shapes.box(wall, Vector3(WIDTH, height, DEEP), Vector3(0, height / 2.0, -DEEP / 2.0))
	shapes.box(CafePaint.wood, Vector3(WIDTH + 0.16, 0.12, DEEP + 0.16), Vector3(0, height + 0.02, -DEEP / 2.0))
	shapes.box(wall, Vector3(WIDTH, 0.28, 0.1), Vector3(0, height + 0.2, -0.06))
	shapes.box(CafePaint.dark_wood, Vector3(1.9, 1.5, 0.06), Vector3(0, 0.8, 0))
	if is_open:
		_add_window(shapes, index)
	else:
		_add_shutter(shapes)
	_add_cloth(shapes, index, is_open)
	shapes.box(CafePaint.dark_wood, Vector3(2.16, 0.5, 0.08), Vector3(0, SIGN_AT.y, 0.04))
	shapes.box(CafePaint.gilt if is_open else CafePaint.tin, Vector3(2.08, 0.44, 0.02), Vector3(0, SIGN_AT.y, 0.075))
	shapes.box(CafePaint.plain(SIGNS[index % SIGNS.size()]), Vector3(2.0, 0.37, 0.02), Vector3(0, SIGN_AT.y, 0.08))
	if height > HEIGHTS[0] + 0.1:
		for x: float in [-0.55, 0.55]:
			_add_upper_window(shapes, Vector3(x, height - 0.52, 0), is_open)


## The name on its sign.
static func letters(words: String) -> SignLetters:
	var label := SignLetters.new(words, SIGN_WIDTH, Color("f6d98c"), Color("22100a"))
	label.position = SIGN_AT + Vector3(0, 0, 0.02)
	return label


static func _add_window(shapes: Shapes, index: int) -> void:
	shapes.box(CafePaint.glass_gold, Vector3(1.66, 1.2, 0.03), Vector3(0, 0.85, 0.03))
	for i in 3:
		shapes.box(CafePaint.dark_wood, Vector3(0.05, 1.2, 0.05), Vector3((i - 1) * 0.55, 0.85, 0.05))
	shapes.box(CafePaint.crate, Vector3(1.5, 0.3, 0.42), Vector3(0, 0.22, 0.3))
	var goods: Array[Material] = [CafePaint.ginger, CafePaint.red, CafePaint.grass, CafePaint.canary]
	for i in FRUITS:
		var row := i / 5
		shapes.ball(goods[(i + index) % goods.size()], 0.085, Vector3(-0.56 + i % 5 * 0.28, 0.41 + row * 0.05, 0.37 - row * 0.17), Vector3.ONE, 9)
	shapes.cylinder(CafePaint.brass, 0.02, 0.12, 0.09, Vector3(0, 1.52, 0.62), Vector3.ZERO, 8)
	shapes.ball(CafePaint.lamp, 0.07, Vector3(0, 1.44, 0.62), Vector3.ONE, 8)


static func _add_shutter(shapes: Shapes) -> void:
	for i in 12:
		shapes.cylinder(CafePaint.tin, 0.062, 0.062, 1.72, Vector3(0, 0.15 + i * 0.118, 0.02), Vector3(0, 0, PI / 2.0), 8)
	shapes.box(CafePaint.iron, Vector3(1.74, 0.07, 0.1), Vector3(0, 0.1, 0.05))
	shapes.box(CafePaint.brass, Vector3(0.2, 0.17, 0.08), Vector3(0, 0.2, 0.12))


static func _add_cloth(shapes: Shapes, index: int, is_open: bool) -> void:
	var cloths: Array[Material] = [CafePaint.red, CafePaint.teal, CafePaint.canary, CafePaint.blue_cloth, CafePaint.maroon, CafePaint.grass]
	var cloth: Material = cloths[index % cloths.size()] if is_open else CafePaint.cobble
	var width := 2.1 / STRIPES
	for i in STRIPES:
		var paint: Material = CafePaint.cream if i % 2 else cloth
		var x := (i - (STRIPES - 1) / 2.0) * width
		shapes.box(paint, Vector3(width, 0.03, 0.7), Vector3(x, 1.74, 0.32), Vector3(0.42, 0, 0))
		shapes.box(paint, Vector3(width, 0.12, 0.02), Vector3(x, 1.54, 0.64))


static func _add_upper_window(shapes: Shapes, at: Vector3, is_lit: bool) -> void:
	shapes.box(CafePaint.dark_wood, Vector3(0.5, 0.6, 0.05), at + Vector3(0, 0, 0.02))
	shapes.box(CafePaint.glass_gold if is_lit else CafePaint.coal, Vector3(0.36, 0.46, 0.03), at + Vector3(0, 0, 0.04))
	for side: float in [-1.0, 1.0]:
		shapes.box(CafePaint.enamel_green, Vector3(0.2, 0.6, 0.05), at + Vector3(0.34 * side, 0, 0.05), Vector3(0, -0.3 * side, 0))
