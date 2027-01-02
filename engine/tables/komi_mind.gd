class_name KomiMind
## How the other one at a game of el-komi chooses. They remember every card that was seen, but not
## what the player holds.

const FOR_BASRA := 14.0
## Cards that take everything are kept until there is something to take.
const ENOUGH_TO_TAKE := 3
const PRICE_OF_JACK := 7.0
const PRICE_OF_JACK_AHEAD := 2.5


## The place of the best card in hand. With [param worlds] above zero, the unseen cards are handed out
## that often, and the hands are played to their end with each card.
static func choose(game: Komi, worlds: int, luck: RandomNumberGenerator) -> int:
	var hand: Array[int] = []
	hand.assign(game.hands[game.turn])
	if worlds == 0 or hand.size() < 2:
		return _quickly(hand, game.table, luck)
	var unseen: Array = game.hands[1 - game.turn] + game.stock
	var held: int = game.hands[1 - game.turn].size()
	var gains: PackedFloat32Array = []
	gains.resize(hand.size())
	for world in worlds:
		Luck.shuffle(unseen, luck)
		for place in hand.size():
			gains[place] += _play_out(game, hand, place, unseen.slice(0, held), luck)
	var best := 0
	for place in hand.size():
		if Komi.takes_all(hand[place]):
			gains[place] -= PRICE_OF_JACK_AHEAD * worlds
		if gains[place] > gains[best]:
			best = place
	return best


static func _quickly(hand: Array[int], lying: Array[int], luck: RandomNumberGenerator) -> int:
	var best := 0
	var highest := -INF
	for place in hand.size():
		var worth := _worth_now(hand[place], lying) + luck.randf() * 0.4
		if worth > highest:
			highest = worth
			best = place
	return best


static func _worth_now(card: int, lying: Array[int]) -> float:
	var caught := Komi.look(card, lying)
	var left := Komi.left_after(caught, lying)
	var worth := FOR_BASRA if caught.is_basra else 0.0
	if caught.taken.is_empty():
		left.append(card)
		worth -= _value(card)
	else:
		worth += _value(card) + _value_of(caught, lying)
	if Komi.takes_all(card) and caught.taken.size() < ENOUGH_TO_TAKE:
		worth -= PRICE_OF_JACK
	# Little on the table is a gift to the next one.
	if left and Komi.adds_up_to_little(left):
		worth -= 3.5
	if left.size() == 1:
		worth -= 1.5
	return worth


## What [param hand] gains against the other one's cards if [param first] is laid down now.
static func _play_out(game: Komi, hand: Array[int], first: int, others: Array, luck: RandomNumberGenerator) -> float:
	var hands: Array[Array] = [hand.duplicate(), others]
	var lying: Array[int] = game.table.duplicate()
	var last := 0 if game.last_taker == game.turn else 1
	var player := 0
	var place := first
	var gain := 0.0
	while true:
		var card: int = hands[player].pop_at(place)
		var caught := Komi.look(card, lying)
		if caught.taken.is_empty():
			lying.append(card)
		else:
			var got := _value(card) + _value_of(caught, lying) + (Komi.BASRA if caught.is_basra else 0)
			gain += got if player == 0 else -got
			lying = Komi.left_after(caught, lying)
			last = player
		player = 1 - player
		if hands[player].is_empty():
			break
		var left: Array[int] = []
		left.assign(hands[player])
		place = _quickly(left, lying, luck)
	if game.stock.is_empty():
		for card in lying:
			gain += _value(card) if last == 0 else -_value(card)
	return gain


static func _value(card: int) -> float:
	# A little more than its points, because most of the cards bring points too.
	return 1.15 + Komi.points_of(card)


static func _value_of(caught: Komi.Catch, lying: Array[int]) -> float:
	var sum := 0.0
	for place in caught.taken:
		sum += _value(lying[place])
	return sum
