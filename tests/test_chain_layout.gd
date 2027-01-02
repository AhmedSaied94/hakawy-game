extends TestCase

const End := Domino.End
const ROUNDS := 150


## Plays a whole round and lays down every tile as the game does.
func lay_out(number: int, is_american: bool) -> ChainLayout:
	var luck := Luck.from_seed(number)
	var game := Domino.deal(4 if number % 2 else 2, is_american, luck)
	var layout := ChainLayout.new()
	var has_sides := false
	while game.outcome == null:
		var moves := game.moves()
		if moves.is_empty():
			if game.stock.is_empty() or game.hands.size() == 4:
				game.skip()
			else:
				game.draw()
			continue
		var move := moves[luck.randi_range(0, moves.size() - 1)]
		var tile: Vector2i = game.hands[game.turn][move.x]
		var end := End.FIRST if game.line.is_empty() else move.y as End
		var spot := layout.find(Domino.is_double(tile), end)
		layout.add(spot, end)
		game.play(move)
		if is_american and not has_sides and Domino.is_double(tile):
			has_sides = true
			layout.open_sides(spot)
	return layout


func test_the_first_tile_lies_in_the_middle() -> void:
	var layout := ChainLayout.new()
	equal(layout.find(false, End.FIRST).way, Vector2.RIGHT)
	var double := layout.find(true, End.FIRST)
	equal(double.way, Vector2.DOWN, "a double lies across:")
	layout.add(double, End.FIRST)
	equal(layout.find(false, End.RIGHT).at, Vector2(1.5, 0))
	equal(layout.find(false, End.LEFT).at, Vector2(-1.5, 0))
	equal(layout.find(false, End.LEFT).way, Vector2.LEFT, "the chain grows outwards:")
	layout.open_sides(double)
	equal(layout.find(false, End.UP).at, Vector2(0, -2))
	equal(layout.find(false, End.DOWN).at, Vector2(0, 2))


func test_it_turns_before_the_edge() -> void:
	var layout := ChainLayout.new()
	layout.add(layout.find(false, End.FIRST), End.FIRST)
	for i in 9:
		layout.add(layout.find(false, End.RIGHT), End.RIGHT)
	is_true(ChainLayout.FREE.encloses(layout.area().grow(-0.05)), "it stays on the table: %s" % layout.area())
	equal(layout.spots[-1].way, Vector2.LEFT, "and has come back:")


func test_looking_changes_nothing() -> void:
	var layout := ChainLayout.new()
	layout.add(layout.find(false, End.FIRST), End.FIRST)
	var spot := layout.find(false, End.RIGHT)
	layout.find(true, End.LEFT)
	equal(layout.find(false, End.RIGHT).at, spot.at)
	equal(layout.spots.size(), 1)


func test_it_gets_smaller_when_it_must() -> void:
	var layout := ChainLayout.new()
	layout.add(layout.find(false, End.FIRST), End.FIRST)
	equal(layout.zoom(), 1.0)
	var far := ChainLayout.Spot.new()
	far.at = Vector2(-ChainLayout.FREE.size.x + 1.0, 0)
	layout.spots.append(far)
	equal(layout.zoom(), 0.5)


func test_no_tile_lies_on_another() -> void:
	var sum := 0.0
	var smallest := 1.0
	var start := Time.get_ticks_msec()
	var tiles := 0
	for number in ROUNDS:
		var layout := lay_out(number, number % 3 == 0)
		tiles += layout.spots.size()
		for i in layout.spots.size():
			for j in i:
				var mine := layout.spots[i].rect().grow(-0.05)
				is_true(not mine.intersects(layout.spots[j].rect()), "round %d: %d lies on %d" % [number, i, j])
		sum += layout.zoom()
		smallest = minf(smallest, layout.zoom())
	print("zoom %.2f, at least %.2f, %.1f ms for a tile" % [sum / ROUNDS, smallest, float(Time.get_ticks_msec() - start) / tiles])
	is_true(sum / ROUNDS > 0.8, "most rounds are easy to read: %.2f" % (sum / ROUNDS))
	is_true(smallest > 0.45, "and every one can be read: %.2f" % smallest)
