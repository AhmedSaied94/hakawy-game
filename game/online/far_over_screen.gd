class_name FarOverScreen
extends MatchOverScreen
## A match with somebody far away is over: who pays for the tea, the score between the two, and if they
## play another one.

var line: FarLine
var _is_gone := false
var _has_asked := false


func _ready() -> void:
	super()
	%Theirs.text = line.other.full()
	%Again.text = "عشرة كمان"
	line.heard.connect(_refresh)
	var score := FarBook.ours().score_with(line.other_id)
	%Cups.text = "ليك %d، و%s %d" % [score[0], "ليها" if line.other.is_woman() else "ليه", score[1]]
	_refresh()


func _connect_keys() -> void:
	%Leave.pressed.connect(left.emit)
	%Again.pressed.connect(_ask_again)


func _show_view() -> void:
	_view.show_cups(0)
	_view.show_game(TableRecords.DOMINO, line.other.who())
	_view.show_tea(is_won)
	_view.show_end(is_won, false)


func _heading(_is_for_fun: bool) -> String:
	if not is_won:
		return "الشاي عليك"
	return "الشاي على حسابها!" if line.other.is_woman() else "الشاي على حسابه!"


func _about(_is_for_fun: bool) -> String:
	return ""


func _last_words() -> Array:
	var who := line.other.who()
	return [who, FarTalk.LOST[who] if is_won else FarTalk.WON[who]]


func _ask_again() -> void:
	_has_asked = true
	line.want_more()
	_refresh()


func _refresh() -> void:
	if line.is_agreed():
		again.emit()
		return
	_is_gone = line.theirs.left != FarLetter.Left.NO or line.mine.left != FarLetter.Left.NO
	%Again.disabled = _is_gone or _has_asked
	%Prize.text = _about_them()


func _about_them() -> String:
	var name := line.other.full()
	var is_woman := line.other.is_woman()
	if _is_gone:
		return "%s %s." % [name, "روّحت" if is_woman else "روّح"]
	if line.theirs.wants > line.matches:
		return "%s %s عشرة كمان." % [name, "عايزة تلعب" if is_woman else "عايز يلعب"]
	return "مستنيين %s %s.." % [name, "توافق" if is_woman else "يوافق"] if _has_asked else ""
