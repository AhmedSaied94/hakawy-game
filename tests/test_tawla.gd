extends TestCase

const Kind := Tawla.Kind


## A board with only these pieces: for each player {point: how many}.
func board(mine: Dictionary, theirs: Dictionary, kind := Kind.ORDINARY) -> Tawla:
	var game := Tawla.set_up(kind)
	for player in 2:
		game.pieces[player].fill(0)
		var left := Tawla.PIECES
		var wanted: Dictionary = theirs if player else mine
		for point: int in wanted:
			game.pieces[player][point] = wanted[point]
			left -= wanted[point]
		game.pieces[player][Tawla.OFF] += left
	return game


func count(game: Tawla, player: int) -> int:
	var sum := 0
	for pieces in game.pieces[player]:
		sum += pieces
	return sum


func test_everybody_starts_with_fifteen() -> void:
	for kind: Kind in Kind.values():
		var game := Tawla.set_up(kind)
		equal(count(game, 0), 15)
		equal(count(game, 1), 15)
	equal(Tawla.set_up(Kind.LOCKED).pieces[0][Tawla.FAR], 15, "all on one point:")
	equal(Tawla.set_up(Kind.THIRTY_ONE).target(), 31)


func test_a_double_is_played_four_times() -> void:
	var game := Tawla.set_up(Kind.ORDINARY)
	game.use_dice(Vector2i(3, 5))
	equal(game.dice, PackedInt32Array([5, 3]))
	game.use_dice(Vector2i(4, 4))
	equal(game.dice, PackedInt32Array([4, 4, 4, 4]))


func test_two_pieces_keep_a_point() -> void:
	var game := board({24: 1, 10: 1}, {5: 2, 4: 1})
	game.use_dice(Vector2i(4, 3))
	is_true(not game.is_free(0, 20), "two of them are there")
	is_true(game.is_free(0, 21), "one alone does not keep it")


func test_a_lone_piece_is_hit_and_starts_again() -> void:
	var game := board({10: 2}, {20: 1, 3: 2})
	game.use_dice(Vector2i(5, 6))
	is_true(game.play(Vector2i(10, 5)), "it met a piece")
	equal(game.pieces[1][Tawla.BAR], 1)
	equal(game.pieces[1][20], 0)
	game.turn = 1
	game.use_dice(Vector2i(2, 2))
	equal(game.moves(), [Vector2i(Tawla.BAR, 2)] as Array[Vector2i], "first it has to come in:")


func test_no_way_in() -> void:
	var closed := {}
	for point in range(1, 7):
		closed[point] = 2
	var game := board({Tawla.BAR: 1, 5: 3}, closed)
	game.use_dice(Vector2i(6, 1))
	equal(game.moves().size(), 0)


func test_both_dice_must_be_used_if_possible() -> void:
	# The six is blocked from 10 but not from 9, so the one has to be used there.
	var game := board({10: 1, 3: 1}, {21: 2})
	game.use_dice(Vector2i(6, 1))
	is_true(game.steps(1).has(Vector2i(3, 1)), "the one could be used elsewhere")
	equal(game.moves(), [Vector2i(10, 1)] as Array[Vector2i], "but then the six would be lost:")


func test_the_higher_die_if_it_can_only_be_one() -> void:
	# After either die the other one is blocked.
	var game := board({10: 1}, {20: 2, 21: 0, 16: 0})
	game.use_dice(Vector2i(4, 1))
	equal(game.moves(), [Vector2i(10, 4)] as Array[Vector2i])


func test_pieces_leave_only_from_home() -> void:
	var game := board({7: 1, 3: 2}, {})
	game.use_dice(Vector2i(3, 2))
	is_true(not game.steps(3).has(Vector2i(3, 3)), "one is still outside")
	var home := board({5: 1, 3: 2}, {24: 1})
	home.use_dice(Vector2i(6, 3))
	equal(home.steps(6), [Vector2i(5, 6)] as Array[Vector2i], "a high die takes the last one:")
	equal(home.steps(3), [Vector2i(5, 3), Vector2i(3, 3)] as Array[Vector2i])
	home.use_dice(Vector2i(4, 4))
	equal(home.steps(4), [Vector2i(5, 4)] as Array[Vector2i], "the three waits for the five:")


func test_who_is_off_first_wins() -> void:
	var game := board({2: 1}, {3: 4})
	game.use_dice(Vector2i(2, 1))
	game.play(Vector2i(2, 2))
	equal(game.outcome.winner, 0)
	equal(game.outcome.points, 1)
	var mars := board({2: 1}, {3: 15})
	mars.use_dice(Vector2i(2, 1))
	mars.play(Vector2i(2, 2))
	is_true(mars.outcome.is_mars, "the other one got nothing off")
	equal(mars.score, PackedInt32Array([2, 0]))
	equal(mars.match_winner(), -1)
	mars.score[0] = 3
	equal(mars.match_winner(), 0)


func test_locked_pieces_are_held_down() -> void:
	var game := board({10: 2, 24: 3}, {20: 1, 24: 5}, Kind.LOCKED)
	game.use_dice(Vector2i(5, 5))
	is_true(game.play(Vector2i(10, 5)), "it met a piece")
	equal(game.pieces[1][20], 1, "the piece stays where it is:")
	game.end_turn()
	game.use_dice(Vector2i(3, 2))
	is_true(not game.steps(3).has(Vector2i(20, 3)), "but it cannot move")
	is_true(not game.is_free(1, 20), "and no other of them may come there")
	is_true(game.is_free(0, 5), "the one on top may get company")
	game.turn = 0
	game.use_dice(Vector2i(1, 2))
	game.play(Vector2i(5, 1))
	game.turn = 1
	is_true(game.steps(3).has(Vector2i(20, 3)), "now it is free again")


func test_holding_the_mother_wins() -> void:
	var game := board({3: 1, 10: 14}, {24: 1, 9: 14}, Kind.LOCKED)
	game.use_dice(Vector2i(2, 1))
	game.play(Vector2i(3, 2))
	equal(game.outcome.winner, 0)
	equal(game.outcome.points, 2)
	is_true(game.outcome.is_by_mother, "that is why")
	var both := board({24: 1, 3: 1, 10: 13}, {24: 1, 9: 14}, Kind.LOCKED)
	both.held[0][24] = 1
	both.use_dice(Vector2i(2, 1))
	both.play(Vector2i(3, 2))
	equal(both.outcome.winner, -1, "both are held, so nobody wins:")


func test_a_move_that_wins_is_always_allowed() -> void:
	# After 3 to 1 the six cannot be played anymore, and with other moves both dice can.
	var game := board({3: 1, 20: 14}, {24: 1, 11: 14}, Kind.LOCKED)
	game.use_dice(Vector2i(6, 2))
	equal(game.moves(), [Vector2i(20, 2), Vector2i(3, 2)] as Array[Vector2i])
	game.play(Vector2i(3, 2))
	equal(game.outcome.winner, 0)


func test_thirty_one_waits_for_the_first_one() -> void:
	var game := Tawla.set_up(Kind.THIRTY_ONE)
	game.use_dice(Vector2i(6, 5))
	game.play(Vector2i(24, 6))
	equal(game.moves(), [Vector2i(18, 5)] as Array[Vector2i], "only the first one goes on:")
	game.play(Vector2i(18, 5))
	game.use_dice(Vector2i(2, 1))
	game.play(Vector2i(13, 2))
	is_true(game.moves().has(Vector2i(24, 1)), "it is past the middle, so the next one may start")
	var other := board({10: 1}, {20: 1}, Kind.THIRTY_ONE)
	is_true(not other.is_free(0, 5), "one piece is enough to keep a point")


func test_thirty_one_counts_what_is_left() -> void:
	var game := board({1: 1}, {5: 3, 9: 4}, Kind.THIRTY_ONE)
	game.use_dice(Vector2i(1, 2))
	game.play(Vector2i(1, 1))
	equal(game.outcome.points, 7)


func test_every_game_comes_to_an_end() -> void:
	for number in 9:
		var luck := Luck.from_seed(number)
		var game := Tawla.set_up((number % 3) as Kind)
		var throws := 0
		while game.outcome == null and throws < 400:
			throws += 1
			game.throw_dice(luck)
			for move in TawlaMind.choose(game, false, luck):
				is_true(game.moves().has(move), "%s is allowed" % move)
				game.play(move)
				equal([count(game, 0), count(game, 1)], [15, 15], "no piece gets lost:")
			if game.outcome == null:
				game.end_turn()
		is_true(game.outcome != null, "game %d ends" % number)


func test_who_plays_with_care_wins_more_often() -> void:
	var won := 0
	for number in 12:
		var luck := Luck.from_seed(100 + number)
		var game := Tawla.set_up(Kind.ORDINARY, [0, 0], number % 2)
		while game.outcome == null:
			game.throw_dice(luck)
			for move in TawlaMind.choose(game, false, luck, 0.0 if game.turn == 0 else 60.0):
				game.play(move)
			if game.outcome == null:
				game.end_turn()
		won += 1 - game.outcome.winner
	is_true(won >= 8, "the better one won %d of 12" % won)


func test_thinking_of_the_answer_is_quick_enough() -> void:
	var game := Tawla.set_up(Kind.ORDINARY)
	var slowest := 0
	for thrown: Vector2i in [Vector2i(6, 5), Vector2i(3, 1), Vector2i(2, 2)]:
		game.use_dice(thrown)
		var start := Time.get_ticks_msec()
		is_true(not TawlaMind.choose(game, true, Luck.from_seed(1)).is_empty(), "there is a way")
		slowest = maxi(slowest, Time.get_ticks_msec() - start)
	print("slowest throw: %d ms" % slowest)
	is_true(slowest < 4000, "%d ms" % slowest)


func test_whoever_stands_up_has_lost_the_game() -> void:
	var early := Tawla.set_up(Kind.ORDINARY, [2, 1])
	early.give_up(0)
	equal(early.score, PackedInt32Array([2, 2]))
	var late := board({10: 15}, {1: 3})
	late.give_up(0)
	equal(late.score, PackedInt32Array([0, 2]), "nobody runs away from a mars:")
	is_true(late.outcome.is_mars, "it is one")
	var near := board({10: 15}, {1: 9, 5: 6})
	near.give_up(0)
	equal(near.score, PackedInt32Array([0, 2]), "nor before the other one begins to take pieces off:")
	var locked := Tawla.set_up(Kind.LOCKED)
	locked.held[0][Tawla.FAR] = 1
	locked.give_up(0)
	equal(locked.score, PackedInt32Array([0, 2]), "nor from a mother that is held:")
	var long := board({10: 9}, {1: 3}, Kind.THIRTY_ONE)
	long.give_up(0)
	equal(long.score, PackedInt32Array([0, 9]), "each piece that is left counts:")
