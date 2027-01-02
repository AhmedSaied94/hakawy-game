class_name Shayeb
extends RefCounted
## A game of el-shayeb: three kings are left out, pairs are laid down, and everybody draws a card from
## the next one until only the last king is left. Whoever holds it has lost. Nothing is shown here.

const PLAYERS := 4


## What came of drawing a card.
class Draw:
	var card := 0
	var from := 0
	var to := 0
	## The card it makes a pair with, or -1.
	var partner := -1


var hands: Array[Array] = []
## Everybody who got rid of their cards, the first one first.
var safe: PackedInt32Array = []
var turn := 0
## Who is left with the king, or -1 while the game goes on.
var loser := -1


static func deal(luck: RandomNumberGenerator, players := PLAYERS, first := 0) -> Shayeb:
	var game := Shayeb.new()
	var kept := Card.make(Card.KING, luck.randi_range(0, 3) as Card.Suit)
	var cards := Card.deck().filter(func(card: int) -> bool: return Card.rank(card) != Card.KING or card == kept)
	Luck.shuffle(cards, luck)
	for player in players:
		game.hands.append([])
	for place in cards.size():
		game.hands[place % players].append(cards[place])
	for player in players:
		game.hands[player] = without_pairs(game.hands[player])
		game._check_safe(player)
	game.turn = first
	if game.hands[first].is_empty():
		game._go_on()
	return game


static func without_pairs(hand: Array) -> Array:
	var alone := {}
	for card: int in hand:
		var rank := Card.rank(card)
		if alone.has(rank):
			alone.erase(rank)
		else:
			alone[rank] = card
	# In the order they were in, which was shuffled.
	return hand.filter(func(card: int) -> bool: return alone.get(Card.rank(card), -1) == card)


## Whose cards the player whose turn it is draws from.
func giver() -> int:
	var player := turn
	while true:
		player = (player + 1) % hands.size()
		if hands[player]:
			break
	return player


func draw(place: int, luck: RandomNumberGenerator) -> Draw:
	var drawn := Draw.new()
	drawn.from = giver()
	drawn.to = turn
	drawn.card = hands[drawn.from].pop_at(place)
	for own: int in hands[turn]:
		if Card.rank(own) == Card.rank(drawn.card):
			drawn.partner = own
	if drawn.partner >= 0:
		hands[turn].erase(drawn.partner)
	else:
		# Somewhere among the others, so that nobody knows where it went.
		hands[turn].insert(luck.randi_range(0, hands[turn].size()), drawn.card)
	_check_safe(drawn.from)
	_check_safe(drawn.to)
	_go_on()
	return drawn


func is_over() -> bool:
	return loser >= 0


## Somebody stands up in the middle of a game and has lost it, unless they got rid of their cards before.
func give_up(player: int) -> void:
	loser = turn if player in safe else player


func _check_safe(player: int) -> void:
	if hands[player].is_empty() and player not in safe:
		safe.append(player)


func _go_on() -> void:
	var left := range(hands.size()).filter(func(player: int) -> bool: return not hands[player].is_empty())
	if left.size() == 1:
		loser = left[0]
		return
	while true:
		turn = (turn + 1) % hands.size()
		if hands[turn]:
			return
