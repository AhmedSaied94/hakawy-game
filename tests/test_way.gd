extends TestCase
## The way through a place: what it is made of, and how it follows the finger.

const STEP := 0.05

var _view := WayView.new()


func _enter_tree() -> void:
	Progress._file = "user://test_way.json"
	Progress.stars.clear()
	Progress.stars["cairo-01"] = 3
	add_child(_view)
	_view.size = Vector2(540, 960)
	_view.show_way("cairo", Content.all.nights_of("cairo"))


func _touch(at: Vector2, is_down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = is_down
	event.position = at
	_view._gui_input(event)


func _move(at: Vector2, by: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.relative = by
	_view._gui_input(event)


func test_stops_are_won_open_or_shut() -> void:
	equal(WayView.kind_of("cairo-01"), WayStop.Kind.WON)
	equal(WayView.kind_of("cairo-02"), WayStop.Kind.NOW)
	equal(WayView.kind_of("cairo-03"), WayStop.Kind.SHUT)


func test_every_place_has_a_land_that_can_be_built() -> void:
	is_true(Content.all.lands.size() >= 27, "all of Egypt")
	var nights := Content.all.nights_of("cairo").slice(0, 2)
	for place in Content.all.lands:
		_view.show_way(place, nights)
		is_true(_view._land.get_child_count() > 4, place)
	_view.show_way("nowhere", nights)
	is_true(_view._land.get_child_count() > 4, "a place without a land of its own")


func test_a_tap_finds_the_nearest_stop() -> void:
	var tapped := []
	_view.tapped.connect(func(index: int) -> void: tapped.append(index))
	_view.go_to(3, true)
	for index in [3, 4]:
		_touch(_view.place_of(index), true)
		_touch(_view.place_of(index), false)
	equal(tapped, [3, 4])
	_touch(Vector2(-900, -900), true)
	_touch(Vector2(-900, -900), false)
	equal(tapped.size(), 2, "and nothing far away:")


func test_the_finger_moves_the_way() -> void:
	_view.go_to(3, true)
	var middle := Vector2(270, 480)
	_touch(middle, true)
	_move(middle + Vector2(0, 96), Vector2(0, 96))
	_touch(middle + Vector2(0, 96), false)
	is_true(_view._at > 3.3, "down brings what lies ahead, %s" % _view._at)
	_view._at = 99.0
	_view._process(STEP)
	equal(_view._at, 11.0, "not past the last one:")


func test_a_finger_that_goes_sideways_turns_the_page() -> void:
	var turns := []
	_view.swiped.connect(func(by: int) -> void: turns.append(by))
	for way: float in [200.0, -200.0, 60.0]:
		_touch(Vector2(270, 480), true)
		_move(Vector2(270 + way, 480), Vector2(way, 0))
		_touch(Vector2(270 + way, 480), false)
	equal(turns, [1, -1])


func test_the_view_glides_to_a_stop() -> void:
	_view.go_to(0, true)
	_view.go_to(6)
	_view._process(STEP)
	is_true(_view._at > 0.0 and _view._at < 6.0, "on its way")
	for i in 100:
		_view._process(STEP)
	equal(_view._at, 6.0)
