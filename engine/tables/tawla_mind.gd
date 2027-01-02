class_name TawlaMind
## How the other one at the tawla board chooses.

## No more positions than this are looked at for one throw.
const MOST_POSITIONS := 900
## So many of the best ends are tried against every throw the player may answer with.
const BEST := 5
const WON := 1e6
## Every throw of two dice, a double once and the others twice.
const THROWS := 36.0


## One way to use the whole throw.
class Way:
	var moves: Array[Vector2i] = []
	var end: Tawla
	var worth := 0.0


## The moves of a whole throw, in order. A careful player also thinks of the answer, which takes a while:
## do it in a thread. [param slips] makes somebody who is not that good choose badly now and then.
static func choose(game: Tawla, is_careful: bool, luck: RandomNumberGenerator, slips := 0.0) -> Array[Vector2i]:
	var ways := _ways(game)
	if ways.is_empty():
		return []
	for way in ways:
		way.worth += luck.randf() * (0.2 + slips)
	ways.sort_custom(func(a: Way, b: Way) -> bool: return a.worth > b.worth)
	if not is_careful or ways.size() == 1 or ways[0].worth >= WON:
		return ways[0].moves
	var best := ways[0]
	var highest := -INF
	for way: Way in ways.slice(0, BEST):
		var worth := _after_answer(way.end, game.turn) + way.worth * 0.35
		if worth > highest:
			highest = worth
			best = way
	return best.moves


## How good a position is for [param player].
static func worth_of(game: Tawla, player: int) -> float:
	var other := 1 - player
	var mine := game.pieces[player]
	var theirs := game.pieces[other]
	var still_to_go := 0
	var others_to_go := 0
	for point in range(1, Tawla.BAR + 1):
		still_to_go += mine[point] * point
		others_to_go += theirs[point] * point
	var is_31 := game.kind == Tawla.Kind.THIRTY_ONE
	var worth := (others_to_go - still_to_go) * (0.55 if is_31 else 0.4)
	worth += (mine[Tawla.OFF] - theirs[Tawla.OFF]) * 5.0 + (theirs[Tawla.BAR] - mine[Tawla.BAR]) * 6.0
	var wall := 0
	for point in range(1, Tawla.BAR):
		var is_kept := mine[point] > (0 if is_31 else 1) or (mine[point] == 1 and game.held[other][Tawla.across(point)] == 1)
		wall = wall + 1 if is_kept else 0
		if is_kept:
			worth += 2.6 if point <= 6 else 1.8 if point <= 12 else 0.8
			worth += wall * 0.9 if wall > 1 else 0.0
		if is_31:
			worth -= maxi(0, mine[point] - 4) * 0.5
		elif mine[point] == 1 and not game.held[player][point]:
			worth -= _danger(game, player, point)
		if game.held[player][point]:
			worth -= 7.0 + point * 0.5
		if game.held[other][point]:
			worth += 7.0 + point * 0.5
	return worth


## How likely a lone piece is met, and how much that hurts.
static func _danger(game: Tawla, player: int, point: int) -> float:
	var other := 1 - player
	var here := Tawla.across(point)
	var ways := 6 if game.pieces[other][Tawla.BAR] else 0
	for from in range(here + 1, mini(here + 12, Tawla.BAR)):
		if game.pieces[other][from] and not game.held[other][from]:
			ways += 11 + from - here if from - here < 7 else 3
	var loss := 6.0 + point * 0.45 if game.kind == Tawla.Kind.LOCKED else 3.0 + Tawla.across(point) * 0.45
	return minf(ways, 34) / THROWS * loss


static func _ways(game: Tawla) -> Array[Way]:
	var ways: Array[Way] = []
	_look_on(game.copy(), [], {}, ways)
	return ways


static func _look_on(game: Tawla, path: Array[Vector2i], seen: Dictionary, ways: Array[Way]) -> void:
	var is_won := game.pieces[game.turn][Tawla.OFF] == Tawla.PIECES
	var moves: Array[Vector2i] = []
	if not is_won and game.outcome == null:
		moves = game.moves()
	if moves.is_empty():
		var way := Way.new()
		way.moves = path
		way.end = game
		way.worth = WON if is_won or (game.outcome and game.outcome.winner == game.turn) else worth_of(game, game.turn)
		ways.append(way)
		return
	for move in moves:
		if seen.size() > MOST_POSITIONS:
			return
		var after := game.copy()
		after.play(move)
		var key := after.key()
		if not seen.has(key):
			seen[key] = true
			var longer := path.duplicate()
			longer.append(move)
			_look_on(after, longer, seen, ways)


## What is left of a position, on average, after the best answer to every throw.
static func _after_answer(game: Tawla, player: int) -> float:
	var sum := 0.0
	for high in range(1, 7):
		for low in range(1, high + 1):
			var answer := game.copy()
			answer.turn = 1 - player
			answer.use_dice(Vector2i(high, low))
			for die in answer.dice.duplicate():
				answer = _best_step(answer, die)
			sum += (1.0 if high == low else 2.0) * (worth_of(answer, player) - worth_of(answer, 1 - player)) / 2.0
	return sum / THROWS


static func _best_step(game: Tawla, die: int) -> Tawla:
	var best := game
	var highest := -INF
	for move in game.steps(die):
		var after := game.copy()
		after.play(move)
		var worth := worth_of(after, game.turn)
		if worth > highest:
			highest = worth
			best = after
	return best
