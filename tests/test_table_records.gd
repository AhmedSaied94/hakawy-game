extends TestCase

const DOMINO := TableRecords.DOMINO
const TAWLA := TableRecords.TAWLA
const CARDS := TableRecords.CARDS
const PLACES := ["cairo", "giza"]

var _records := TableRecords.new()


func test_games_open_one_after_the_other() -> void:
	equal(TableRecords.open_games(0), [])
	equal(TableRecords.open_games(3), [DOMINO])
	equal(TableRecords.open_games(8), [DOMINO, TAWLA])
	equal(TableRecords.open_games(50), [DOMINO, TAWLA, CARDS])


func test_news_are_told_once() -> void:
	equal(_records.news(8), [DOMINO, TAWLA])
	_records.see_all(8)
	equal(_records.news(8), [])
	equal(_records.news(20), [CARDS])


func test_one_win_an_evening_is_paid() -> void:
	equal(_records.finish(DOMINO, true, 4, PLACES).money, 100)
	equal(_records.finish(DOMINO, true, 4, PLACES).money, 0, "the same evening:")
	equal(_records.finish(DOMINO, false, 5, PLACES).money, 0, "a lost match:")
	equal(_records.finish(DOMINO, true, 5, PLACES).money, 100, "after work:")
	equal([_records.won[DOMINO], _records.lost[DOMINO]], [3, 1])


func test_three_stamps_make_a_cup() -> void:
	is_true(_records.finish(DOMINO, true, 1, PLACES).is_stamped, "the first stamp")
	is_true(not _records.finish(DOMINO, true, 1, PLACES).is_stamped, "there is only one for each game")
	_records.finish(TAWLA, true, 1, PLACES)
	equal(_records.next_cup(PLACES), "cairo")
	var prize := _records.finish(CARDS, true, 1, PLACES)
	equal(prize.cup, "cairo")
	equal([prize.money, prize.fame], [500, 10])
	equal(_records.stamps.size(), 0, "a new cup, new stamps:")
	equal(_records.next_cup(PLACES), "giza")


func test_no_cup_is_left() -> void:
	_records.cups = {"cairo": 1, "giza": 1}
	var prize := _records.finish(DOMINO, true, 1, PLACES)
	is_true(not prize.is_stamped and prize.cup.is_empty(), "nothing to win until the next place opens")
	is_true(_records.finish(DOMINO, true, 1, PLACES + ["alex"]).is_stamped, "there it is")


func test_for_fun() -> void:
	_records.finish_for_fun(CARDS, true)
	_records.finish_for_fun(CARDS, false)
	equal([_records.won[CARDS], _records.lost[CARDS], _records.stamps.size(), _records.paid], [1, 1, 0, -1])


func test_a_match_waits() -> void:
	var state := {"kind": 1, "seats": 4, "mine": 35, "theirs": 42, "starter": 1, "carried": 0}
	_records.keep(DOMINO, state)
	equal(_records.match_of(DOMINO, 1, 4), state)
	equal(_records.match_of(DOMINO, 0, 4), {}, "another kind:")
	equal(_records.match_of(TAWLA, 1, 4), {}, "another game:")
	var other := {"kind": 0, "seats": 4, "mine": 7, "theirs": 0, "starter": 0, "carried": 0}
	_records.keep(DOMINO, other)
	equal(_records.match_of(DOMINO, 1, 4), state, "both can wait:")
	_records.let_go(DOMINO, 1, 4)
	equal(_records.match_of(DOMINO, 1, 4), {}, "it is over:")
	equal(_records.match_of(DOMINO, 0, 4), other, "the other one is not:")


func test_it_survives_a_restart() -> void:
	_records.finish(DOMINO, true, 3, PLACES)
	_records.see_all(9)
	_records.keep(TAWLA, {"kind": 0, "seats": 2, "mine": 1, "theirs": 2, "starter": -1, "carried": 0})
	var back := TableRecords.from_json(JSON.parse_string(JSON.stringify(_records.to_json())))
	equal(back.to_json(), _records.to_json())


func test_a_damaged_file_harms_nothing() -> void:
	equal(TableRecords.from_json(null).to_json(), TableRecords.new().to_json())
	equal(TableRecords.from_json([1]).to_json(), TableRecords.new().to_json())
	var odd := TableRecords.from_json({"won": {"domino": -4.0, "chess": 5.0}, "lost": "many", "stamps": {"domino": "x"},
		"paid": 1e30, "waiting": {"domino/0/2": {"mine": "a", "seats": 2}, "chess/0/2": {}, "tawla/0/2": 4}})
	equal(odd.won, {DOMINO: 0} as Dictionary[String, int])
	equal(odd.lost.size(), 0)
	equal(odd.waiting.keys(), ["domino/0/2"])
	equal(odd.match_of(DOMINO, 0, 2).mine, 0)


func test_money_goes_into_the_books() -> void:
	equal(WeekBook.NAMES[WeekBook.GAMES], "مكسب الألعاب")
