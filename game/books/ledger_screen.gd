class_name LedgerScreen
extends MarginContainer
## The ledger on its desk: this week, and a page for everybody who wants money from the café.

signal left
signal stock_opened

const WEEK := "week"
const INDEX := "index"
const TITLES: Dictionary[String, String] = {WEEK: "الأسبوع", Accounts.WAGES: "القبض", Accounts.RENT: "الإيجار", Accounts.BILLS: "الفواتير",
	INDEX: "الفهرس"}
## Nobody puts 124 pounds into an envelope.
const ROUND := 5

## The page to open first.
var page := WEEK

var _tabs: Dictionary[String, Button] = {}
var _content := Content.all
var _facts: Dictionary = _content.accounts

@onready var _view: DeskView = %View
@onready var _paper: BookPage = %Page


func _ready() -> void:
	%Leave.pressed.connect(left.emit)
	%Stock.pressed.connect(stock_opened.emit)
	%Stock.visible = Progress.accounts.counts(Accounts.STOCK)
	_add_tabs()
	Progress.changed.connect(_refresh)
	_refresh()
	Sounds.play("paper")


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
		%Tabs.add_child(tab)
		_tabs[id] = tab


func _turn_to(id: String) -> void:
	page = id
	Sounds.play("paper")
	%Scroll.scroll_vertical = 0
	_show_page()


func _refresh() -> void:
	%Money.text = "%d ج" % Progress.money
	_view.show_evening(Progress.accounts, _facts, Progress.money)
	_show_page()


func _show_page() -> void:
	var accounts := Progress.accounts
	for id in _tabs:
		_tabs[id].set_pressed_no_signal(id == page)
	_paper.clear()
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
	_paper.heading("قبض العمال")
	var sum := 0
	var whole := 0
	for id: String in _facts.workers:
		var wage := accounts.wage(_facts.workers[id])
		sum += wage * accounts.days
		whole += wage * Accounts.WEEK
		_paper.line("%s، %d ج في الليلة" % [Content.person_name(id), wage], wage * accounts.days, BookPaint.RED_INK)
	_paper.total("لحد دلوقتي", sum, BookPaint.RED_INK)
	_paper.space()
	_paper.text("يوم القبض بعد %s، وهيبقوا %d ج. لو اتأخرت عليهم: %s." % [
		ArabicCount.of(accounts.nights_to_payday(), "ليلة كسبانة", "ليلتين كسبانين", "ليالي كسبانة"), whole, _warnings()])
	for id: String in _facts.workers:
		_offer_to_pay(id, "%s لسه ماقبضش" % Content.person_name(id))
	if accounts.loan:
		_paper.heading("سلفة %s" % Content.person_name(_facts.loan.who))
		var is_next := accounts.week >= accounts.loan_week
		_paper.line("ترجع يوم القبض الجاي" if is_next else "ترجع يوم القبض اللي بعد الجاي", accounts.loan, BookPaint.RED_INK)


func _warnings() -> String:
	return "، و".join(_facts.workers.values().map(func(worker: Dictionary) -> String: return worker.warning))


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
	if _begins_later(accounts, Accounts.BILLS):
		return
	var sum := 0
	for id: String in _facts.bills:
		var bill: Dictionary = _facts.bills[id]
		var used: int = accounts.meters.get(id, 0)
		sum += used
		_paper.line("%s، %s" % [bill.name, bill.note], used, BookPaint.RED_INK)
	_paper.total("لحد دلوقتي", sum, BookPaint.RED_INK)
	_paper.space()
	_paper.text("بتتدفع يوم القبض. كل جهاز جديد في الدكان بيزوّد الكهربا، وكل كوباية بتزوّد المياه.")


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
