extends TestCase
## A round of domino between two phones, which see nothing of each other but letters.

const End := Domino.End
const GOAL := 51


## The same round on both phones.
func _sit_down(american := false, starter := -1) -> Array[FarRound]:
	var host := FarRound.host(american, GOAL, [0, 0], starter)
	return [host, FarRound.guest(_sent(host.deal()), american, GOAL, [0, 0], starter if starter < 0 else 1 - starter)]


## Everything goes over the line as text.
func _sent(what: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(what))


## Lets whoever's turn it is play like the game does, and the other phone read it.
func _play_turn(rounds: Array[FarRound], luck: RandomNumberGenerator) -> void:
	var mover := rounds[0] if rounds[0].game.turn == 0 else rounds[1]
	var other := rounds[1] if mover == rounds[0] else rounds[0]
	var drawn := 0
	while mover.game.moves().is_empty() and mover.game.stock:
		mover.game.draw()
		drawn += 1
	var moves := mover.game.moves()
	var move: Vector2i = moves[luck.randi_range(0, moves.size() - 1)] if moves else Domino.NONE
	var words := mover.tell(drawn, move)
	var is_last := mover.is_last(move)
	var turn := other.hear(words)
	is_true(turn != null, "'%s' is as it should be" % words)
	if is_last:
		is_true(rounds[1].open(_sent(rounds[0].opened())), "the heap is the one that was sealed")
	_put(mover.game, move)
	for i in turn.drawn:
		other.game.draw()
	_put(other.game, other.move_of(turn))


func _put(game: Domino, move: Vector2i) -> void:
	if move == Domino.NONE:
		game.skip()
	else:
		game.play(move)


func test_both_phones_see_the_same_round() -> void:
	for number in 60:
		var luck := Luck.from_seed(number)
		var rounds := _sit_down(number % 2 == 1, number % 3 - 1)
		var turns := 0
		while not rounds[0].game.is_over() and turns < 100 and problems.is_empty():
			_play_turn(rounds, luck)
			turns += 1
		var host := rounds[0].game
		var guest := rounds[1].game
		is_true(host.is_over() and guest.is_over(), "over on both phones")
		if problems:
			return
		equal(guest.line, host.line)
		equal(guest.score, PackedInt32Array([host.score[1], host.score[0]]), "the same points from the other side:")
		equal(guest.outcome.is_blocked, host.outcome.is_blocked)
		equal(guest.outcome.winner, -1 if host.outcome.winner < 0 else 1 - host.outcome.winner)


func test_the_guest_learns_nothing_of_the_host_s_tiles() -> void:
	var host := FarRound.host(false, GOAL, [0, 0], 0)
	var letter := _sent(host.deal())
	equal(letter.hand, FarRound.to_text(host.game.hands[1]), "only their own seven:")
	equal(letter.keys().size(), 4, "and nothing else:")
	var guest := FarRound.guest(letter, false, GOAL, [0, 0], 1)
	equal(guest.game.hands[1], [Domino.NONE, Domino.NONE, Domino.NONE, Domino.NONE, Domino.NONE, Domino.NONE, Domino.NONE])


func test_the_one_who_must_open_knows_the_tile() -> void:
	for number in 20:
		var rounds := _sit_down()
		var opener := rounds[0] if rounds[0].game.turn == 0 else rounds[1]
		equal(opener.game.moves().size(), 1, "one tile opens the match:")
		equal(rounds[1].game.turn, 1 - rounds[0].game.turn)


func test_a_deal_that_makes_no_sense_is_refused() -> void:
	var good := _sent(FarRound.host(false, GOAL, [0, 0], 0).deal())
	is_true(FarRound.guest(good, false, GOAL, [0, 0], 1) != null, "this one is good")
	for spoiled: Dictionary in [{"hand": "66"}, {"hand": "66666666666666"}, {"hand": "99887766554433"}, {"hand": 5}, {"first": 2},
			{"first": "x"}, {"seal": "short"}, {"opens": 1}]:
		is_true(FarRound.guest(good.merged(spoiled, true), false, GOAL, [0, 0], 1) == null, "%s is refused" % spoiled)
	is_true(FarRound.guest({}, false, GOAL, [0, 0], 1) == null, "nothing at all too")


func test_the_host_does_not_choose_who_begins() -> void:
	var host_begins := _sent(FarRound.host(false, GOAL, [0, 0], 0).deal())
	is_true(FarRound.guest(host_begins, false, GOAL, [0, 0], 0) == null, "the guest has won the last round")
	is_true(FarRound.guest(host_begins, false, GOAL, [0, 0], -1) == null, "nobody has: the highest double begins")
	var double_begins := _sent(FarRound.host(false, GOAL, [0, 0], -1).deal())
	is_true(FarRound.guest(double_begins, false, GOAL, [0, 0], -1) != null, "so this is right")
	is_true(FarRound.guest(double_begins, false, GOAL, [0, 0], 1) == null, "but not if somebody has won")


## The guest holds a tile that lies somewhere else in the heap, and never plays it.
func test_a_hand_that_is_not_from_the_heap_is_found_out() -> void:
	var tiles := Domino.heap()
	tiles.reverse()
	var host := FarRound.host(false, GOAL, [0, 0], 0, tiles)
	var deal := _sent(host.deal())
	equal(deal.hand.right(2), "44")
	deal.hand = deal.hand.left(-2) + "00"
	var guest := FarRound.guest(deal, false, GOAL, [0, 0], 1)
	guest.move_of(guest.hear("066F"))
	is_true(not guest.open(_sent(host.opened())), "seen when the heap is opened")


## A round whose tiles are known. The host holds the sixes, the guest what comes after.
func _known(turn: int) -> Array[FarRound]:
	var tiles := Domino.heap()
	tiles.reverse()
	return _from(tiles, turn)


func _from(tiles: Array[Vector2i], turn: int) -> Array[FarRound]:
	var host := FarRound.host(false, GOAL, [0, 0], turn, tiles)
	return [host, FarRound.guest(_sent(host.deal()), false, GOAL, [0, 0], 1 - turn)]


func test_the_host_turns_away_what_the_guest_cannot_do() -> void:
	var rounds := _known(1)
	var host := rounds[0]
	equal(FarRound.to_text(host.game.hands[1]), "55545352515044")
	for words: String in ["066F", "1-", "0-", "155F", "055L", "", "0", "055", "x55F", "055F+12", "0555F", "-155F"]:
		is_true(host.hear(words) == null, "'%s' is refused" % words)
	is_true(host.hear("055F") != null, "this one is good")


func test_the_guest_turns_away_what_cannot_be() -> void:
	var guest := _known(0)[1]
	for words: String in ["055F", "0-", "066R", "1566F", "066F+5", "066F+55", "066F+777", "99F"]:
		is_true(guest.hear(words) == null, "'%s' is refused" % words)
	is_true(guest.hear("066F") != null, "this one is good")


func test_a_heap_that_was_changed_is_found_out() -> void:
	var rounds := _sit_down(false, 0)
	var luck := Luck.from_seed(4)
	# Almost to the end, so that there is something to compare.
	for i in 3:
		_play_turn(rounds, luck)
	var honest := _sent(rounds[0].opened())
	is_true(rounds[1].open(honest), "the heap is the right one")
	for spoiled: Dictionary in [{"salt": "00"}, {"heap": honest.heap.reverse()}, {"heap": "66"}, {"heap": 3}]:
		is_true(not rounds[1].open(honest.merged(spoiled, true)), "%s is found out" % spoiled.keys())
	is_true(not rounds[1].open({}), "and nothing at all too")


## The host plays a tile that lies in the stock, as if it had been in the hand.
func test_a_tile_that_was_not_in_the_hand_is_found_out() -> void:
	var rounds := _known(0)
	var guest := rounds[1]
	var turn := guest.hear("000F")
	is_true(turn != null, "the guest cannot know yet")
	guest.move_of(turn)
	is_true(not guest.open(_sent(rounds[0].opened())), "but sees it when the heap is opened")
