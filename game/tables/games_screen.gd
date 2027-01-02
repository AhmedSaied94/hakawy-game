class_name GamesScreen
extends MarginContainer
## The corner of the café where people play: who waits for the player, and what there is to win.

signal left
signal chosen(game: String, kind: int, seats: int)
## The player wants to play with somebody far away.
signal phone_opened

const NAMES: Dictionary[String, String] = {TableRecords.DOMINO: "دومينو", TableRecords.TAWLA: "طاولة", TableRecords.CARDS: "كوتشينة"}
## Name and a few words about every kind.
const KINDS: Dictionary[String, Array] = {
	TableRecords.DOMINO: [["بلدي", "ركّب زي زيّه، واسحب من السوق"], ["أمريكاني", "الأطراف لو مضاعف 5 بنقطها"]],
	TableRecords.TAWLA: [["عادة", "اضرب ورجّع"], ["محبوسة", "احبس القشاط"], ["31", "الخانة بقشاطة"]],
	TableRecords.CARDS: [["الكومي", "بصرة، والولد يقش"], ["الشايب", "أربعة، وللضحك"]],
}
const LOCK_SIDE := 24
const ALONE := 2
const FOUR := 4
const STAMP_TURNS: PackedFloat32Array = [-0.1, 0.07, -0.05]
const STAMP_SIZE := Vector2(72, 36)

## What the player played last is offered again.
static var last := {"game": TableRecords.DOMINO, "kind": 0, "seats": ALONE}

var _game: String = last.game
var _kind: int = last.kind
var _seats: int = last.seats
var _tabs: Dictionary[String, Button] = {}

@onready var _view: WaitView = %View


func _ready() -> void:
	%Leave.pressed.connect(left.emit)
	%Play.pressed.connect(_play)
	%Call.pressed.connect(phone_opened.emit)
	%Alone.pressed.connect(_sit_with.bind(ALONE))
	%Four.pressed.connect(_sit_with.bind(FOUR))
	%Money.text = "%d ج" % Progress.money
	for game in NAMES:
		var tab := Button.new()
		tab.text = NAMES[game]
		tab.theme_type_variation = &"BookTab"
		tab.toggle_mode = true
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.icon = null if TableRecords.is_open(game, Progress.stars.size()) else Padlock.PICTURE
		tab.add_theme_constant_override(&"icon_max_width", LOCK_SIDE)
		tab.pressed.connect(_turn_to.bind(game))
		%Tabs.add_child(tab)
		_tabs[game] = tab
	_view.show_cups(Progress.games.cups.size())
	_show_cup()
	_turn_to(_game, _kind)
	Progress.games.see_all(Progress.stars.size())
	Progress.save()


func _play() -> void:
	last = {"game": _game, "kind": _kind, "seats": _seats}
	chosen.emit(_game, _kind, _players())


func _turn_to(game: String, kind := 0) -> void:
	_game = game
	_kind = kind
	for id in _tabs:
		_tabs[id].set_pressed_no_signal(id == game)
	_view.show_game(game)
	_fill_kinds()
	_invite()
	_refresh()


func _sit_with(seats: int) -> void:
	_seats = seats
	_refresh()


func _pick(kind: int) -> void:
	_kind = kind
	_refresh()


## How many sit at the table.
func _players() -> int:
	if _game == TableRecords.CARDS and _kind == TableScreen.SHAYEB:
		return FOUR
	return _seats if _game == TableRecords.DOMINO else ALONE


func _fill_kinds() -> void:
	for old in %Kinds.get_children():
		%Kinds.remove_child(old)
		old.queue_free()
	var group := ButtonGroup.new()
	for i in KINDS[_game].size():
		var words: Array = KINDS[_game][i]
		var card := PickCard.new()
		card.button_group = group
		card.custom_minimum_size = Vector2(0, 92)
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.accessibility_name = "%s. %s" % words
		card.button_pressed = i == _kind
		card.pressed.connect(_pick.bind(i))
		card.add_child(_words_on_card(words))
		%Kinds.add_child(card)


static func _words_on_card(words: Array) -> Control:
	var column := VBoxContainer.new()
	column.set_anchors_preset(PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", -4)
	for i in 2:
		var label := Label.new()
		label.text = words[i]
		label.theme_type_variation = &"BookTitle" if i == 0 else &"PaperText"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = MOUSE_FILTER_IGNORE
		column.add_child(label)
	return column


## The one who waits asks the player to sit down.
func _invite() -> void:
	var who := WaitView.WHO[_game]
	var is_open := TableRecords.is_open(_game, Progress.stars.size())
	var words := TableTalk.line(who, TableTalk.ASK) if is_open else ""
	%Talk.visible = is_open
	%TalkText.text = "«%s»" % words
	if is_open:
		var recording := Content.line(who, words)
		Sounds.speech.say(recording, who, Speech.Urgency.ALERT)
		_view.say(recording.get_length() if recording else 2.0)


func _refresh() -> void:
	var records := Progress.games
	var is_open := TableRecords.is_open(_game, Progress.stars.size())
	%Seats.visible = _game == TableRecords.DOMINO
	%Alone.set_pressed_no_signal(_seats == ALONE)
	%Four.set_pressed_no_signal(_seats == FOUR)
	%Who.text = Content.person_name(WaitView.WHO[_game])
	var won: int = records.won.get(_game, 0)
	var lost: int = records.lost.get(_game, 0)
	%Record.text = "لسه مالعبتوش سوا"
	if won + lost:
		%Record.text = ("كسبتها %d، وكسبتك %d" if TableTalk.is_woman(WaitView.WHO[_game]) else "كسبته %d، وكسبك %d") % [won, lost]
	%Play.disabled = not is_open
	%Call.visible = is_open and _game == TableRecords.DOMINO and FarService.is_there()
	%Play.text = _invitation(is_open)


func _invitation(is_open: bool) -> String:
	if not is_open:
		var nights: int = TableRecords.OPENS_AFTER[_game] - Progress.stars.size()
		return "اكسب %s كمان" % ArabicCount.of(nights, "ليلة", "ليلتين", "ليالي")
	var waiting := Progress.games.match_of(_game, _kind, _players())
	return "كمّل العشرة: %d - %d" % [waiting.mine, waiting.theirs] if waiting else "اقعد العب"


func _show_cup() -> void:
	var place := Progress.games.next_cup(Journey.places_so_far())
	if place.is_empty():
		%CupName.text = "كل الكاسات عندك!"
		%CupNote.text = "الكاس الجاي مع المكان الجاي."
	else:
		%CupName.text = "كاس %s" % Content.all.places[place].name
		%CupNote.text = "اغلب التلاتة، والكاس يقف على الرف."
	for i in NAMES.size():
		var game: String = NAMES.keys()[i]
		var has_stamp := Progress.games.stamps.has(game)
		%Stamps.add_child(_stamp(NAMES[game], has_stamp, STAMP_TURNS[i]))


## A container puts its children straight, so the stamp lies in a box of its own.
static func _stamp(words: String, is_there: bool, turn: float) -> Control:
	var box := Control.new()
	box.custom_minimum_size = STAMP_SIZE
	var stamp := Label.new()
	stamp.text = words
	stamp.theme_type_variation = &"StampOn" if is_there else &"StampOff"
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp.size = STAMP_SIZE
	stamp.pivot_offset = STAMP_SIZE / 2.0
	stamp.rotation = turn if is_there else 0.0
	box.add_child(stamp)
	return box
