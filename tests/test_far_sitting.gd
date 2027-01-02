extends TestCase
## Two people play domino with each other. Each one sits at a table of their own.

const PHONE := Vector2i(540, 960)


## A line between two phones that lie beside each other.
class ShortLine:
	extends FarLine

	var partner: ShortLine
	## Nothing comes through while this is on.
	var is_dead := false
	var is_silent := 0.0
	## Shows another heap than the one that was sealed.
	var is_false := false

	func send() -> void:
		if is_false and mine.opened:
			mine.opened.salt = "00"
		if not is_dead:
			_pass_on.call_deferred(mine.to_text())

	func silence() -> float:
		return is_silent

	func _pass_on(text: String) -> void:
		partner._take(text)


func _exit_tree() -> void:
	Sitting.pace = 1.0


func _lines() -> Array[ShortLine]:
	var lines: Array[ShortLine] = [ShortLine.new(), ShortLine.new()]
	for i in 2:
		lines[i].partner = lines[1 - i]
		lines[i].is_host = i == 0
		lines[i].other = FarName.from_text(["200", "312"][i])
		add_child(lines[i])
	return lines


func _sit(line: FarLine, kind := 0, kept := {}) -> FarDominoSitting:
	var phone := SubViewport.new()
	phone.size = PHONE
	phone.own_world_3d = true
	add_child(phone)
	var view := TableView.new()
	phone.add_child(view)
	var sitting := FarDominoSitting.new()
	sitting.view = view
	sitting.line = line
	sitting.kind = kind
	sitting.kept = kept
	view.add_child(sitting)
	return sitting


func _pair(kind := 0, kept: Array = [{}, {}]) -> Array[FarDominoSitting]:
	var lines := _lines()
	return [_sit(lines[0], kind, kept[0]), _sit(lines[1], kind, kept[1])]


func test_whole_matches() -> void:
	Sitting.pace = 0.0
	var pairs: Array = [_pair(0), _pair(1), _pair(0), _pair(1)]
	var ends := {}
	for pair: Array in pairs:
		for sitting: FarDominoSitting in pair:
			sitting.finished.connect(func(is_won: bool) -> void: ends[sitting] = is_won)
			sitting.play()
	is_true(await wait_for(func() -> bool: return ends.size() == 8, 100.0), "all of them end: %d" % ends.size())
	if ends.size() < 8:
		return
	for pair: Array in pairs:
		var score: PackedInt32Array = pair[0].game.score
		equal(pair[1].game.score, PackedInt32Array([score[1], score[0]]), "both phones count the same:")
		is_true(maxi(score[0], score[1]) >= pair[0].target(), "up to the end")
		is_true(ends[pair[0]] != ends[pair[1]], "one of them has won")
		equal(ends[pair[0]], score[0] > score[1])


func test_another_match_goes_on_at_the_same_table() -> void:
	Sitting.pace = 0.0
	var lines := _lines()
	for i in 2:
		var ends := []
		for line in lines:
			var sitting := _sit(line)
			sitting.finished.connect(func(is_won: bool) -> void: ends.append(is_won))
			sitting.play()
		is_true(await wait_for(func() -> bool: return ends.size() == 2, 60.0), "match %d ends" % i)
	is_true(lines[0].mine.number == lines[1].mine.number and lines[0].mine.number > 2, "the rounds are counted on")


## Both have sat down, and it is somebody's turn.
func _begun() -> Array[FarDominoSitting]:
	Sitting.pace = 0.02
	var pair := _pair()
	for sitting in pair:
		sitting.play()
	var has_begun := func() -> bool:
		return (pair[0]._is_my_turn and pair[1]._clock == FarDominoSitting.Clock.THEM) \
			or (pair[1]._is_my_turn and pair[0]._clock == FarDominoSitting.Clock.THEM)
	is_true(await wait_for(has_begun), "a turn begins")
	if pair[0]._is_my_turn:
		return pair
	return [pair[1], pair[0]]


## The one who would deal goes, before there is a tile on the table: in the first match, or in another one.
func test_the_host_leaves_before_the_deal() -> void:
	Sitting.pace = 0.02
	for played in 2:
		var lines := _lines()
		for line in lines:
			line.mine.begin(played * 3)
			line.mine.turns = PackedStringArray(["0-", "0-"]) if played else PackedStringArray()
			line.theirs = FarLetter.from_text(line.mine.to_text())
		var guest := _sit(lines[1])
		var ends := []
		guest.decided.connect(func(is_won: bool) -> void: ends.append(is_won))
		guest.play()
		is_true(guest.is_in_a_round(), "leaving would cost something, for both")
		lines[0].stand_up()
		is_true(await wait_for(func() -> bool: return not ends.is_empty()), "the guest is told, %d" % played)
		equal(ends, [true])


func test_whoever_stands_up_loses() -> void:
	var pair := await _begun()
	var ends := {}
	for i in 2:
		pair[i].decided.connect(func(is_won: bool) -> void: ends[i] = is_won)
	is_true(pair[0].is_in_a_round(), "it would cost something")
	pair[0].stand_up()
	is_true(await wait_for(func() -> bool: return ends.size() == 2), "both are told")
	equal(ends, {0: false, 1: true})


## Whoever sees the end first is gone at once, while the last tile is still on its way on the other phone.
func test_every_match_is_decided_once() -> void:
	Sitting.pace = 0.0
	var pairs: Array = [_pair(0), _pair(1), _pair(0), _pair(1)]
	var decided: Array = []
	for pair: Array in pairs:
		for sitting: FarDominoSitting in pair:
			sitting.decided.connect(func(is_won: bool) -> void:
				decided.append([sitting, is_won])
				sitting.line.stand_up())
			sitting.play()
	is_true(await wait_for(func() -> bool: return decided.size() >= 8, 100.0), "all of them end: %d" % decided.size())
	await get_tree().create_timer(0.5).timeout
	equal(decided.size(), 8, "and only once:")
	for pair: Array in pairs:
		var won := decided.filter(func(end: Array) -> bool: return end[0] in pair and end[1])
		equal(won.size(), 1, "one of the two has won:")


func test_a_turn_comes_to_its_end_before_anybody_is_gone() -> void:
	var pair := await _begun()
	Sitting.pace = 0.5
	var ends := []
	pair[1].decided.connect(func(is_won: bool) -> void: ends.append([is_won, pair[1]._is_placing]))
	pair[0]._choice = DominoMind.choose(pair[0].game, 0, pair[0].luck)
	is_true(await wait_for(func() -> bool: return pair[1]._heard == 1), "the turn was told")
	pair[0].stand_up()
	is_true(await wait_for(func() -> bool: return not ends.is_empty()), "and that they left")
	equal(ends, [[true, false]], "the tile lies on the table first:")


## Anybody could say that they waited too long. It counts only for somebody who was away.
func test_nobody_is_told_that_they_were_away() -> void:
	var pair := await _begun()
	var ends := []
	pair[1].decided.connect(func(is_won: bool) -> void: ends.append(is_won))
	pair[0].line.mine.left = FarLetter.Left.TIRED_OF_WAITING
	pair[0].line.send()
	is_true(await wait_for(func() -> bool: return not ends.is_empty()), "it is over")
	equal(ends, [true])


func test_the_phone_plays_when_the_tea_is_cold() -> void:
	var pair := await _begun()
	pair[0]._since -= 50000
	is_true(await wait_for(func() -> bool: return pair[1].game.line.size() == 1), "a tile lies there")
	equal(pair[0]._missed, 1)


func test_somebody_who_sleeps_is_not_waited_for() -> void:
	var pair := await _begun()
	var ends := {}
	for i in 2:
		pair[i].decided.connect(func(is_won: bool) -> void: ends[i] = is_won)
	pair[0]._missed = FarDominoSitting.MOST_MISSED
	pair[0]._since -= 50000
	is_true(await wait_for(func() -> bool: return ends.size() == 2), "it is over")
	equal(ends, {0: false, 1: true})


func test_a_cut_line_is_waited_for_and_then_it_is_over() -> void:
	var pair := await _begun()
	var ends := {}
	var left := []
	for i in 2:
		pair[i].decided.connect(func(is_won: bool) -> void: ends[i] = is_won)
	pair[1].line_cut.connect(func(seconds: int) -> void: left.append(seconds))
	pair[1].line_mended.connect(func() -> void: left.append("mended"))
	pair[0].line.is_dead = true
	pair[0].line.is_silent = 20.0
	pair[1]._since -= 70000
	is_true(await wait_for(func() -> bool: return not left.is_empty()), "it is noticed")
	is_true(left[0] in [46, 47], "about 47 seconds are left: %s" % [left[0]])
	pair[1]._since += 70000
	is_true(await wait_for(func() -> bool: return left[-1] is String), "they came back in time")
	pair[1]._since -= 130000
	is_true(await wait_for(func() -> bool: return ends.size() == 2), "it is over on both phones")
	equal(ends, {0: false, 1: true}, "the one who was gone has lost:")


func test_without_internet_nobody_else_is_blamed() -> void:
	var pair := await _begun()
	var left := []
	pair[1].line_cut.connect(func(seconds: int) -> void: left.append(seconds))
	pair[1].line.is_silent = 20.0
	pair[1]._since -= 500000
	is_true(await wait_for(func() -> bool: return left.size() > 2), "it is noticed")
	equal(left[0], -1)
	is_true(not pair[1]._is_settled, "and nothing is decided")


## The phone was in a pocket for five minutes. It looks at the line first, before it decides anything.
func test_a_phone_that_was_asleep_does_not_win() -> void:
	var pair := await _begun()
	var ends := {}
	for i in 2:
		pair[i].decided.connect(func(is_won: bool) -> void: ends[i] = is_won)
	var asleep := pair[1]
	asleep.line.is_silent = 300.0
	asleep._since -= 300000
	asleep._seen -= 300000
	await get_tree().process_frame
	await get_tree().process_frame
	asleep.line.is_silent = 0.0
	# The other one got tired of it meanwhile. First a turn was made, and that is still to be played here.
	pair[0]._choice = DominoMind.choose(pair[0].game, 0, pair[0].luck)
	is_true(await wait_for(func() -> bool: return pair[0]._clock == FarDominoSitting.Clock.THEM), "a turn was made")
	pair[0]._since -= 130000
	is_true(await wait_for(func() -> bool: return ends.size() == 2), "it is over on both phones")
	equal(ends, {0: true, 1: false}, "the one who slept has lost:")


func test_a_wrong_heap_ends_the_match() -> void:
	Sitting.pace = 0.0
	var lines := _lines()
	var pair: Array[FarDominoSitting] = [_sit(lines[0]), _sit(lines[1])]
	var ends := []
	pair[1].decided.connect(func(is_won: bool) -> void: ends.append(is_won))
	lines[0].is_false = true
	for sitting in pair:
		sitting.play()
	is_true(await wait_for(func() -> bool: return not ends.is_empty(), 60.0), "the guest notices")
	equal(ends, [true])


func test_lines_are_heard_on_the_other_phone() -> void:
	var pair := await _begun()
	var heard := []
	pair[1].spoke.connect(func(words: String) -> void: heard.append(words))
	pair[0].say(2)
	is_true(await wait_for(func() -> bool: return not heard.is_empty()), "they are heard")
	equal(heard, [FarTalk.line(pair[1].line.other.who(), 2)])


func test_every_line_has_a_recording() -> void:
	for who in FarName.FACES:
		equal(FarTalk.LINES[who].size(), 5, who)
		for words: String in Array(FarTalk.LINES[who]) + [FarTalk.WON[who], FarTalk.LOST[who]]:
			is_true(Content.line(who, words) != null, "%s: %s" % [who, words])
	equal(FarTalk.line("n6", 99), "أنا رايح قهوة الميدان.", "whatever number comes, something is said:")
