extends TestCase

const S := Card.Suit.SPADES
const H := Card.Suit.HEARTS
const D := Card.Suit.DIAMONDS
const C := Card.Suit.CLUBS


func lying(cards: Array) -> Array[int]:
	var table: Array[int] = []
	table.assign(cards)
	return table


## What a card takes from cards of these ranks.
func taken(rank: int, ranks: Array, suit := S) -> Array:
	var table := lying(ranks.map(func(other: int) -> int: return Card.make(other, H)))
	return Array(Komi.look(Card.make(rank, suit), table).taken).map(func(place: int) -> int: return ranks[place])


func count(game: Komi) -> int:
	return game.stock.size() + game.table.size() + game.hands[0].size() + game.hands[1].size() \
			+ game.piles[0].size() + game.piles[1].size()


func test_the_deck() -> void:
	var deck := Card.deck()
	equal(deck.size(), 52)
	equal(Card.rank(Card.make(12, D)), 12)
	equal(Card.suit(Card.make(1, C)), C)
	is_true(Card.is_red(Card.make(13, H)) and not Card.is_red(Card.make(1, C)), "hearts are red")


func test_every_point_there_is() -> void:
	var sum := 0
	for card in Card.deck():
		sum += Komi.points_of(card)
	equal(sum, 4 + 4 + 2 + 3)


func test_a_card_takes_its_like_and_sums() -> void:
	equal(taken(8, [8, 3, 5, 2]), [8, 3, 5])
	equal(taken(10, [6, 4, 1, 9, 2]), [6, 4, 1, 9], "two groups at once:")
	equal(taken(5, [2, 2, 7, 1]), [2, 2, 1], "three together:")
	equal(taken(4, [9, 5]), [])
	equal(taken(Card.QUEEN, [12, 2, 10]), [12], "a queen only takes queens:")
	equal(taken(Card.JACK, [12, 2, 10]), [12, 2, 10], "the jack takes everything:")


func test_basra() -> void:
	is_true(Komi.look(Card.make(8, S), lying([Card.make(3, H), Card.make(5, C)])).is_basra, "the table is clean")
	is_true(not Komi.look(Card.make(8, S), lying([Card.make(8, H), Card.make(1, C)])).is_basra, "one is left")
	is_true(not Komi.look(Card.make(Card.JACK, S), lying([Card.make(Card.JACK, H)])).is_basra, "never with the jack")
	is_true(not Komi.look(Card.make(8, S), lying([])).is_basra, "there was nothing to take")


func test_el_komi_takes_everything() -> void:
	var komi := Card.make(7, D)
	var little := Komi.look(komi, lying([Card.make(4, H), Card.make(6, C)]))
	equal(little.taken.size(), 2)
	is_true(little.is_basra, "ten or less")
	var much := Komi.look(komi, lying([Card.make(5, H), Card.make(6, C)]))
	equal(much.taken.size(), 2)
	is_true(not much.is_basra, "eleven is too much")
	is_true(not Komi.look(komi, lying([Card.make(Card.QUEEN, C)])).is_basra, "a queen is no number")


func test_dealing() -> void:
	for number in 30:
		var game := Komi.deal(Luck.from_seed(number))
		equal([game.hands[0].size(), game.hands[1].size(), game.table.size(), count(game)], [4, 4, 4, 52])
		is_true(not game.table.any(Komi.takes_all), "nothing that takes everything lies there")


func test_rounds_come_to_an_end() -> void:
	for number in 20:
		var luck := Luck.from_seed(number)
		var game := Komi.deal(luck)
		var cards := 0
		while not game.is_over():
			game.play(KomiMind.choose(game, 0, luck))
			cards += 1
			equal(count(game), 52, "no card gets lost:")
		equal(cards, 48)
		equal(game.counts[0].cards + game.counts[1].cards, 52)
		equal(game.counts[0].for_cards + game.counts[1].for_cards, 13)
		equal(game.score[0], game.counts[0].total())
		if game.counts[0].cards == 26:
			equal(game.carried, Komi.MOST_CARDS)
		else:
			equal(game.counts[0].for_most + game.counts[1].for_most, Komi.MOST_CARDS)


func test_points_nobody_won_are_kept() -> void:
	var game := Komi.new()
	game.carried = 30
	game.last_taker = 1
	game.piles = [range(0, 10), range(10, 30)]
	game.table = lying(range(30, 52))
	game._count()
	equal(game.counts[1].for_most, 60)
	equal(game.counts[1].cards, 42, "the last one to take something gets the rest:")


func test_the_match() -> void:
	var game := Komi.deal(Luck.from_seed(1))
	game.score = [100, 90]
	equal(game.match_winner(), -1)
	game.score = [101, 104]
	equal(game.match_winner(), 1)
	game.score = [120, 120]
	equal(game.match_winner(), -1, "nobody leads:")


func test_who_thinks_ahead_wins_more_often() -> void:
	var gain := 0
	var longest := 0
	for number in 16:
		var luck := Luck.from_seed(300 + number)
		var game := Komi.deal(luck, [0, 0], number % 2)
		while not game.is_over():
			var start := Time.get_ticks_msec()
			game.play(KomiMind.choose(game, 12 if game.turn == 0 else 0, luck))
			longest = maxi(longest, Time.get_ticks_msec() - start)
		gain += game.score[0] - game.score[1]
	print("ahead by %d in 16 rounds, longest thought %d ms" % [gain, longest])
	is_true(gain > 0, "ahead by %d" % gain)


func test_shayeb_has_one_king() -> void:
	for number in 20:
		var game := Shayeb.deal(Luck.from_seed(number))
		var ranks := {}
		for hand in game.hands:
			equal(Shayeb.without_pairs(hand), hand, "no pairs are left in a hand:")
			for card: int in hand:
				ranks[Card.rank(card)] = ranks.get(Card.rank(card), 0) + 1
		equal(ranks[Card.KING], 1)
		for rank: int in ranks:
			is_true(rank == Card.KING or ranks[rank] % 2 == 0, "every other card has a partner")


func test_shayeb_ends_with_the_king() -> void:
	for number in 20:
		var luck := Luck.from_seed(number)
		var game := Shayeb.deal(luck, 4, number % 4)
		var draws := 0
		while game.loser < 0 and draws < 500:
			draws += 1
			var giver := game.giver()
			var drawn := game.draw(luck.randi_range(0, game.hands[giver].size() - 1), luck)
			equal(drawn.from, giver)
		equal(game.safe.size(), 3)
		equal(game.hands[game.loser].map(Card.rank), [Card.KING])


func test_whoever_stands_up_has_lost_the_round() -> void:
	var luck := Luck.from_seed(9)
	var game := Komi.deal(luck, [95, 50], 0, 30)
	for turn in 30:
		game.play(luck.randi_range(0, game.hands[game.turn].size() - 1))
	game.basra = [2, 1]
	var what_if := game.copy()
	what_if.give_up(0)
	equal(what_if.score[0], 95, "nothing of this round is left for the player:")
	# 30 and 30 that were carried for the most cards, 13 for the cards that count, 10 for the basra.
	equal(what_if.score[1], 50 + 83)
	equal(what_if.match_winner(), 1)
	equal(what_if.piles[1].size(), 52, "all cards went there:")
	is_true(count(game) == 52 and not game.is_over() and game.score == PackedInt32Array([95, 50]), "the table itself stays as it was")


func test_standing_up_from_shayeb_loses() -> void:
	var game := Shayeb.deal(Luck.from_seed(2))
	is_true(not game.is_over(), "it goes on")
	game.give_up(0)
	equal(game.loser, 0)
	is_true(game.is_over(), "and now it does not")
	game = Shayeb.deal(Luck.from_seed(2), Shayeb.PLAYERS, 1)
	game.safe = [0]
	game.give_up(0)
	is_true(game.loser > 0, "whoever got away has not lost")
