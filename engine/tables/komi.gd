class_name Komi
extends RefCounted
## A round of el-komi, which others call basra, and the score of the match. Nothing is shown here.
##
## Everybody holds four cards and lays one down in turn. It takes what it is worth from the table: the
## same number, or numbers that add up to it.

const IN_HAND := 4
const ON_TABLE := 4
const TARGET := 101
const MOST_CARDS := 30
const BASRA := 10
## The seven of diamonds takes everything, and is a basra if what lay there adds up to no more than this.
const MOST_FOR_KOMI := 10


## What a card takes from the table.
class Catch:
	## Places on the table, lowest first.
	var taken: PackedInt32Array = []
	## It swept the table clean by its own worth.
	var is_basra := false


## What one player gets for a round.
class Count:
	var cards := 0
	var for_most := 0
	var for_cards := 0
	var for_basra := 0

	func total() -> int:
		return for_most + for_cards + for_basra


var hands: Array[Array] = [[], []]
var table: Array[int] = []
var stock: Array[int] = []
var piles: Array[Array] = [[], []]
var basra: PackedInt32Array = [0, 0]
var turn := 0
var starter := 0
var score: PackedInt32Array = [0, 0]
## Points for the most cards that nobody won in the rounds before.
var carried := 0
## Who took something last. They get what is left on the table.
var last_taker := -1
## What both got, once the round is over.
var counts: Array[Count] = []


static func deal(luck: RandomNumberGenerator, points: PackedInt32Array = [0, 0], first := 0, left_over := 0) -> Komi:
	var game := Komi.new()
	game.stock = Card.deck()
	Luck.shuffle(game.stock, luck)
	game.score = points.duplicate()
	game.turn = first
	game.starter = first
	game.carried = left_over
	game._fill_hands()
	while game.table.size() < ON_TABLE:
		# A card that takes everything does not lie there from the start.
		for place in game.stock.size():
			if not takes_all(game.stock[place]):
				game.table.append(game.stock.pop_at(place))
				break
	return game


static func is_komi(card: int) -> bool:
	return card == Card.make(7, Card.Suit.DIAMONDS)


static func takes_all(card: int) -> bool:
	return Card.rank(card) == Card.JACK or is_komi(card)


## The points a card brings to whoever takes it.
static func points_of(card: int) -> int:
	if card == Card.make(10, Card.Suit.DIAMONDS):
		return 3
	if card == Card.make(2, Card.Suit.CLUBS):
		return 2
	return 1 if Card.rank(card) in [Card.ACE, Card.JACK] else 0


static func look(card: int, lying: Array[int]) -> Catch:
	var caught := Catch.new()
	if lying.is_empty():
		return caught
	if takes_all(card):
		caught.taken = PackedInt32Array(range(lying.size()))
		caught.is_basra = is_komi(card) and adds_up_to_little(lying)
		return caught
	var rank := Card.rank(card)
	var smaller: PackedInt32Array = []
	for place in lying.size():
		var other := Card.rank(lying[place])
		if other == rank:
			caught.taken.append(place)
		elif other < rank:
			smaller.append(place)
	if rank < Card.JACK and smaller.size() > 1:
		caught.taken.append_array(_sums(smaller, lying, rank))
		caught.taken.sort()
	caught.is_basra = caught.taken.size() == lying.size()
	return caught


## The player whose turn it is lays down the card at [param place] in their hand.
func play(place: int) -> Catch:
	var card: int = hands[turn].pop_at(place)
	var caught := look(card, table)
	if caught.taken.is_empty():
		table.append(card)
	else:
		piles[turn].append(card)
		for at in caught.taken:
			piles[turn].append(table[at])
		table = left_after(caught, table)
		last_taker = turn
		basra[turn] += int(caught.is_basra)
	turn = 1 - turn
	if hands[0].is_empty() and hands[1].is_empty():
		if stock.is_empty():
			_count()
		else:
			_fill_hands()
	return caught


static func left_after(caught: Catch, lying: Array[int]) -> Array[int]:
	var left: Array[int] = []
	for place in lying.size():
		if place not in caught.taken:
			left.append(lying[place])
	return left


func is_over() -> bool:
	return not counts.is_empty()


## Somebody stands up in the middle of a round. All the cards go to the other one, as if the player had
## taken none.
func give_up(player: int) -> void:
	for cards: Array in [table, stock, hands[0], hands[1], piles[player]]:
		piles[1 - player].append_array(cards)
	table.clear()
	piles[player].clear()
	basra[player] = 0
	_count()


## The same cards once more, to try something with them.
func copy() -> Komi:
	var other := Komi.new()
	for player in 2:
		other.hands[player] = hands[player].duplicate()
		other.piles[player] = piles[player].duplicate()
	other.table = table.duplicate()
	other.stock = stock.duplicate()
	other.basra = basra.duplicate()
	other.turn = turn
	other.starter = starter
	other.score = score.duplicate()
	other.carried = carried
	other.last_taker = last_taker
	return other


## 0, 1, or -1 while the match goes on.
func match_winner() -> int:
	if maxi(score[0], score[1]) < TARGET or score[0] == score[1]:
		return -1
	return 0 if score[0] > score[1] else 1


func _fill_hands() -> void:
	for round_of_cards in IN_HAND:
		for player: int in [starter, 1 - starter]:
			hands[player].append(stock.pop_back())


func _count() -> void:
	if last_taker >= 0:
		piles[last_taker].append_array(table)
		table.clear()
	for player in 2:
		var count := Count.new()
		count.cards = piles[player].size()
		for card: int in piles[player]:
			count.for_cards += points_of(card)
		count.for_basra = basra[player] * BASRA
		counts.append(count)
	var for_most := MOST_CARDS + carried
	carried = 0
	if counts[0].cards == counts[1].cards:
		carried = for_most
	else:
		counts[0 if counts[0].cards > counts[1].cards else 1].for_most = for_most
	for player in 2:
		score[player] += counts[player].total()


static func adds_up_to_little(lying: Array[int]) -> bool:
	var sum := 0
	for card in lying:
		if Card.rank(card) >= Card.JACK:
			return false
		sum += Card.rank(card)
	return sum <= MOST_FOR_KOMI


## The most cards that can be taken in groups which each add up to [param rank].
static func _sums(places: PackedInt32Array, lying: Array[int], rank: int) -> PackedInt32Array:
	var groups: PackedInt32Array = []
	_find_groups(places, lying, 0, rank, 0, groups)
	var best := _most(groups, 0, 0)
	var found: PackedInt32Array = []
	for bit in places.size():
		if best >> bit & 1:
			found.append(places[bit])
	return found


## Adds every group from place [param at] on that is worth [param missing], as bits.
static func _find_groups(places: PackedInt32Array, lying: Array[int], at: int, missing: int, used: int,
		groups: PackedInt32Array) -> void:
	for bit in range(at, places.size()):
		var left := missing - Card.rank(lying[places[bit]])
		if left == 0:
			groups.append(used | 1 << bit)
		elif left > 0:
			_find_groups(places, lying, bit + 1, left, used | 1 << bit, groups)


static func _most(groups: PackedInt32Array, at: int, used: int) -> int:
	var best := used
	for place in range(at, groups.size()):
		if groups[place] & used == 0:
			var more := _most(groups, place + 1, used | groups[place])
			if _bits(more) > _bits(best):
				best = more
	return best


static func _bits(number: int) -> int:
	var count := 0
	while number:
		number &= number - 1
		count += 1
	return count
