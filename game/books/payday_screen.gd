class_name PaydayScreen
extends MarginContainer
## The evening everybody gets what is theirs. What cannot be paid can wait, and has its price.

signal closed(statement: Payday.Statement)

const ROW := preload("res://game/books/due_row.tscn")

var _content := Content.all
var _facts: Dictionary = _content.accounts
var _dues := Payday.dues(Progress.accounts, _content, Progress.upgrades)
## Ids of what the player is going to pay. Everything, until they think of something else.
var _paid := PackedStringArray(_dues.map(func(due: Payday.Due) -> String: return due.id))

@onready var _view: DeskView = %View


func _ready() -> void:
	%Saying.text = BookTalk.quote(_facts.words.payday)
	for due in _dues:
		var row: DueRow = ROW.instantiate()
		%Rows.add_child(row)
		row.toggled.connect(_toggle.bind(due.id))
	%Pay.pressed.connect(_pay)
	%Borrow.pressed.connect(_borrow)
	Progress.changed.connect(_refresh)
	_refresh()
	Sounds.play("paper")
	BookTalk.say("payday")


func _toggle(is_paid: bool, id: String) -> void:
	# In the order of the sheet, and as a new list: the desk compares it with the old one.
	_paid = PackedStringArray(_dues.map(func(due: Payday.Due) -> String: return due.id).filter(func(other: String) -> bool:
		return is_paid if other == id else _paid.has(other)))
	Sounds.play("glass" if is_paid else "paper")
	Settings.buzz(Feel.STAMP)
	_refresh()


func _refresh() -> void:
	var waiting := _dues.filter(func(due: Payday.Due) -> bool: return not _paid.has(due.id))
	for i in _dues.size():
		(%Rows.get_child(i) as DueRow).show_due(_dues[i], _paid.has(_dues[i].id))
	_view.show_payday(_dues, _paid, Progress.accounts, _facts, Progress.money)
	var sum := _sum()
	var missing := sum - Progress.money
	var most := Payday.most_to_lend(Progress.accounts, _facts)
	%Money.text = "معاك %d ج" % Progress.money
	%Warning.text = "كله مدفوع. الله ينوّر."
	if missing > 0:
		%Warning.text = "ناقصك %d ج. أجّل حاجة، أو استلف من %s." % [missing, Content.person_name(_facts.loan.who)]
		if missing > most:
			%Warning.text = "ناقصك %d ج. أجّل حاجة الأول." % missing
	elif waiting:
		%Warning.text = "لو أجّلت: %s" % "، و".join(waiting.map(func(due: Payday.Due) -> String: return due.warning))
	%Pay.text = "ادفع %d ج وقفّل" % sum if sum else "قفّل الأسبوع"
	%Pay.disabled = missing > 0
	%Borrow.visible = missing > 0 and missing <= most
	%Borrow.text = "استلف %d ج" % maxi(0, missing)


func _sum() -> int:
	return Payday.total(_dues.filter(func(due: Payday.Due) -> bool: return _paid.has(due.id)))


func _borrow() -> void:
	Sounds.play("coins")
	Payday.borrow(Progress, _sum() - Progress.money)


func _pay() -> void:
	Progress.changed.disconnect(_refresh)
	Sounds.play("win" if _paid.size() == _dues.size() else "coins")
	closed.emit(Payday.close(Progress, _content, _paid))
