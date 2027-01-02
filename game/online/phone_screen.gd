class_name PhoneScreen
extends MarginContainer
## The telephone of the café: the player calls a friend by the number of their table, opens one of their
## own, or waits for anybody.

signal left
## Somebody sits at the other end of [param line].
signal seated(line: FarTable)
## The player plays with somebody in the café until somebody comes to the table of [param line].
signal meanwhile(line: FarTable)

enum At { DOOR, OPEN, DIAL, SEEK, NAME }

const Trouble := FarTable.Trouble
const TITLES: Dictionary[At, String] = {At.DOOR: "العب مع الناس", At.OPEN: "ترابيزتك محجوزة", At.DIAL: "لفّ النمرة", At.SEEK: "أي حد فاضي",
	At.NAME: "اسمك في القهوة"}
const TROUBLES: Dictionary[Trouble, String] = {Trouble.NO_INTERNET: "الخط مقطوع. شوف النت عندك وجرّب تاني.",
	Trouble.NO_SUCH_TABLE: "النمرة دي مش موجودة. اتأكد من صاحبك.", Trouble.TAKEN: "الترابيزة دي اتملت خلاص.",
	Trouble.OTHER_VERSION: "واحد فيكم لعبته قديمة. حدّثوها وجرّبوا تاني."}
const DIGITS := 5
const WHATSAPP := "https://wa.me/?text="
const INVITATION := "تعالى نلعب %s في حكاوي القهاوي! نمرة ترابيزتي %s"
const BAD_INK := Color("f0a58f")
const GOOD_INK := Color("ffe08a")
## Seconds to read who answered.
const ANSWER := 1.4

static var last_kind := 0

var _at := At.DOOR
var _line: FarTable
var _dialled := ""
## The dial has to come back before the next number.
var _is_turning := false
## Somebody has come. There is no way back now.
var _is_answered := false

@onready var _view: PhoneView = %View
@onready var _rows: Dictionary[At, Control] = {At.DOOR: %Door, At.OPEN: %Open, At.DIAL: %Dial, At.SEEK: %Seek, At.NAME: %Name}


func _ready() -> void:
	%Leave.pressed.connect(go_back)
	%Change.pressed.connect(_show_names)
	%OpenTable.pressed.connect(_open_table)
	%HaveNumber.pressed.connect(_show_dial)
	%Anybody.pressed.connect(_seek)
	%Send.pressed.connect(_send)
	%Copy.pressed.connect(_copy)
	%Close.pressed.connect(show_door)
	%Wipe.pressed.connect(_show_dial)
	%Meanwhile.pressed.connect(_play_meanwhile)
	%Stop.pressed.connect(show_door)
	%Done.pressed.connect(show_door)
	_view.dialled.connect(_dial)
	_fill_kinds()
	_fill_faces()
	for step: Array in [[%TitleBefore, "title", -1], [%TitleAfter, "title", 1], [%FirstBefore, "name", -1], [%FirstAfter, "name", 1]]:
		step[0].pressed.connect(_step.bind(step[1], step[2]))
	show_door()


func _exit_tree() -> void:
	_hang_up()


func _process(_delta: float) -> void:
	if _at == At.OPEN and _line and _line.number:
		var left := ceili(_line.seconds_left())
		@warning_ignore("integer_division")
		%Waiting.text = "مستنيين صاحبك.. فاضل %d:%02d" % [left / 60, left % 60]


## The back button, of the screen and of the phone.
func go_back() -> void:
	if _is_answered:
		return
	if _at == At.DOOR:
		left.emit()
	else:
		show_door()


func show_door(trouble := "") -> void:
	_hang_up()
	_go(At.DOOR)
	_view.show_phone()
	%Me.text = FarBook.ours().me.full()
	%Trouble.text = trouble
	%Trouble.visible = not trouble.is_empty()


func _go(at: At) -> void:
	_at = at
	for place in _rows:
		_rows[place].visible = place == at
	%Heading.text = TITLES[at]
	%FreeChair.visible = at == At.SEEK
	%Boxes.visible = at == At.DIAL


func _hang_up() -> void:
	if _line:
		_line.seated.disconnect(_sit_down)
		_line.gave_up.disconnect(_nobody_came)
		_line.leave()
		_line = null


func _call() -> void:
	_hang_up()
	_line = FarService.table(last_kind)
	_line.seated.connect(_sit_down)
	_line.gave_up.connect(_nobody_came)
	# It may take a moment longer than this screen to leave a table in order.
	get_tree().root.add_child(_line)


func _open_table() -> void:
	_go(At.OPEN)
	_view.show_phone()
	_set_open(false)
	%Waiting.text = "بنحجزلك ترابيزة.."
	_call()
	var line := _line
	var trouble := await line.open()
	if line != _line:
		return
	if trouble != Trouble.NONE:
		show_door(TROUBLES[trouble])
		return
	_view.show_number(line.number)
	_set_open(true)
	Sounds.play("paper")


func _set_open(is_open: bool) -> void:
	%Copy.text = "انسخ النمرة"
	for button: Button in [%Send, %Copy]:
		button.disabled = not is_open


func _send() -> void:
	var words := INVITATION % [DominoSitting.KINDS[last_kind], _line.number]
	OS.shell_open(WHATSAPP + words.uri_encode())


func _copy() -> void:
	DisplayServer.clipboard_set(_line.number)
	%Copy.text = "اتنسخت"


func _show_dial() -> void:
	_hang_up()
	_go(At.DIAL)
	_view.show_dial()
	_dialled = ""
	_is_turning = false
	_tell("النمرة اللي صاحبك ادّهالك، خمس أرقام.", Color.WHITE)
	_fill_boxes()


func _tell(words: String, ink: Color) -> void:
	%Word.text = words
	%Word.modulate = ink


func _dial(digit: int) -> void:
	if _is_turning or _dialled.length() >= DIGITS:
		return
	_dialled += str(digit)
	_fill_boxes()
	Sounds.play("tap")
	Settings.buzz(Feel.TAP)
	_is_turning = true
	var number := _dialled
	await create_tween().tween_interval(_view.turn_dial(digit)).finished
	if number != _dialled or _at != At.DIAL:
		return
	_is_turning = false
	if _dialled.length() == DIGITS:
		_ring()


func _ring() -> void:
	_tell("بيرن..", GOOD_INK)
	_call()
	var line := _line
	var trouble := await line.sit(_dialled)
	if line == _line and trouble != Trouble.NONE:
		_tell(TROUBLES[trouble], BAD_INK)
		Sounds.play("sulk")


func _fill_boxes() -> void:
	for i in DIGITS:
		var box: Label = %Boxes.get_child(i)
		box.text = _dialled.substr(i, 1)
		box.theme_type_variation = &"DigitNext" if i == _dialled.length() else &"Digit"


func _seek() -> void:
	_go(At.SEEK)
	_view.show_free_chair()
	%Seeking.text = "بندوّرلك على حد فاضي يلعب %s.." % DominoSitting.KINDS[last_kind]
	_call()
	var line := _line
	var trouble := await line.seek()
	if line == _line and trouble != Trouble.NONE:
		show_door(TROUBLES[trouble])


func _nobody_came() -> void:
	show_door("محدش جه المرة دي. جرّب كمان شوية.")


func _play_meanwhile() -> void:
	var line := _let_go()
	meanwhile.emit(line)


## Somebody answers. The player reads who, and then the game goes on at the table.
func _sit_down() -> void:
	_is_answered = true
	var other := _line.other
	if _at == At.DIAL:
		_tell("%s %s! اتفضل اقعد." % [other.full(), "ردّت" if other.is_woman() else "ردّ"], GOOD_INK)
	else:
		%Waiting.text = "%s %s!" % [other.full(), "وصلت" if other.is_woman() else "وصل"]
		%Seeking.text = %Waiting.text
	_at = At.NAME
	Sounds.play("win")
	Settings.buzz(Feel.WIN)
	for button: Button in find_children("*", "Button", true, false):
		button.disabled = true
	await create_tween().tween_interval(ANSWER).finished
	seated.emit(_let_go())


## The line goes on without this screen.
func _let_go() -> FarTable:
	var line := _line
	line.seated.disconnect(_sit_down)
	line.gave_up.disconnect(_nobody_came)
	_line = null
	return line


func _fill_kinds() -> void:
	var group := ButtonGroup.new()
	for i in DominoSitting.KINDS.size():
		var card := _choice(DominoSitting.KINDS[i], group, i == last_kind)
		card.custom_minimum_size.y = 56
		card.pressed.connect(func() -> void: last_kind = i)
		%Kinds.add_child(card)


func _fill_faces() -> void:
	var group := ButtonGroup.new()
	for i in FarName.FACES.size():
		var card := _choice(Content.person_name(FarName.FACES[i]), group, i == FarBook.ours().me.face)
		card.custom_minimum_size.y = 54
		card.pressed.connect(_take_face.bind(i))
		%Faces.add_child(card)


static func _choice(words: String, group: ButtonGroup, is_picked: bool) -> PickCard:
	var card := PickCard.new()
	card.button_group = group
	card.text = words
	card.add_theme_font_size_override(&"font_size", 20)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.button_pressed = is_picked
	return card


func _show_names() -> void:
	_go(At.NAME)
	_show_me()


func _take_face(face: int) -> void:
	FarBook.ours().me.face = face
	_show_me()
	var who := FarBook.ours().me.who()
	var recording := Content.line(who, FarTalk.line(who, 0))
	Sounds.speech.say(recording, who, Speech.Urgency.ANSWER)
	if recording:
		_view.say(recording.get_length())


func _step(what: String, by: int) -> void:
	var me := FarBook.ours().me
	me.set(what, posmod(me.get(what) + by, FarName.CHOICES))
	_show_me()


func _show_me() -> void:
	var me := FarBook.ours().me
	FarBook.ours().save()
	_view.show_name(me)
	%Title.text = me.title_text()
	%First.text = me.short()
