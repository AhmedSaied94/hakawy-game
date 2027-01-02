class_name DominoMind
## How the others at the domino table choose. They only use what everybody can see: the tiles on
## the table, their own, how many the others hold, and what the others had to pass on.

const WIN := 12
const LONGEST_ROUND := 120
## Ways to hand out the unseen tiles before giving up on what the others are known to lack.
const TRIES := 10


## The best move found. With [param worlds] above zero, the unseen tiles are handed out that often,
## and the round is played to its end with each move. This takes a while: do it in a thread.
static func choose(game: Domino, worlds: int, luck: RandomNumberGenerator) -> Vector2i:
	var moves := game.moves()
	if moves.size() < 2:
		return moves[0] if moves else Domino.NONE
	if worlds == 0 or game.line.is_empty():
		return _quickly(game, moves, luck)
	var gains: PackedFloat32Array = []
	gains.resize(moves.size())
	for world in worlds:
		var hands := _imagine(game, luck)
		for i in moves.size():
			var trial := game.copy()
			_hand_out(trial, hands)
			trial.play(moves[i])
			_play_out(trial, luck)
			gains[i] += _gain(game, trial)
	var best := 0
	for i in moves.size():
		if gains[i] > gains[best]:
			best = i
	return moves[best]


## Gets rid of heavy tiles, stays able to play, and likes numbers the others lack.
static func _quickly(game: Domino, moves: Array[Vector2i], luck: RandomNumberGenerator) -> Vector2i:
	var best := moves[0]
	var highest := -INF
	for move in moves:
		var tile: Vector2i = game.hands[game.turn][move.x]
		var after := game.copy()
		var worth := after.play(move) * 3.0 + (tile.x + tile.y) * 0.7 + (4.0 if Domino.is_double(tile) else 0.0)
		worth += 1000.0 if after.hands[game.turn].is_empty() else _prospects(game, after)
		worth += luck.randf() * 0.5
		if worth > highest:
			highest = worth
			best = move
	return best


static func _prospects(before: Domino, after: Domino) -> float:
	var ends := after.ends()
	var worth := 0.0
	for tile: Vector2i in after.hands[before.turn]:
		if ends.any(func(end: Vector2i) -> bool: return tile.x == end.y or tile.y == end.y):
			worth += 1.6
	for end in ends:
		for step in range(1, before.hands.size()):
			if end.y in before.lacks[(before.turn + step) % before.hands.size()]:
				worth += 3.0 if step % 2 else -2.0
	return worth


## One way the unseen tiles may be spread: the hands of everybody, and the stock at the end.
static func _imagine(game: Domino, luck: RandomNumberGenerator) -> Array[Array]:
	var unseen: Array = game.stock.duplicate()
	var others: Array = range(game.hands.size()).filter(func(player: int) -> bool: return player != game.turn)
	for player: int in others:
		unseen.append_array(game.hands[player])
	# Whoever lacks the most is the hardest to serve.
	others.sort_custom(func(a: int, b: int) -> bool: return game.lacks[a].size() > game.lacks[b].size())
	for attempt in TRIES:
		Luck.shuffle(unseen, luck)
		var hands := _spread(game, others, unseen.duplicate(), attempt == TRIES - 1)
		if hands:
			return hands
	return []


static func _spread(game: Domino, others: Array, unseen: Array, is_careless: bool) -> Array[Array]:
	var hands: Array[Array] = []
	hands.resize(game.hands.size() + 1)
	hands[game.turn] = game.hands[game.turn].duplicate()
	for player: int in others:
		var missing: int = game.hands[player].size()
		for i in range(unseen.size() - 1, -1, -1):
			if missing == 0:
				break
			var tile: Vector2i = unseen[i]
			if is_careless or not (tile.x in game.lacks[player] or tile.y in game.lacks[player]):
				hands[player].append(tile)
				unseen.remove_at(i)
				missing -= 1
		if missing:
			return []
	hands[-1] = unseen
	return hands


static func _hand_out(game: Domino, hands: Array[Array]) -> void:
	for player in game.hands.size():
		game.hands[player] = hands[player].duplicate()
	game.stock.assign(hands[-1])


## Everybody gets rid of their heaviest tiles, more or less.
static func _play_out(game: Domino, luck: RandomNumberGenerator) -> void:
	for step in LONGEST_ROUND:
		if game.outcome:
			return
		var moves := game.moves()
		if moves.is_empty():
			if game.stock:
				game.draw()
			else:
				game.skip()
			continue
		var best := moves[0]
		var highest := -1.0
		for move in moves:
			var tile: Vector2i = game.hands[game.turn][move.x]
			var worth := tile.x + tile.y + (5 if Domino.is_double(tile) else 0) + luck.randf() * 6.0
			if worth > highest:
				highest = worth
				best = move
		game.play(best)


static func _gain(before: Domino, after: Domino) -> int:
	var us := Domino.team(before.turn)
	var gain := (after.score[us] - before.score[us]) - (after.score[1 - us] - before.score[1 - us])
	if after.outcome and after.outcome.winner >= 0:
		gain += WIN if Domino.team(after.outcome.winner) == us else -WIN
	return gain
