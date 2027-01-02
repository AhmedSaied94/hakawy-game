extends TestCase
## Matches at the table, with the pieces on it: nobody gets stuck, and a finger does what it should.

## Nearly over, so that it does not take long.
const KEPT: Dictionary[String, Dictionary] = {
	"domino": {"mine": 88, "theirs": 90, "starter": 1, "carried": 0},
	"tawla": {"mine": 2, "theirs": 2, "starter": 1, "carried": 0},
	"31": {"mine": 30, "theirs": 30, "starter": 0, "carried": 0},
}

const PHONE := Vector2i(540, 960)
const MOST_TILES := 21
const MOST_CARDS := 13

var _view: TableView


func _exit_tree() -> void:
	Sitting.pace = 1.0


func _sit(sitting: Sitting, kind: int, seats: int, kept := {}) -> Sitting:
	# Every table has a phone of its own, or they would all lie in one place.
	var phone := SubViewport.new()
	phone.size = PHONE
	phone.own_world_3d = true
	add_child(phone)
	_view = TableView.new()
	phone.add_child(_view)
	sitting.view = _view
	sitting.kind = kind
	sitting.seats = seats
	sitting.kept = kept
	sitting.luck.seed = 7
	_view.add_child(sitting)
	return sitting


## The way a screen goes: at the end of the frame.
func _leave() -> void:
	_view.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## A finger on a piece.
func _touch(thing: Node3D) -> void:
	_view.touched.emit(_view.on_screen(thing.global_position))


func test_every_match_comes_to_its_end() -> void:
	Sitting.pace = 0.0
	var ends := {}
	var matches: Array[Sitting] = [_sit(DominoSitting.new(), 0, 2, KEPT.domino), _sit(DominoSitting.new(), 1, 2, KEPT.domino),
		_sit(DominoSitting.new(), 0, 4, KEPT.domino), _sit(DominoSitting.new(), 1, 4, KEPT.domino),
		_sit(TawlaSitting.new(), Tawla.Kind.ORDINARY, 2, KEPT.tawla), _sit(TawlaSitting.new(), Tawla.Kind.LOCKED, 2, KEPT.tawla),
		_sit(TawlaSitting.new(), Tawla.Kind.THIRTY_ONE, 2, KEPT["31"]), _sit(KomiSitting.new(), 0, 2, KEPT.domino),
		_sit(ShayebSitting.new(), 1, 4)]
	for sitting in matches:
		sitting.finished.connect(func(is_won: bool) -> void: ends[sitting] = is_won)
		sitting.play()
	is_true(await wait_for(func() -> bool: return ends.size() == matches.size(), 60.0), "all of them end")
	for sitting in matches:
		if sitting.target() > 0:
			var state := sitting.state()
			var best := maxi(state.mine, state.theirs)
			is_true(best >= sitting.target(), "%s ends at %d" % [sitting.title(), best])
			equal(ends.get(sitting), state.mine > state.theirs, sitting.title())


func test_everybody_can_read_how_it_is_played() -> void:
	for sitting: Sitting in [_sit(DominoSitting.new(), 0, 2), _sit(DominoSitting.new(), 1, 4), _sit(TawlaSitting.new(), 0, 2),
			_sit(TawlaSitting.new(), 1, 2), _sit(TawlaSitting.new(), 2, 2), _sit(KomiSitting.new(), 0, 2), _sit(ShayebSitting.new(), 1, 4)]:
		is_true(sitting.help().size() >= 3, sitting.title())
		equal(sitting.others().size(), sitting.seats - 1, sitting.title())


func test_a_tile_is_lifted_first_and_then_put_down() -> void:
	Sitting.pace = 0.02
	# The player begins, and may take any tile.
	var domino: DominoSitting = _sit(DominoSitting.new(), 0, 2, {"mine": 0, "theirs": 0, "starter": 0, "carried": 0})
	domino.play()
	is_true(await wait_for(func() -> bool: return domino._is_my_turn), "the player's turn")
	await get_tree().create_timer(0.1).timeout
	var tile := domino._mine[3]
	_touch(tile)
	equal(domino._picked, 3)
	equal(domino._ghosts.size(), 1, "it shows where it goes:")
	equal(domino._mine.size(), 7, "nothing was put down:")
	await get_tree().create_timer(0.1).timeout
	_touch(tile)
	is_true(await wait_for(func() -> bool: return domino.game.line.size() >= 1 and domino._mine.size() == 6), "the second touch puts it down")
	is_true(not tile in domino._mine and tile.get_parent() == domino._chain, "on the chain")
	await _leave()


func test_a_tile_that_fits_nowhere_stays() -> void:
	Sitting.pace = 0.02
	var domino: DominoSitting = _sit(DominoSitting.new(), 0, 2, {"mine": 0, "theirs": 0, "starter": 1, "carried": 0})
	var hints: PackedStringArray = []
	domino.hinted.connect(func(words: String) -> void: hints.append(words))
	domino.play()
	is_true(await wait_for(func() -> bool: return domino._is_my_turn or not domino.keys.is_empty()), "the player's turn")
	await get_tree().create_timer(0.1).timeout
	var moves := domino.game.moves() if domino._is_my_turn else [] as Array[Vector2i]
	var place := range(domino._mine.size()).find_custom(func(i: int) -> bool:
		return moves.all(func(move: Vector2i) -> bool: return move.x != i))
	is_true(domino._is_my_turn and place >= 0, "there is one that fits and one that does not")
	_touch(domino._mine[place])
	equal(hints[-1], "دي مش راكبة على حد")
	equal(domino._picked, -1)
	await _leave()


func test_everything_to_touch_is_on_the_screen() -> void:
	var screen := Rect2(Vector2.ZERO, PHONE).grow(-14.0)
	var tawla: TawlaSitting = _sit(TawlaSitting.new(), 0, 2)
	tawla.game = Tawla.set_up(Tawla.Kind.ORDINARY)
	await get_tree().process_frame
	for point in Tawla.BAR:
		var at := _view.on_screen(tawla._place(0, point, 0))
		is_true(screen.has_point(at), "point %d is at %s" % [point, at])
		equal(tawla._point_at(_view.on_table(at)), point)
	for player in 2:
		for i in Tawla.PIECES:
			is_true(screen.has_point(_view.on_screen(TawlaSitting._off(player, i))), "piece %d of %d that is done" % [i, player])
	var domino: DominoSitting = _sit(DominoSitting.new(), 0, 2)
	# Whoever has no luck draws the whole stock.
	domino._mine.resize(MOST_TILES)
	var cards: KomiSitting = _sit(KomiSitting.new(), 0, 2)
	await get_tree().process_frame
	for i in MOST_TILES:
		is_true(screen.has_point(_view.on_screen(domino._my_place(i).origin)), "tile %d" % i)
	for i in MOST_CARDS:
		is_true(screen.has_point(_view.on_screen(cards._my_place(i, MOST_CARDS).origin)), "card %d" % i)


func test_a_piece_that_is_touched_again_stays_lifted() -> void:
	var tawla: TawlaSitting = _sit(TawlaSitting.new(), 0, 2)
	tawla.game = Tawla.set_up(Tawla.Kind.ORDINARY)
	tawla.game.use_dice(Vector2i(2, 1))
	tawla._set_out()
	await get_tree().create_timer(0.4).timeout
	for point: int in [13, 8, 13, 13]:
		tawla._pick(point)
		await get_tree().create_timer(0.05).timeout
	await get_tree().create_timer(0.4).timeout
	var last: Node3D = tawla._pieces[0][13][-1]
	is_true(last.position.is_equal_approx(tawla._place(0, 13, 4) + TawlaSitting.LIFTED), "%s" % last.position)
	var other: Node3D = tawla._pieces[0][8][-1]
	is_true(other.position.is_equal_approx(tawla._place(0, 8, 2)), "the other one lies again")
	await _leave()


func test_the_dice_wait_for_the_player() -> void:
	Sitting.pace = 0.02
	var tawla: TawlaSitting = _sit(TawlaSitting.new(), 0, 2, {"mine": 0, "theirs": 0, "starter": 0, "carried": 0})
	tawla.play()
	is_true(await wait_for(func() -> bool: return not tawla.keys.is_empty()), "there is a button to throw them")
	equal(tawla.game.dice.size(), 0, "nothing was thrown yet:")
	tawla.keys[0].act.call()
	is_true(await wait_for(func() -> bool: return tawla._is_my_turn), "now the pieces can be moved")
	var before := tawla.game.key()
	tawla._choose(tawla.game.moves()[0])
	is_true(await wait_for(func() -> bool: return tawla._is_my_turn and tawla.game.key() != before), "a piece was moved")
	await _leave()


func test_leaving_in_the_middle_hurts_nobody() -> void:
	Sitting.pace = 0.0
	for sitting: Sitting in [DominoSitting.new(), TawlaSitting.new(), KomiSitting.new()]:
		sitting.skill = 1.0
		_sit(sitting, 0, 2)
		sitting.play()
		is_true(await wait_for(func() -> bool: return sitting._task >= 0), "somebody thinks")
		await _leave()
		is_true(not is_instance_valid(sitting), "and is gone")


func test_standing_up_costs_the_round() -> void:
	Sitting.pace = 0.02
	# The one across begins.
	var domino: DominoSitting = _sit(DominoSitting.new(), 0, 2, {"mine": 10, "theirs": 20, "starter": 1, "carried": 0})
	var told := []
	domino.round_ended.connect(func() -> void: told.append("round"))
	domino.decided.connect(func(is_won: bool) -> void: told.append(is_won))
	domino.play()
	is_true(not domino.is_in_a_round(), "nobody played yet")
	domino.stand_up()
	equal(told, [], "so it costs nothing:")
	is_true(await wait_for(func() -> bool: return domino.is_in_a_round()), "somebody played")
	var price := domino.score_after_leaving()
	is_true(price[0] == 10 and price[1] > 20, "%s" % price)
	domino.stand_up()
	domino.stand_up()
	equal(told, ["round"], "it is told once:")
	equal(domino.game.score, price)
	await _leave()


func test_a_round_that_was_over_is_not_lost_by_standing_up() -> void:
	var domino: DominoSitting = _sit(DominoSitting.new(), 0, 2)
	var told := []
	domino.decided.connect(func(is_won: bool) -> void: told.append(is_won))
	domino.game = Domino.deal(2, false, domino.luck, [99, 20], 0)
	domino.game.hands[0].resize(1)
	# The last tile is on its way to the table.
	domino._has_begun = true
	domino.game.play(domino.game.moves()[0])
	is_true(not domino.is_in_a_round(), "nobody is asked anymore")
	domino.stand_up()
	equal(told, [true], "the win counts:")
	await _leave()


func test_standing_up_from_the_old_king_is_a_loss() -> void:
	var shayeb: ShayebSitting = _sit(ShayebSitting.new(), 1, 4)
	var told := []
	shayeb.decided.connect(func(is_won: bool) -> void: told.append(is_won))
	shayeb.game = Shayeb.deal(shayeb.luck)
	shayeb._has_begun = true
	is_true(shayeb.score_after_leaving().is_empty(), "there are no points")
	shayeb.stand_up()
	equal(told, [false])
	shayeb.game = Shayeb.deal(shayeb.luck, Shayeb.PLAYERS, 1)
	shayeb.game.hands[0].clear()
	shayeb.game.safe = [0]
	shayeb._has_begun = true
	is_true(not shayeb.is_in_a_round(), "whoever got away is not asked")
	shayeb.stand_up()
	equal(told, [false, true], "and has won:")
	await _leave()
