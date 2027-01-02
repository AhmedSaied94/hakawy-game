class_name LedgerScreen
extends MarginContainer
## The ledger on its desk: this week, and a page for everybody who wants money from the café.

signal left
signal stock_opened

const WEEK := "week"
const INDEX := "index"
const TITLES: Dictionary[String, String] = {WEEK: "الأسبوع", Accounts.WAGES: "العمال", Accounts.RENT: "الإيجار", Accounts.BILLS: "الفواتير",
	INDEX: "الفهرس", Accounts.PRICES: "الأسعار", Accounts.CLUB: "الجمعية", Accounts.LENDING: "السلف", Accounts.BRANCHES: "الفروع"}
## The pages of the second row of tabs. See [TradePages].
const TRADE: PackedStringArray = [Accounts.PRICES, Accounts.CLUB, Accounts.LENDING, Accounts.BRANCHES]
## Chapters that are written on the page of another one.
const ALSO_ON: Dictionary[String, String] = {Accounts.CREW: Accounts.WAGES, Accounts.TAXES: Accounts.BILLS,
	Accounts.REPAIRS: Accounts.BILLS}
## Nobody puts 124 pounds into an envelope.
const ROUND := 5

## The page to open first.
var page := WEEK

var _tabs: Dictionary[String, Button] = {}
var _content := Content.all
var _facts: Dictionary = _content.accounts

@onready var _view: DeskView = %View
@onready var _paper: BookPage = %Page
@onready var _trade := TradePages.new(_paper, _show_page)


func _ready() -> void:
	%Leave.pressed.connect(left.emit)
	%Stock.pressed.connect(stock_opened.emit)
	%Stock.visible = Progress.accounts.counts(Accounts.STOCK)
	_add_tabs()
	Progress.changed.connect(_refresh)
	_refresh()
	Sounds.play("paper")


## Where a chapter is to be found.
static func page_of(chapter: String) -> String:
	var found: String = ALSO_ON.get(chapter, chapter)
	return found if TITLES.has(found) else INDEX


func _add_tabs() -> void:
	for id in TITLES:
		if not id in [WEEK, INDEX] and not Progress.accounts.chapters.has(id):
			continue
		var tab := Button.new()
		tab.text = TITLES[id]
		tab.theme_type_variation = &"BookTab"
		tab.toggle_mode = true
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.pressed.connect(_turn_to.bind(id))
		(%Front if id in TRADE else %Tabs).add_child(tab)
		_tabs[id] = tab
	%Front.visible = %Front.get_child_count() > 0


func _turn_to(id: String) -> void:
	page = id
	Sounds.play("paper")
	%Scroll.scroll_vertical = 0
	_show_page()


func _refresh() -> void:
	%Money.text = "%d ج" % Progress.money
	_show_page()


func _show_page() -> void:
	var accounts := Progress.accounts
	for id in _tabs:
		_tabs[id].set_pressed_no_signal(id == page)
	_paper.clear()
	if page in TRADE:
		_view.show_scene(_trade.write(page))
		return
	if page == Accounts.WAGES and accounts.counts(Accounts.CREW):
		_view.show_scene(_write_crew(accounts))
		return
	_view.show_evening(accounts, _facts, Progress.money)
	match page:
		WEEK:
			_paper.week(accounts.book, "مكسب الأسبوع لحد دلوقتي")
		Accounts.WAGES:
			_write_wages(accounts)
		Accounts.RENT:
			_write_rent(accounts)
		Accounts.BILLS:
			_write_bills(accounts)
		INDEX:
			_write_index(accounts)


func _write_wages(accounts: Accounts) -> void:
	var workers := accounts.workers(_facts, Progress.upgrades)
	_paper.heading("قبض العمال")
	var sum := 0
	var whole := 0
	for id: String in workers:
		var wage := accounts.wage(id, workers[id])
		var earned := accounts.earned(id, workers[id])
		sum += earned
		whole += wage * Accounts.WEEK
		_paper.line("%s، %d ج في الليلة" % [Content.person_name(id), wage], earned, BookPaint.RED_INK)
	_paper.total("لحد دلوقتي", sum, BookPaint.RED_INK)
	_paper.space()
	_paper.text("يوم القبض بعد %s، وهيبقوا %d ج. لو اتأخرت عليهم: %s." % [
		ArabicCount.of(accounts.nights_to_payday(), "ليلة كسبانة", "ليلتين كسبانين", "ليالي كسبانة"), whole, _warnings(workers)])
	_write_old_debts(workers, accounts)


## Everybody with their mood. A glass of tea on the desk shows the same.
func _write_crew(accounts: Accounts) -> TradeDesk.Scene:
	var workers := accounts.workers(_facts, Progress.upgrades)
	var people := []
	_paper.heading("قبض العمال")
	for id: String in workers:
		var nights := accounts.crew.nights_of(id, workers[id], accounts.days)
		var feeling := accounts.crew.mood_of(id)
		var advance: int = accounts.crew.advances.get(id, 0)
		var words := "%s × %d ج" % [
			ArabicCount.of(nights, "ليلة", "ليلتين", "ليالي") if nights else "لسه مفيش ليالي", accounts.wage(id, workers[id])]
		if advance:
			words += "، وعليه سلفة %d" % advance
		people.append([Content.person_name(id), feeling])
		_paper.worker(people[-1][0], Crew.word_for(feeling), _tone_of(feeling), words, maxi(0, accounts.earned(id, workers[id]) - advance))
	_paper.space()
	_paper.text("الكوباية مليانة على قد المزاج: المبسوط بيشتغل أسرع، والزعلان بيبطّأ. يوم القبض بعد %s." % [
		ArabicCount.of(accounts.nights_to_payday(), "ليلة كسبانة", "ليلتين كسبانين", "ليالي كسبانة")])
	_write_old_debts(workers, accounts)
	return TradeDesk.crew(people, accounts.nights_to_payday(), DeskView.fullness(Progress.money))


static func _tone_of(feeling: int) -> Color:
	if feeling >= Crew.HAPPY:
		return BookPage.PROFIT
	return BookPaint.INK if feeling >= Crew.ANGRY else BookPaint.RED_INK


## Who still waits for an older payday, and the lender.
func _write_old_debts(workers: Dictionary, accounts: Accounts) -> void:
	for id: String in workers:
		_offer_to_pay(id, "باقي قبض %s" % Content.person_name(id))
	if accounts.loan:
		_paper.heading("سلفة %s" % Content.person_name(_facts.loan.who))
		var is_next := accounts.week >= accounts.loan_week
		_paper.line("ترجع يوم القبض الجاي" if is_next else "ترجع يوم القبض اللي بعد الجاي", accounts.loan, BookPaint.RED_INK)


static func _warnings(workers: Dictionary) -> String:
	return "، و".join(workers.values().map(func(worker: Dictionary) -> String: return worker.warning))


func _write_rent(accounts: Accounts) -> void:
	_paper.heading("ظرف الإيجار")
	_offer_to_pay(Accounts.RENT, "%s مستني الإيجار القديم" % Content.person_name(_facts.rent.who))
	if _begins_later(accounts, Accounts.RENT):
		return
	var rent := accounts.rent(_facts)
	var missing := rent - accounts.saved
	_paper.text("في الظرف %d ج من %d ج" % [accounts.saved, rent])
	_paper.bar(float(accounts.saved) / maxi(1, rent), "اللي اتحوّش من الإيجار")
	var part := mini(missing, ceili(float(rent) / Accounts.WEEK / ROUND) * ROUND)
	_paper.buttons([
		["حط %d ج" % part if part else "الظرف كامل", _save_up.bind(part), part > 0 and Progress.money >= part],
		["كمّله، %d ج" % missing, _save_up.bind(missing), missing > part and Progress.money >= missing],
		["رجّعهم الدرج", _save_up.bind(-accounts.saved), accounts.saved > 0],
	])
	_paper.switch("حوّش لوحدك من كل ليلة كسبانة", accounts.saves, func(is_on: bool) -> void:
		accounts.saves = is_on
		Progress.save())
	if accounts.has_gift():
		_paper.text("دفعت تلات مرات في المعاد، فالمرة دي بنص التمن.")
	else:
		_paper.text("%s بييجي يوم القبض. تلات مرات في المعاد، والرابعة بنص التمن. لحد دلوقتي: %d." % [Content.person_name(_facts.rent.who),
			accounts.on_time])


func _save_up(amount: int) -> void:
	Sounds.play("coins")
	Payday.save_up(Progress, amount, _facts)


func _write_bills(accounts: Accounts) -> void:
	_paper.heading("فواتير الأسبوع")
	_offer_to_pay(Accounts.BILLS, "فواتير قديمة")
	_offer_to_mend(accounts)
	if _begins_later(accounts, Accounts.BILLS):
		return
	var sum := 0
	for id: String in _facts.bills:
		var bill: Dictionary = _facts.bills[id]
		if bill.has("of_sales") and not accounts.counts(Accounts.TAXES):
			continue
		var used: int = accounts.meters.get(id, 0)
		sum += used
		_paper.line("%s، %s" % [bill.name, bill.note], used, BookPaint.RED_INK)
	_paper.total("لحد دلوقتي", sum, BookPaint.RED_INK)
	_paper.space()
	_paper.text("بتتدفع يوم القبض. كل جهاز جديد في الدكان بيزوّد الكهربا، وكل كوباية بتزوّد المياه.")


func _offer_to_mend(accounts: Accounts) -> void:
	for id in accounts.repairs.broken:
		if _facts.devices.has(id):
			var price := Deals.price_to_mend(accounts, id, _facts)
			_paper.offer(_facts.devices[id].title, _facts.devices[id].note, "تصليح، %d ج" % price, _mend.bind(id), Progress.money >= price)
			_paper.space()


func _mend(id: String) -> void:
	if Deals.mend(Progress, _content, id):
		Sounds.play("win")
		BookTalk.speak(_facts.devices[id].mended)


## Was the chapter read, but does it count only from the next payday on?
func _begins_later(accounts: Accounts, chapter: String) -> bool:
	if accounts.counts(chapter):
		return false
	_paper.text("بيبدأ من الأسبوع الجاي، بعد القبض.")
	return true


func _offer_to_pay(id: String, words: String) -> void:
	var late: int = Progress.accounts.late.get(id, 0)
	if late == 0:
		return
	_paper.space()
	_paper.total(words, late, BookPaint.RED_INK)
	_paper.buttons([["ادفع المتأخر، %d ج" % late, _pay_late.bind(id), Progress.money >= late]])


func _pay_late(id: String) -> void:
	if Payday.pay_late(Progress, id):
		Sounds.play("win")


func _write_index(accounts: Accounts) -> void:
	_paper.heading("فهرس الدفتر")
	for id in Accounts.CHAPTERS:
		var chapter: Dictionary = _facts.chapters[id]
		var nights := int(chapter.after) - Progress.stars.size()
		var state := "مفتوح" if accounts.counts(id) else "من الأسبوع الجاي"
		if not accounts.chapters.has(id):
			state = "بعد %s" % ArabicCount.of(nights, "ليلة", "ليلتين", "ليالي") if nights > 0 else "قريب"
		_paper.chapter(chapter.title, chapter.note, state, accounts.chapters.has(id))
