class_name Card
## Playing cards as numbers from 0 to 51, one suit after the other, each from the ace to the king.

enum Suit { SPADES, HEARTS, DIAMONDS, CLUBS }

const IN_SUIT := 13
const ACE := 1
const JACK := 11
const QUEEN := 12
const KING := 13


static func make(rank: int, suit: Suit) -> int:
	return suit * IN_SUIT + rank - 1


static func rank(card: int) -> int:
	return card % IN_SUIT + 1


static func suit(card: int) -> Suit:
	@warning_ignore("integer_division")
	return (card / IN_SUIT) as Suit


static func is_red(card: int) -> bool:
	return suit(card) in [Suit.HEARTS, Suit.DIAMONDS]


static func deck() -> Array[int]:
	var cards: Array[int] = []
	cards.assign(range(IN_SUIT * Suit.size()))
	return cards
