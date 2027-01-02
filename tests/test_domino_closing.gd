extends TestCase
## A round of domino where nobody can go on.


## The line starts and ends with a four, and six tiles with a four lie there. Only the double is missing.
func nearly_closed() -> Domino:
	var game := Domino.new()
	game.line = [Vector2i(4, 0), Vector2i(0, 1), Vector2i(1, 4), Vector2i(4, 2), Vector2i(2, 3), Vector2i(3, 4), Vector2i(4, 5),
		Vector2i(5, 5), Vector2i(5, 6)]
	game.hands = [[Vector2i(4, 6), Vector2i(1, 1)], [Vector2i(0, 0), Vector2i(2, 2)]]
	game.stock = [Vector2i(3, 3), Vector2i(4, 4), Vector2i(6, 6)]
	game.lacks = [[], []]
	return game


func test_nobody_draws_once_it_is_closed() -> void:
	var game := nearly_closed()
	game.stock.erase(Vector2i(4, 4))
	game.line.insert(3, Vector2i(4, 4))
	is_true(not game.is_closed(), "one four is still in a hand")
	game.play(Vector2i(0, Domino.End.RIGHT))
	is_true(game.outcome != null, "all seven fours lie there, so it is over at once")
	is_true(game.outcome.is_blocked, "because nobody can go on")
	equal(game.outcome.winner, 0, "2 points are less than 4:")
	equal(game.outcome.points, 4)
	equal(game.stock.size(), 2, "nobody drew anything:")


func test_the_missing_double_can_still_be_drawn() -> void:
	var game := nearly_closed()
	game.play(Vector2i(0, Domino.End.RIGHT))
	is_true(game.outcome == null, "the double four is still somewhere")
	is_true(not game.is_closed(), "so it is not closed")
	equal(game.moves().size(), 0, "the other one has to draw:")
	game.stock = [Vector2i(3, 3), Vector2i(4, 4)]
	game.draw()
	is_true(not game.moves().is_empty(), "there it is")
	game.play(game.moves()[0])
	is_true(game.outcome.is_blocked, "and now it is closed")
	equal(game.outcome.winner, 0, "the other one still holds 4, which is more than 2:")


func test_four_players_need_not_pass_either() -> void:
	var game := nearly_closed()
	game.stock.clear()
	game.line.insert(3, Vector2i(4, 4))
	game.hands = [[Vector2i(4, 6), Vector2i(6, 6)], [Vector2i(0, 0)], [Vector2i(3, 3)], [Vector2i(1, 1)]]
	game.lacks = [[], [], [], []]
	game.play(Vector2i(0, Domino.End.RIGHT))
	is_true(game.outcome.is_blocked, "at once")
	equal(game.outcome.winner, 1)
