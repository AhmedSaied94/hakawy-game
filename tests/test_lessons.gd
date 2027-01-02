extends TestCase
## The first night of somebody who never played.

const FILE := "user://test_lessons.json"

var _screen: ShiftScreen
var _taught: PackedStringArray = []


func _enter_tree() -> void:
	Progress._file = FILE
	_forget()
	_screen = load("res://game/shift_screen.tscn").instantiate()
	_screen.night = Content.night("cairo-01")
	add_child(_screen)
	_screen.set_process(false)


## The screen makes its night when it is ready, which is before this one is.
func _ready() -> void:
	# The same guests every time. Some others are so slow that a power is won before they pay.
	_screen._shift._random.seed = 1


func _exit_tree() -> void:
	_forget()


func _forget() -> void:
	Progress.lessons.clear()
	Progress.stars.clear()


## Lets the night go on until the teacher says something or the time is over. Whoever wants a
## drink gets it, as soon as the player knows how.
func _until_lesson(seconds := 120.0) -> String:
	for i in int(seconds / 0.05):
		_screen._process(0.05)
		if _screen._is_lesson:
			return _screen._teacher.lesson()
		if Progress.knows("order") and _table_of(Guest.State.WAITING) >= 0:
			_screen._tap(_table_of(Guest.State.WAITING))
	return ""


func _table_of(state: Guest.State) -> int:
	return _screen._shift.guests.find_custom(func(guest: Guest) -> bool: return guest != null and guest.state == state)


func test_the_first_guest_is_a_whole_lesson() -> void:
	equal(_until_lesson(), "order", "first:")
	_screen._tap(_table_of(Guest.State.WAITING))
	equal(_until_lesson(), "pay", "then:")
	_screen._tap(_table_of(Guest.State.PAYING))
	equal(_until_lesson(), "change", "at the till:")
	is_true(_screen._teacher.get_node("%Words").text.contains(str(_screen._panel.guest.bill)), "the card tells the bill")
	_screen._panel.paid.emit(1.0)
	for lesson in Progress.FIRST_LESSONS:
		is_true(Progress.knows(lesson), lesson)


func test_the_night_stands_still_during_a_lesson() -> void:
	_until_lesson()
	var before := _screen._shift.time
	for i in 20:
		_screen._process(0.1)
	equal(_screen._shift.time, before, "time:")
	_screen._tap(_table_of(Guest.State.WAITING))
	_screen._process(0.1)
	is_true(_screen._shift.time > before, "then it goes on")


func test_a_guest_who_drinks_teaches_nothing() -> void:
	_until_lesson()
	var table := _table_of(Guest.State.WAITING)
	_screen._shift.guests[table].state = Guest.State.DRINKING
	_screen._tap(table)
	is_true(not Progress.knows("pay") and not Progress.knows("order"), "nothing was learned")


func test_the_hand_points_at_the_biggest_note_that_fits() -> void:
	var guest := Guest.new()
	guest.bill = 15
	_screen._shift.guests[0] = guest
	_screen._open_cash(0)
	var till: CashPanel = _screen._panel
	# The notes get their places with the next picture.
	await get_tree().process_frame
	var sums := till.sums()
	equal(sums[1] - sums[0], sums[2], "what is left to give:")
	var values: Array[int] = []
	for note: Banknote in till.get_node("%Notes").get_children():
		if note.value <= sums[2]:
			values.append(note.value)
		if note.get_global_rect().get_center() == till.next_note():
			equal(note.value, values.max(), "the note:")


func test_whoever_played_before_needs_no_lessons() -> void:
	Progress.stars["cairo-01"] = 1
	is_true(Progress.knows("order") and not Progress.knows("power"), "the first lessons are old news")
	for i in Progress.OLD_HAND:
		Progress.stars["night-%d" % i] = 1
	is_true(Progress.knows("power"), "and later all of them")


func test_every_card_stays_on_the_screen() -> void:
	var teacher := _screen._teacher
	for spot: Vector2 in [Vector2.ZERO, teacher.size, Vector2(teacher.size.x, 0), teacher.size / 2.0]:
		teacher.teach("order", spot)
		await get_tree().process_frame
		teacher.teach("order", spot)
		var card: Control = teacher.get_node("%Card")
		is_true(card.size.y < 200.0, "as high as its words, not %d" % card.size.y)
		is_true(Rect2(Vector2.ZERO, teacher.size).encloses(card.get_rect()), "card at %s for %s" % [card.get_rect(), spot])


func test_a_pause_stops_the_night_and_the_drums() -> void:
	Progress.stars["cairo-01"] = 1
	while _screen._shift.time == 0.0:
		_screen._process(0.1)
	var before := _screen._shift.time
	_screen.pause()
	_screen.pause()
	_screen._process(1.0)
	equal(_screen._shift.time, before, "time:")
	equal(_screen._panels.process_mode, Node.PROCESS_MODE_DISABLED, "panels:")
	_screen._tap(0)
	is_true(_screen._panel == null, "no tap goes through")
	_screen.go_back()
	_screen._process(0.1)
	is_true(_screen._shift.time > before, "then it goes on")


func test_a_power_is_shown_when_there_is_one() -> void:
	Progress.stars["cairo-01"] = 1
	_screen._process(0.1)
	is_true(not _screen._is_lesson, "no power, no lesson")
	_screen._shift.powers = 1
	_screen._process(0.1)
	equal(_screen._teacher.lesson(), "power")
	_screen._use_power(0)
	_screen._process(0.1)
	is_true(Progress.knows("power") and not _screen._is_lesson, "used and learned")


func test_a_pause_lets_go_of_the_glass() -> void:
	Progress.stars["cairo-01"] = 1
	var order := DrinkOrder.new()
	order.drinks = ["tea"]
	_screen._open_pour(order)
	var pour: PourPanel = _screen._panel
	pour._start()
	pour._process(0.1)
	var level := pour._level
	_screen.pause()
	_screen.go_back()
	pour._process(0.5)
	equal(pour._level, level, "nobody pours:")
	is_true(not pour._is_done, "and the player can go on")
