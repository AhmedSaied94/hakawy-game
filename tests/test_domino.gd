extends TestCase

const End := Domino.End


## A table in the middle of a round.
func table(hands: Array[Array], line: Array[Vector2i] = [], american := false) -> Domino:
	var game := Domino.new()
	game.is_american = american
	game.line = line
	for hand in hands:
		game.hands.append(hand)
		game.lacks.append([])
	return game


func test_everybody_gets_seven_tiles() -> void:
	for players: int in [2, 4]:
		var game := Domino.deal(players, false, Luck.from_seed(3))
		equal(game.hands.map(func(hand: Array) -> int: return hand.size()), [7, 7] if players == 2 else [7, 7, 7, 7])
		equal(game.stock.size(), 28 - 7 * players)
		var all := {}
		for tile: Vector2i in game.hands.reduce(func(sum: Array, hand: Array) -> Array: return sum + hand, game.stock.duplicate()):
			all[tile] = true
		equal(all.size(), 28, "every tile is there once:")


func test_the_highest_double_opens_a_match() -> void:
	for number in 20:
		var game := Domino.deal(2, false, Luck.from_seed(number))
		var moves := game.moves()
		equal(moves.size(), 1, "only one tile may open it:")
		var tile: Vector2i = game.hands[game.turn][moves[0].x]
		var doubles := (game.hands[0] + game.hands[1]).filter(Domino.is_double)
		if doubles:
			equal(tile.x, doubles.map(func(double: Vector2i) -> int: return double.x).max())
		game.play(moves[0])
		equal(game.line, [tile] as Array[Vector2i])


func test_the_winner_opens_the_next_round_with_any_tile() -> void:
	var game := Domino.deal(2, false, Luck.from_seed(3), [20, 5], 1)
	equal(game.turn, 1)
	equal(game.moves().size(), 7)
	equal(game.score, PackedInt32Array([20, 5]))


func test_a_tile_goes_where_its_number_is() -> void:
	var game := table([[Vector2i(2, 5), Vector2i(1, 1), Vector2i(3, 6)], [Vector2i(0, 0)]], [Vector2i(5, 4), Vector2i(4, 3)])
	equal(game.moves(), [Vector2i(0, End.LEFT), Vector2i(2, End.RIGHT)] as Array[Vector2i])
	game.play(Vector2i(0, End.LEFT))
	equal(game.line[0], Vector2i(2, 5), "the five touches the five:")
	game.turn = 0
	game.play(Vector2i(1, End.RIGHT))
	equal(game.line[-1], Vector2i(3, 6))
	equal(game.ends(), [Vector2i(End.LEFT, 2), Vector2i(End.RIGHT, 6)] as Array[Vector2i])


func test_going_out_brings_what_the_others_still_hold() -> void:
	var game := table([[Vector2i(3, 6)], [Vector2i(0, 5), Vector2i(4, 4)]], [Vector2i(5, 3)])
	game.play(Vector2i(0, End.RIGHT))
	equal(game.outcome.winner, 0)
	equal(game.outcome.points, 13)
	equal(game.score, PackedInt32Array([13, 0]))


func test_nobody_can_go_on() -> void:
	var game := table([[Vector2i(1, 2)], [Vector2i(5, 5)]], [Vector2i(0, 0)])
	game.skip()
	equal(game.lacks[0], [0], "everybody saw it:")
	equal(game.outcome, null, "the other one may still play:")
	game.skip()
	is_true(game.outcome.is_blocked, "it is blocked")
	equal(game.outcome.winner, 0, "whoever holds less wins:")
	equal(game.outcome.points, 10)


func test_a_blocked_round_with_equal_hands_is_nobodys() -> void:
	var game := table([[Vector2i(1, 2)], [Vector2i(0, 3)]], [Vector2i(6, 6)])
	game.skip()
	game.skip()
	equal(game.outcome.winner, -1)
	equal(game.score, PackedInt32Array([0, 0]))


func test_partners_share_their_points() -> void:
	var game := table([[Vector2i(6, 6)], [Vector2i(1, 1)], [Vector2i(0, 1)], [Vector2i(2, 3)]], [Vector2i(5, 5)])
	for player in 4:
		game.skip()
	equal(game.outcome.winner, 2)
	equal(game.outcome.points, 7, "only the other team pays:")
	equal(game.score, PackedInt32Array([7, 0]))


func test_american_ends_that_make_a_five_count_at_once() -> void:
	var game := table([[Vector2i(5, 5), Vector2i(5, 0), Vector2i(1, 1)], [Vector2i(5, 1), Vector2i(2, 2)]], [], true)
	equal(game.play(Vector2i(0, End.FIRST)), 10, "the double five:")
	equal(game.play(Vector2i(0, End.RIGHT)), 0, "ten and one:")
	equal(game.play(Vector2i(0, End.LEFT)), 0, "nothing and one:")
	equal(game.score, PackedInt32Array([10, 0]))


func test_the_first_double_opens_in_four_directions() -> void:
	var game := table([[Vector2i(2, 6), Vector2i(2, 5)], [Vector2i(2, 4)]], [Vector2i(2, 2)], true)
	game.spinner = 0
	equal(game.ends().size(), 2, "not before both sides are taken:")
	game.play(Vector2i(0, End.RIGHT))
	game.hands[1].append(Vector2i(0, 1))
	game.play(Vector2i(0, End.LEFT))
	equal(game.spinner, 1)
	equal(game.ends().size(), 4)
	equal(game.moves(), [Vector2i(0, End.UP), Vector2i(0, End.DOWN)] as Array[Vector2i])
	game.hands[0].append(Vector2i(0, 0))
	equal(game.play(Vector2i(0, End.UP)), 15, "four, six and five:")
	equal(game.up, [Vector2i(2, 5)] as Array[Vector2i])


func test_the_match_goes_to_a_hundred_and_one() -> void:
	var game := table([[], []])
	for points: Array in [[100, 90, -1], [101, 90, 0], [103, 120, 1], [110, 110, -1]]:
		game.score = PackedInt32Array([points[0], points[1]])
		equal(game.match_winner(), points[2])


func test_every_round_comes_to_an_end() -> void:
	for number in 60:
		var luck := Luck.from_seed(number)
		var game := Domino.deal(2 if number % 2 else 4, number % 3 == 0, luck)
		var steps := 0
		while game.outcome == null and steps < 200:
			steps += 1
			if game.moves():
				game.play(DominoMind.choose(game, 0, luck))
			elif game.stock:
				game.draw()
			else:
				game.skip()
		is_true(game.outcome != null, "round %d ends" % number)
		for i in game.line.size() - 1:
			equal(game.line[i].y, game.line[i + 1].x, "equal numbers touch:")


func test_who_thinks_ahead_wins_more_often() -> void:
	var points: PackedInt32Array = [0, 0]
	for number in 40:
		var luck := Luck.from_seed(number)
		var game := Domino.deal(2, false, luck, [0, 0], number % 2)
		while game.outcome == null:
			if game.moves():
				game.play(DominoMind.choose(game, 12 if game.turn == 0 else 0, luck))
			elif game.stock:
				game.draw()
			else:
				game.skip()
		points[0] += game.score[0]
		points[1] += game.score[1]
	is_true(points[0] > points[1], "thinking helps: %s" % points)


func test_the_mind_does_not_look_at_other_hands() -> void:
	var luck := Luck.from_seed(5)
	var game := Domino.deal(2, false, luck, [0, 0], 0)
	game.play(Vector2i(0, End.FIRST))
	game.turn = 0
	while game.moves().size() < 2:
		game.draw()
	var swapped := game.copy()
	var unseen: Array = swapped.hands[1] + swapped.stock
	unseen.reverse()
	swapped.hands[1] = unseen.slice(0, game.hands[1].size())
	swapped.stock.assign(unseen.slice(game.hands[1].size()))
	equal(DominoMind.choose(game, 0, Luck.from_seed(1)), DominoMind.choose(swapped, 0, Luck.from_seed(1)))


func test_trying_something_leaves_the_table_alone() -> void:
	var luck := Luck.from_seed(8)
	var game := Domino.deal(4, true, luck)
	game.play(game.moves()[0])
	var hands := str(game.hands)
	DominoMind.choose(game, 4, luck)
	equal(str(game.hands), hands)
	equal(game.line.size(), 1)


func test_whoever_stands_up_has_lost_the_round() -> void:
	var luck := Luck.from_seed(3)
	var game := Domino.deal(4, false, luck, [40, 60])
	var held := Domino.pips(game.hands[0]) + Domino.pips(game.hands[2])
	var what_if := game.copy()
	what_if.give_up(0)
	equal(what_if.score, PackedInt32Array([40, 60 + held]), "the others get what the player and the partner hold:")
	is_true(what_if.is_over() and not game.is_over(), "only the copy is over")
	equal(game.score, PackedInt32Array([40, 60]), "the table itself stays as it was:")


func test_nobody_wins_a_match_by_standing_up() -> void:
	var game := Domino.deal(2, true, Luck.from_seed(5), [90, 20], 0)
	# The open ends brought some points in this round.
	game.score[0] = 105
	var what_if := game.copy()
	what_if.give_up(0)
	equal(what_if.score[0], 90, "they are gone:")
	equal(what_if.match_winner(), -1)
