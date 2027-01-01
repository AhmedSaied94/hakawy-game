extends TestCase
## The café across the street: its part of the guests, what its owner does, and answers whose
## result comes some evenings later.

const WHO := "sultan"
const LATER := {"nights": 3, "talk": [["boss", "رجعوا!"]], "money": 50, "fame": 2, "street": -10}
const MOVE := {"title": "حركة", "after": 2, "talk": [["sultan", "مساء الخير"]], "question": "نعمل إيه؟", "choices": [
	{"text": "ندفع", "note": "80 ج", "reply": ["boss", "ماشي"], "money": -80, "street": -6, "later": LATER},
	{"text": "نستنى", "note": "ببلاش", "reply": ["boss", "ماشي"], "street": 4}]}

var _content := PackContent.new()
var _street := Street.new()
var _progress: Node


func _enter_tree() -> void:
	_content.street = {"who": WHO, "after": 2, "lost": "خطفها", "won": "رجعت", "beaten": {"title": "خلاص", "talk": [["sultan", "خلاص"]],
		"price": 300, "each_night": 2, "fame": 15}}
	_content.moves = {"late": MOVE.merged({"after": 5}, true), "early": MOVE}
	_progress = load("res://engine/progress.gd").new()
	_progress._file = "user://test_street.json"
	DirAccess.remove_absolute(_progress._file)
	add_child(_progress)
	_progress.money = 1000
	_progress.fame = 10
	_progress.street = _street


func _evenings(count: int, stars := 2) -> void:
	for i in count:
		_street.end_evening(stars, true)


func test_he_comes_after_some_nights() -> void:
	is_true(not _street.is_open(_content, 1), "not yet")
	is_true(_street.is_open(_content, 2), "now")
	is_true(not _street.is_open(PackContent.new(), 50), "never, when no pack brings him")
	_street.end_evening(3, false)
	equal(_street.share, Street.START, "nothing happens before he is here:")
	equal(_street.evenings, 1, "evenings count all the same:")


func test_good_evenings_win_guests_and_bad_ones_lose_them() -> void:
	var at_the_end: Array[int] = []
	for stars in 4:
		_street.share = Street.START
		_evenings(60, stars)
		at_the_end.append(_street.share)
	for stars in 3:
		is_true(at_the_end[stars] > at_the_end[stars + 1], "more stars, more guests: %s" % [at_the_end])
	is_true(at_the_end[0] <= Street.DRAWN_TO[0] and at_the_end[3] >= Street.DRAWN_TO[3], "it never runs away: %s" % [at_the_end])


func test_his_part_of_the_money() -> void:
	for pair: Array in [[100, -15], [60, -7], [32, 0], [20, 3], [0, 8]]:
		_street.share = pair[0]
		equal(_street.percent(), pair[1], "with %d%% of the guests:" % pair[0])


func test_moves_come_one_by_one() -> void:
	is_true(_street.next_card(_content, 1) == null, "too early")
	var card := _street.next_card(_content, 9)
	equal(card.key, "move/early", "the older one comes first:")
	is_true(card.is_move(), "it wants an answer")
	var gain := _street.close_card(card, 1)
	equal(int(gain.get("money", 0)), 0, "waiting is free:")
	equal(_street.share, Street.START + 4, "but he wins guests:")
	is_true(_street.next_card(_content, 9) == null, "one card an evening")
	_evenings(1)
	is_true(_street.next_card(_content, 9) == null, "he rests")
	_evenings(Street.REST - 1)
	equal(_street.next_card(_content, 9).key, "move/late", "then the next:")
	_street.close_card(_street.next_card(_content, 9), 1)
	_evenings(Street.REST)
	is_true(_street.next_card(_content, 9) == null, "no move comes twice")


func test_an_answer_comes_back_later() -> void:
	_progress.stars.assign({"one": 1, "two": 1})
	_street.close_card(_street.next_card(_content, 2), 0)
	equal(_street.share, Street.START - 6, "at once:")
	_evenings(2)
	is_true(_street.next_card(_content, 2) == null, "not yet")
	_evenings(1)
	var card := _street.next_card(_content, 2)
	equal(card.title, "بعد 3 ليالي")
	equal(card.about, "ندفع", "it tells what it came of:")
	is_true(not card.is_move(), "nothing to decide")
	var share := _street.share
	_progress.close_card(card, _content)
	equal(_progress.money, 1050, "money:")
	equal(_progress.fame, 12, "fame:")
	equal(_street.share, share - 10, "guests:")
	is_true(_street.due.is_empty(), "it comes once")
	_progress.close_card(card, _content)
	equal(_progress.money, 1050, "two fingers on the button pay once:")


func test_what_a_lost_pack_asked_is_forgotten() -> void:
	for key: String in ["move/gone/0", "night/gone/1", "move/early/7", "move/early/1", "move/early/-1", "nonsense"]:
		_street.due[key] = 0
	_street.answers["early"] = 2
	is_true(_street.next_card(_content, 2) == null, "nothing to tell")
	is_true(_street.due.is_empty(), "and nothing is left: %s" % _street.due)


func test_he_gives_up_and_comes_back() -> void:
	_street.share = 12
	_street.last_card = _street.evenings
	_street.play_trick({"pull": 15})
	equal(_street.share, 0, "no guest is left to him:")
	is_true(not _street.can_play_trick(), "nothing more to win")
	_evenings(1, 0)
	equal(_street.share, 0, "he waits with his flag:")
	var card := _street.next_card(_content, 10)
	equal(card.key, Street.BEATEN)
	_progress.close_card(card, _content)
	equal(_progress.money, 1320, "the prize grows with the nights:")
	equal(_progress.fame, 25, "fame:")
	equal(_street.share, Street.COMEBACK, "he comes back:")
	is_true(_street.next_card(_content, 1) == null, "the flag is gone")


## The game was closed, or the pack was away, before he could say it.
func test_a_victory_is_never_forgotten() -> void:
	_street.share = 0
	is_true(_street.next_card(PackContent.new(), 10) == null, "nobody to give up")
	var back := Street.from_json(JSON.parse_string(JSON.stringify(_street.to_json())))
	equal(back.next_card(_content, 10).key, Street.BEATEN)


func test_nobody_gives_up_before_he_is_here() -> void:
	_content.nights = {"early": {"choices": [{"text": "ندفع", "later": LATER.merged({"street": -40.0}, true)}]}}
	for i in 3:
		_street.due["night/early/0"] = 0
		_progress.close_card(_street.next_card(_content, 1), _content)
		_street.end_evening(3, false)
	equal(_street.share, Street.START, "the street waits for him:")
	equal(_progress.money, 1150, "the rest comes:")


func test_a_trick_an_evening() -> void:
	var trick := {"price": 120, "each_night": 1.5, "pull": 8}
	equal(Street.price_of(trick, 0), 120)
	equal(Street.price_of(trick, 11), 135, "dearer with the nights, and a round price:")
	equal(Street.price_of({"price": 1, "each_night": 0}, 0), 5, "never free:")
	is_true(_progress.play_trick(trick), "the player can pay")
	equal(_progress.money, 880, "paid:")
	equal(_street.share, Street.START - 8, "guests come over:")
	is_true(not _progress.play_trick(trick), "once an evening")
	_evenings(1)
	_progress.money = 100
	is_true(not _progress.play_trick(trick), "too dear")
	equal(_progress.money, 100, "nothing is paid:")


func test_it_survives_a_restart() -> void:
	_street.close_card(_street.next_card(_content, 2), 0)
	_evenings(2)
	var back := Street.from_json(JSON.parse_string(JSON.stringify(_street.to_json())))
	equal(back.to_json(), _street.to_json())


func test_a_damaged_file_harms_nothing() -> void:
	equal(Street.from_json(null).to_json(), Street.new().to_json(), "nothing saved:")
	var odd := Street.from_json({"share": 900.0, "evenings": -4.0, "last_card": 99.0, "due": {"a": "b", "c": 2.0}, "answers": [1]})
	equal(odd.share, 100, "share:")
	equal(odd.evenings, 0, "evenings:")
	equal(odd.last_card, 0, "a card from the future would block all others:")
	equal(odd.due.size(), 1, "only numbers are taken:")
	equal(odd.answers.size(), 0, "no list of answers:")


func test_the_evening_shows_what_he_took() -> void:
	var content := Content.all
	var night := content.nights["cairo-08"]
	var result := ShiftResult.new()
	result.is_won = true
	result.money = 100
	for i in 7:
		_progress.stars["cairo-0%d" % (i + 1)] = 1
	_street.share = 60
	var money: int = _progress.money
	var lines: Array = _progress.settle(night, ShiftSetup.from_night(night, 0, content), result)
	equal(lines[-1][0], content.street.lost, "the last line:")
	equal(lines[-1][1], -roundi((100 + night.reward) * 0.07), "a part of what came in:")
	is_true(_progress.money < money + 100 + night.reward, "the money is gone")
	_street.share = 10
	lines = _progress.settle(night, ShiftSetup.from_night(night, 0, content), result)
	equal(lines[-1][0], content.street.won, "guests of his bring money:")


func test_an_answer_before_a_night_comes_back_too() -> void:
	var content := Content.all
	var night := content.nights["cairo-01"]
	var result := ShiftResult.new()
	_progress.settle(night, ShiftSetup.from_night(night, 0, content), result)
	is_true(_street.due.is_empty(), "a lost night promises nothing")
	result.is_won = true
	_progress.settle(night, ShiftSetup.from_night(night, 0, content), result)
	equal(_street.due.keys(), ["night/cairo-01/0"])
	_street.due.clear()
	_progress.settle(night, ShiftSetup.from_night(night, 0, content), result)
	is_true(_street.due.is_empty(), "nor does a night that was won before")


## Everything that is written in the packs of this game can be told from beginning to end.
func test_the_whole_story() -> void:
	var told := 0
	for night in range(1, 340):
		_street.end_evening(1 + night % 3, _street.is_open(Content.all, night))
		var card := _street.next_card(Content.all, night)
		if card == null:
			continue
		told += 1
		for line: Array in card.talk:
			is_true(Content.person_name(line[0]) != "", "%s: nobody is called %s" % [card.key, line[0]])
		_progress.close_card(card, Content.all, night % maxi(1, card.choices.size()))
	equal(_street.answers.size(), Content.all.moves.size(), "every move was made:")
	is_true(told > Content.all.moves.size(), "and some answers came back")
