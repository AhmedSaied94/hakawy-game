class_name BookPaint
## Paper, ink and old banknotes: what the accounts of the café are made of.

const INK := Color("1f3358")
const RED_INK := Color("8e1f1c")
const PENCIL := Color("33231a")
const STAMP_INK := Color("681e78")
const SHEET := preload("res://art/ui/old/paper.webp")
const WALL_REPEATS := 4.0
const FLAT := Vector3(-PI / 2.0, 0, 0)
const OLD_DIGITS := "٠١٢٣٤٥٦٧٨٩"

static var paper := CafePaint.plain(Color("eadfbe"))
static var old_paper := CafePaint.plain(Color("dcc994"))
static var manila := CafePaint.plain(Color("c79a5b"))
static var dark_manila := CafePaint.plain(Color("a97c40"))
static var cloth := CafePaint.plain(Color("2d4f42"))
static var felt := CafePaint.plain(Color("274a3f"))
static var ink_pad := CafePaint.plain(Color("4a2f6e"))
static var green_note := CafePaint.plain(Color("7d9068"))
static var brown_note := CafePaint.plain(Color("a3744e"))
static var blue_note := CafePaint.plain(Color("6b8a94"))
static var sheet := _sheet()
## The same peeling oil paint as in the café, for a wall much wider than high.
static var wall := _wall()


## A thing that is built out of [Shapes].
static func solid(shapes: Shapes) -> MeshInstance3D:
	var thing := MeshInstance3D.new()
	thing.mesh = shapes.build()
	return thing


## Writes on something. [param room] is how wide the words may get, and how high the letters are.
static func write(on: Node3D, words: String, room: Vector2, at: Vector3, ink := PENCIL, turn := Vector3.ZERO) -> Label3D:
	var label := SignLetters.new(words, room.x, ink, ink)
	label.outline_size = 0
	label.pixel_size = minf(label.pixel_size, room.y / SignLetters.LETTERS)
	label.position = at
	label.rotation = turn
	on.add_child(label)
	return label


## The purple stamp on everything that is paid.
static func seal(high: float) -> Node3D:
	var shapes := Shapes.new()
	var ink := CafePaint.bulb(STAMP_INK)
	var frame := Vector2(high * 2.7, high * 1.4)
	var line := high * 0.1
	for side: float in [-0.5, 0.5]:
		shapes.box(ink, Vector3(frame.x + line, line, 0.002), Vector3(0, frame.y * side, 0))
		shapes.box(ink, Vector3(line, frame.y + line, 0.002), Vector3(frame.x * side, 0, 0))
	var stamp := solid(shapes)
	write(stamp, "خالص", Vector2(frame.x * 0.9, high), Vector3(0, 0, 0.003), STAMP_INK)
	return stamp


## A number as it was written in those days: 42 becomes ٤٢.
static func in_old_digits(number: int) -> String:
	var written := ""
	for digit in str(absi(number)):
		written += OLD_DIGITS[int(digit)]
	return written


## Paper with stains on it. Its torn edge is left out.
static func _sheet() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = SHEET
	paint.roughness = 0.95
	paint.uv1_scale = Vector3(0.9, 0.9, 1)
	paint.uv1_offset = Vector3(0.05, 0.05, 0)
	return paint


static func _wall() -> StandardMaterial3D:
	var paint: StandardMaterial3D = CafePaint.dado.duplicate()
	paint.uv1_scale = Vector3(WALL_REPEATS, 1, 1)
	return paint
