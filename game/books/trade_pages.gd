class_name TradePages
extends RefCounted
## The pages of the ledger about the prices, the savings club, what people owe, and the branches.
## Each comes with what lies on the desk meanwhile: see [TradeDesk].

## Above this the guests find everything here much too dear, and below that much cheaper than they expect.
const MUCH := 0.1
const TURNS: Dictionary[SavingsClub.Turn, String] = {SavingsClub.Turn.EARLY: "بدري", SavingsClub.Turn.MIDDLE: "في النص",
	SavingsClub.Turn.LAST: "في الآخر"}

var _paper: BookPage
## Writes the page again.
var _redraw: Callable
var _facts: Dictionary = Content.all.accounts
## The sum and the turn that are picked for the next savings club.
var _sum := 0
var _turn := SavingsClub.Turn.LAST
## What the last one who was asked for money said: [who, words].
var _said: Array = []


func _init(paper: BookPage, redraw: Callable) -> void:
	_paper = paper
	_redraw = redraw


func write(page: String) -> TradeDesk.Scene:
	match page:
		Accounts.PRICES:
			return _prices()
		Accounts.CLUB:
			return _club()
		Accounts.LENDING:
			return _debts()
	return _branches()


func _prices() -> TradeDesk.Scene:
	var list := Progress.accounts.prices
	_paper.heading("سعر كل نوع")
	var rows := []
	for kind: String in _facts.kinds:
		rows.append([_facts.kinds[kind].name, list.level_of(kind)])
		_paper.choice(_facts.kinds[kind].name, PriceList.NAMES, list.level_of(kind), _set_price.bind(kind))
	_paper.saying(_opinion(list))
	return TradeDesk.prices(rows, _full())


func _set_price(level: int, kind: String) -> void:
	Sounds.play("coins")
	Deals.set_price(Progress, kind, level)


## What the guests of the next night will think of it.
func _opinion(list: PriceList) -> String:
	var night := Content.night(Journey.next_night())
	var setup := ShiftSetup.from_night(night, 0, Content.all, 0, Progress.upgrades)
	var over := setup.too_dear(list, Progress.fame)
	if over > MUCH:
		return "الزباين شايفينها غالية أوي: ناس أقل، وصبر أقل، وبقشيش أقل."
	if over > 0.0:
		return "غالية شوية على القهوة دلوقتي. كام زبون مش هيقعدوا."
	if over < -MUCH:
		return "الزباين راضية وزيادة. القهوة تستحمل أعلى من كده."
	return "الأسعار مناسبة، والزباين راضية."


func _club() -> TradeDesk.Scene:
	var accounts := Progress.accounts
	var members := []
	if accounts.club.is_running():
		_write_club(accounts.club)
		for id in accounts.club.members:
			var is_us := id == SavingsClub.ME
			members.append(["قهوتنا" if is_us else Content.person_name(id), is_us])
	else:
		_offer_club(accounts)
	return TradeDesk.club(members, accounts.club.week, accounts.nights_to_payday())


func _write_club(club: SavingsClub) -> void:
	_paper.heading("الجمعية ماشية")
	_paper.line("القسط كل أسبوع", club.part, BookPaint.RED_INK)
	if club.debt:
		_paper.line("متأخر علينا", club.debt, BookPaint.RED_INK)
	_paper.note("عدّى منها", "%d من %d" % [mini(club.week, club.members.size()), club.members.size()])
	var left := club.weeks_to_pot()
	var turn := "يوم القبض الجاي" if left == 0 else "بعد %s" % ArabicCount.of(left + 1, "أسبوع", "أسبوعين", "أسابيع")
	_paper.note("دورنا نقبض %d ج" % club.pot(), turn if left >= 0 else "قبضناها")
	_paper.space()
	_paper.text("القسط بيتدفع مع القبض. اللي يتأخر سمعته تنزل %d، واللي يكمّل للآخر من غير تأخير سمعته تزيد %d." % [
		-SavingsClub.FAME_FOR_MISSING, SavingsClub.FAME_FOR_GOOD_END])


func _offer_club(accounts: Accounts) -> void:
	var sums := Deals.sums_for_club(accounts, _facts)
	_paper.heading("ادخل جمعية")
	_paper.text("%d أفراد بيدفعوا كل أسبوع، وواحد منهم يقبض الكل." % SavingsClub.SIZE)
	_paper.choice("القسط", sums.map(func(sum: int) -> String: return "%d ج" % sum), _sum, _pick.bind(&"_sum"))
	var turns := TURNS.keys().filter(accounts.club.can_begin)
	_paper.choice("الدور", turns.map(func(turn: SavingsClub.Turn) -> String: return TURNS[turn]), turns.find(_turn),
		func(number: int) -> void: _pick(turns[number], &"_turn"))
	var week := SavingsClub.WEEKS[_turn] + 1
	_paper.saying("القسط %d ج، والقبض %d ج في الأسبوع %d." % [sums[_sum], sums[_sum] * SavingsClub.SIZE, week])
	_paper.buttons([["ادخل الجمعية", _join.bind(sums[_sum]), true]])
	if not accounts.club.can_begin(SavingsClub.Turn.EARLY):
		_paper.text("اللي يكمّل جمعية من غير تأخير يقدر يقبض بدري في اللي بعدها.")


func _pick(number: int, what: StringName) -> void:
	set(what, number)
	Sounds.play("paper")
	_redraw.call()


func _join(sum: int) -> void:
	Sounds.play("coins")
	Deals.begin_club(Progress, Content.all, sum, _turn)


func _debts() -> TradeDesk.Scene:
	var accounts := Progress.accounts
	var evenings := Progress.street.evenings
	_paper.heading("لينا عند الناس")
	var rows := []
	for debt in accounts.debts.debts:
		var nights := debt.due - evenings
		var when := "بعد %s" % ArabicCount.of(nights, "ليلة", "ليلتين", "ليالي") if nights > 0 else "المعاد عدّى"
		var who := Content.person_name(debt.who)
		rows.append([who, debt.amount, when, nights <= 0])
		_paper.line("%s، %s" % [who, when], debt.amount, BookPaint.RED_INK if nights <= 0 else BookPaint.INK)
		if nights <= 0:
			var can_ask: bool = accounts.debts.can_ask(debt, evenings) and _facts.lending.people.has(debt.who)
			_paper.buttons([["كلمة بذوق", _ask.bind(debt.who, DebtBook.Word.KIND), can_ask],
				["كلمة شديدة", _ask.bind(debt.who, DebtBook.Word.FIRM), can_ask], ["مسامحة", _forgive.bind(debt.who), true]])
	if rows.is_empty():
		_paper.text("محدش عليه حاجة دلوقتي. اللي يحتاج سلفة هييجي يطلبها.")
	if _said:
		_paper.saying(BookTalk.quote(_said))
	if rows:
		_paper.text("الكلام مع كل واحد مرة في الليلة. الشدّة بتجيب الفلوس أسرع، بس السمعة تقل %d. والمسامحة السمعة تزيد %d." % [
			-DebtBook.FAME_FOR_FIRM, DebtBook.FAME_FOR_FORGIVING])
	return TradeDesk.debts(rows, accounts.nights_to_payday(), _full())


func _ask(who: String, word: DebtBook.Word) -> void:
	var answer := Deals.ask_back(Progress, Content.all, who, word)
	if answer == null:
		return
	Sounds.play("coins" if answer.money else "paper")
	_hear(answer.reply)


func _forgive(who: String) -> void:
	_hear(Deals.forgive(Progress, Content.all, who))


func _hear(line: Array) -> void:
	_said = line
	if line:
		BookTalk.speak(line)
	_redraw.call()


func _branches() -> TradeDesk.Scene:
	var open := Progress.accounts.branches.open
	var towns: PackedStringArray = []
	_paper.heading("فروع القهوة")
	for place in Content.all.places_in_order():
		if open.has(place):
			towns.append(Content.all.places[place].name)
			_paper.note(towns[-1], "%d ج كل ليلة كسبانة" % Branches.income(place, Content.all))
	for place in Branches.possible(Content.all, Progress.stars):
		if not open.has(place):
			var price := Branches.price(place, Content.all)
			_paper.offer(Content.all.places[place].name, "يجيب %d ج كل ليلة كسبانة" % Branches.income(place, Content.all), "افتح، %d ج" % price,
				_open_branch.bind(place), Progress.money >= price)
	_paper.space()
	_paper.text("أي محافظة لياليها خلصت تقدر تفتح فيها فرع، ومفتاحه يتعلّق هنا.")
	return TradeDesk.branches(towns, _full())


func _open_branch(place: String) -> void:
	if Deals.open_branch(Progress, Content.all, place):
		Sounds.play("win")


func _full() -> float:
	return DeskView.fullness(Progress.money)
