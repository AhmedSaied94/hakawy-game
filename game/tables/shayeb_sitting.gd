class_name ShayebSitting
extends CardSitting
## El-shayeb with three others. It is only for fun: whoever is left with the old king gets a task.

## On the right, across and on the left, in the order of their turns.
const AROUND: PackedStringArray = ["miser", "regular", "coal"]
const ME := 0
const ACROSS := 2
const TASKS: PackedStringArray = ["يقوم يعمل شاي للشلة كلها", "يقلّد المعلمة نعمة وهي بتنده على زيكا", "يغني كوبليه بصوت عالي في القهوة",
	"يحاسب على المشاريب الليلة", "يقول نكتة، ولو محدش ضحك يقول تانية"]
const SIDE := 0.56
const SIDE_GAP := 0.06
const SIDE_WIDEST := 0.5
## The cards the player may draw from come nearer.
const OFFER_AT := Vector3(0, 0.03, 0.0)
const OFFER_ZOOM := 1.3
const OFFER_GAP := 0.155
const OFFER_WIDEST := 1.0
const MIDDLE := Vector3(0, 0.02, -0.08)
## Once the player is safe the others finish quickly.
const HURRY := 0.35

var game: Shayeb

var _cards: Array[Array] = []
var _choice := -1
var _is_my_turn := false
var _is_offered := false
var _pairs := 0


func others() -> PackedStringArray:
	return [AROUND[1], AROUND[0], AROUND[2]]


func title() -> String:
	return "الشايب"


func help() -> PackedStringArray:
	return ["شلنا 3 شيوخ، وفضل واحد لوحده.", "كل جوز زي بعض ينزل من إيدك لوحده.",
		"في دورك، اسحب ورقة من اللي عليك الدور تسحب منه. لو عملت جوز، ينزل.", "اللي ورقه يخلص ينجو.",
		"اللي يفضل معاه الشايب في الآخر يخسر، ويتحكم عليه. دي للضحك، مفيهاش فلوس."]


func table_game() -> RefCounted:
	return game


## Whoever got away may go.
func is_in_a_round() -> bool:
	return super() and ME not in game.safe


func _match_winner() -> int:
	return 0 if game.loser != ME else 1


func play() -> void:
	view.touched.connect(_touch)
	game = Shayeb.deal(luck, Shayeb.PLAYERS, luck.randi_range(0, Shayeb.PLAYERS - 1))
	await _deal()
	while game.loser < 0:
		if game.turn == ME:
			await _draw_mine()
		else:
			await _draw_theirs()
	_tell_outcome(_match_winner())
	await _show_end()
	finished.emit(game.loser != ME)


func _deal() -> void:
	for player in Shayeb.PLAYERS:
		_cards.append([])
	var most: int = game.hands.map(func(hand: Array) -> int: return hand.size()).max()
	for i in most:
		for player in Shayeb.PLAYERS:
			if i < game.hands[player].size():
				_cards[player].append(_new_card(game.hands[player][i] if player == ME else GamePieces.CARD_BACK, _face_down(MIDDLE, 0.1, 1.1)))
		_arrange()
		Sounds.play("paper")
		await _wait(0.1)
	await _wait(0.4)


func _arrange() -> void:
	for player in _cards.size():
		for i in _cards[player].size():
			_fly(_cards[player][i], _place(player, i))


func _place(player: int, i: int) -> Transform3D:
	var count: int = _cards[player].size()
	if player == ME:
		return _my_place(i, count)
	if _is_offered and player == game.giver():
		var gap := minf(OFFER_GAP, OFFER_WIDEST / count)
		return _face_down(OFFER_AT + Vector3((i - (count - 1) / 2.0) * gap, i * SHEET, 0), 0.0, OFFER_ZOOM)
	if player == ACROSS:
		return _across_place(i, count)
	var side := 1.0 if player == 1 else -1.0
	var step := (i - (count - 1) / 2.0) * minf(SIDE_GAP, SIDE_WIDEST / count)
	return _leans(Vector3(side * SIDE, 0.075, -0.1 + step), ACROSS_LEAN + PI, -side * PI / 2.0, 0.95)


func _name(player: int) -> String:
	return "عندك" if player == ME else Content.person_name(AROUND[player - 1])


func _draw_mine() -> void:
	_is_offered = true
	_arrange()
	hinted.emit("اسحب ورقة من %s" % _name(game.giver()))
	_choice = luck.randi_range(0, game.hands[game.giver()].size() - 1) if pace <= 0.0 else -1
	_is_my_turn = true
	while _choice < 0:
		await get_tree().process_frame
	_is_my_turn = false
	await _draw(_choice)


func _touch(at: Vector2) -> void:
	if not _is_my_turn:
		return
	var cards := _cards[game.giver()]
	_choice = cards.find(view.nearest(cards, at, TOUCH))


func _draw_theirs() -> void:
	var giver := game.giver()
	var draws := "بتسحب" if TableTalk.is_woman(AROUND[game.turn - 1]) else "بيسحب"
	hinted.emit("%s %s من %s" % [_name(game.turn), draws, _name(giver)] if ME not in game.safe else "نجيت! استنى نشوف الشايب هيفضل مع مين")
	await _wait(0.8 * _hurry())
	await _draw(luck.randi_range(0, game.hands[giver].size() - 1))


func _hurry() -> float:
	return HURRY if ME in game.safe else 1.0


func _draw(place: int) -> void:
	var giver := game.giver()
	var taker := game.turn
	var card: MeshInstance3D = _cards[giver].pop_at(place)
	var drawn := game.draw(place, luck)
	_has_begun = true
	_is_offered = false
	card.mesh = view.pieces.card(drawn.card if ME in [giver, taker] or drawn.partner >= 0 else GamePieces.CARD_BACK)
	Sounds.play("paper")
	if drawn.partner >= 0:
		await _lay_pair(card, drawn)
	else:
		_cards[taker].insert(game.hands[taker].find(drawn.card), card)
		_arrange()
		if taker != ME:
			# Nobody else may see it.
			card.mesh = view.pieces.card()
	_comment(drawn)
	await _wait((1.1 if ME in [giver, taker] else 0.5) * _hurry())


## Two that are alike go to the middle of the table.
func _lay_pair(card: MeshInstance3D, drawn: Shayeb.Draw) -> void:
	var cards: Array = _cards[drawn.to]
	var partner: MeshInstance3D = cards[-1]
	if drawn.to == ME:
		partner = cards.filter(func(own: MeshInstance3D) -> bool: return own.mesh == view.pieces.card(drawn.partner))[0]
	cards.erase(partner)
	partner.mesh = view.pieces.card(drawn.partner)
	_arrange()
	_pairs += 1
	var turn := luck.randf_range(-0.5, 0.5)
	var high := Vector3.UP * _pairs * SHEET * 2.0
	_fly(card, _lies(MIDDLE + high + Vector3(-0.05, 0, 0), turn, 1.15))
	_fly(partner, _lies(MIDDLE + high + Vector3(0.05, SHEET, 0), turn - 0.2, 1.15))
	await _wait(FLIGHT)
	Sounds.play("clink", -4.0)


func _comment(drawn: Shayeb.Draw) -> void:
	var is_king := Card.rank(drawn.card) == Card.KING
	if drawn.to == ME:
		if drawn.partner >= 0:
			hinted.emit("طلع جوز! نزل على الأرض")
		else:
			hinted.emit("يا نهار! الشايب معاك" if is_king else "مفيش زيها معاك")
		if is_king:
			talked.emit(TableTalk.HIS)
			Settings.buzz(Feel.STAMP)
	elif drawn.from == ME and is_king:
		hinted.emit("الحمد لله، الشايب مشي من عندك")
		talked.emit(TableTalk.MINE)
	if ME in game.safe and drawn.from == ME or drawn.to == ME and ME in game.safe:
		announced.emit("نجيت!")
		Sounds.play("win")


func _show_end() -> void:
	var king: MeshInstance3D = _cards[game.loser][0]
	king.mesh = view.pieces.card(game.hands[game.loser][0])
	_fly(king, _leans(Vector3(0, 0.16, 0.1), 0.5, 0.0, 2.4))
	announced.emit("الشايب!")
	Sounds.play("clink" if game.loser == ME else "cheer")
	var whose := "معاك" if game.loser == ME else "مع " + _name(game.loser)
	hinted.emit("الشايب %s. الحكم: %s" % [whose, TASKS[luck.randi_range(0, TASKS.size() - 1)]])
	await _wait(3.0)
