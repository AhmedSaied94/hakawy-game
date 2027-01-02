class_name ShiftScreen
extends Control
## Plays one night: draws the [Shift], and lets the player take part in it.

signal left
signal again

const CASH := preload("res://game/panels/cash_panel.tscn")
const POUR := preload("res://game/panels/pour_panel.tscn")
const DRUM := preload("res://game/panels/drum_panel.tscn")
const RESULT := preload("res://game/panels/result_panel.tscn")
const PAUSE := preload("res://game/pause_screen.tscn")
const RADIO := preload("res://game/radio/radio_screen.tscn")
## The night goes on slowly while the player counts the change. Other panels stop it.
const PACE_AT_THE_TILL := 0.3
## A slow frame must not jump over anything.
const LONGEST_STEP := 0.1
## How often some events must be tapped. The others need one tap.
const EVENT_TAPS: Dictionary[String, int] = {"dark": 3, "coal": 3, "wind": 3, "quarrel": 4}
const CHEER_TIME := 4.0
## The bar of a big night is where the messages are otherwise.
const JOY_BAR_ROOM := 32.0
const EVENT_SIZE := 110.0
const MESSAGE_TIME := 1.4
## The ball and the cat are in the room themselves, so they only get a ring around them.
const EVENT_PICTURES := {"dark": preload("res://art/icons/fuse.png")}
const EVENT_WORDS := {
	"ball": "الكورة جاية! امسكها", "cat": "القطة عينها على الصينية!", "dark": "النور قطع! دوس على الكهربا",
	"goat": "معزة داخلة على الطلبات! هشّها", "coal": "الفحم طفى! ولّعه بسرعة", "wind": "هبّة تراب! اقفل الشيش",
	"inspector": "مفتشة الصحة هنا! استقبلها", "hawi": "الحاوي وصل! نادي عليه", "bus": "أتوبيس رحلة وقف قدام القهوة!",
	"quarrel": "خناقة على الماتش! حوش بينهم",
}
const MISSED_WORDS := {
	"ball": "الكورة خبطت الترابيزات!", "cat": "القطة خدت طلب!", "goat": "المعزة أكلت طلب!",
	"inspector": "المفتشة زعلت وكتبت مخالفة!", "hawi": "الحاوي مشي",
	"quarrel": "الخناقة قلبت الكراسي!",
}
const DONE_WORDS := {"dark": "نوّرت!", "coal": "ولّع!", "wind": "راق الجو", "inspector": "المفتشة مبسوطة", "hawi": "الناس كلها بتتفرج!",
	"quarrel": "صافي يا لبن!"}
const GOAL_WORDS := {"serve": "طلبات", "money": "المكسب", "perfect": "مظبوط", "vip": "استنّت", "lost": "مشيوا",
	"drum": "الطبلة", "joy": "الرضا", "run": "ورا بعض", "tips": "البقشيش", "sell": "طلبات", "party": "الهيصة"}

var night: Dictionary
var choice := 0
## Set for a big night. Then [member night] only says how busy it is and where.
var plan: PartyPlan

var _shift: Shift
var _sounds: ShiftSounds
var _panel: Control
var _pause: PauseScreen
var _radio: RadioScreen
## Was the night paused before the radio was opened?
var _was_paused := false
## The night stands still until the player did what the teacher shows.
var _is_lesson := false
## Orders that wait for the player to pour them.
var _to_pour: Array[DrinkOrder] = []
var _event_taps := 0
var _fade: Tween
var _drum_was_played := false
## The drummers are here, but the player is busy with something else.
var _drum_is_due := false

@onready var _cafe: CafeView = %Cafe
@onready var _hud: Control = %Hud
@onready var _money: Label = %Money
@onready var _clock: Label = %Clock
@onready var _goal: Label = %Goal
@onready var _time: ProgressBar = %Time
@onready var _rail: OrderRail = %Rail
@onready var _powers: HBoxContainer = %Powers
@onready var _event: TextureButton = %Event
@onready var _drum: TextureButton = %Drum
@onready var _mood: Mood = %Mood
@onready var _message: Label = %Message
@onready var _show: PartyShow = %Show
@onready var _dim: ColorRect = %Dim
@onready var _panels: CenterContainer = %Panels
@onready var _teacher: Teacher = %Teacher


func _ready() -> void:
	var setup := _plan_evening()
	setup.put_away(Progress.hidden.keys())
	_shift = Shift.new(setup)
	var time: String = "night" if plan else night.time
	_cafe.open(_shift, Content.place_picture(night.place, time), time == "night", CafeRoom.photos_of_places())
	_rail.shift = _shift
	%Crate.watch(_shift)
	%Crate.told.connect(_say)
	_mood.kind = _weather()
	_cafe.table_tapped.connect(_tap)
	_cafe.radio_tapped.connect(_open_radio)
	_event.pressed.connect(_deal_with_event)
	_drum.pressed.connect(_open_drum)
	%Pause.pressed.connect(pause)
	for i in _powers.get_child_count():
		_powers.get_child(i).pressed.connect(_use_power.bind(i))
	_listen()
	_sounds = PartySounds.new(_shift) if plan else ShiftSounds.new(_shift)
	add_child(_sounds)
	if _cafe.corner:
		_watch_performers(_cafe.corner)
	if plan:
		_show.told.connect(_say)
		_message.offset_top += JOY_BAR_ROOM
		_show.open(_shift, _cafe, _sounds)
	_say(setup.goal_sentence())


func _plan_evening() -> ShiftSetup:
	var setup: ShiftSetup
	if plan:
		setup = ShiftSetup.from_party(plan, night, Content.all, Progress.upgrades)
	else:
		setup = ShiftSetup.from_night(night, choice, Content.all, Progress.losses.get(night.id, 0), Progress.upgrades)
	StockRoom.send_zika(Progress, setup)
	setup.use_accounts(Progress.accounts, Progress.fame)
	return setup


## Stops the night until the player comes back.
func pause() -> void:
	if _pause or _shift.result:
		return
	_pause = PAUSE.instantiate()
	_pause.goal = _shift.setup.goal_sentence()
	_pause.has_radio = plan == null
	# The glass must not fill and the drum must not go on behind it.
	_let_go_on(Node.PROCESS_MODE_DISABLED)
	add_child(_pause)
	Sounds.go_to("pause")
	_pause.resumed.connect(_resume)
	_pause.again.connect(again.emit)
	_pause.left.connect(left.emit)
	_pause.radio_opened.connect(_open_radio)


## The night waits while the player looks for something on the radio.
func _open_radio() -> void:
	# At a big night the radio is silent.
	if plan or _radio:
		return
	_was_paused = _pause != null
	pause()
	if _pause == null:
		return
	_radio = RADIO.instantiate()
	add_child(_radio)
	Sounds.go_to("radio")
	_radio.left.connect(_close_radio)


func _close_radio() -> void:
	_radio.queue_free()
	_radio = null
	if _was_paused:
		Sounds.go_to("pause")
	else:
		_resume()


## The back button of the phone.
func go_back() -> void:
	if _radio:
		_close_radio()
	elif _pause:
		_resume()
	elif _shift.result:
		left.emit()
	else:
		pause()


func _resume() -> void:
	_pause.queue_free()
	_pause = null
	_let_go_on(Node.PROCESS_MODE_INHERIT)
	Sounds.go_to("shift")


func _let_go_on(mode: Node.ProcessMode) -> void:
	for node: Node in [_cafe, _panels, _sounds, _show]:
		node.process_mode = mode


## A number that keeps its sign on the left inside Arabic text.
static func signed(number: int) -> String:
	return "\u2066%+d\u2069" % number


func _listen() -> void:
	_shift.order_ready.connect(func(order: DrinkOrder) -> void:
		if order.wants_perfect:
			_to_pour.append(order))
	_shift.guest_paid.connect(func(guest: Guest, _table: int, tip: int) -> void: _say("%s ج" % signed(guest.bill + tip)))
	_shift.guest_left.connect(func(guest: Guest, _table: int) -> void:
		_cafe.shake(Feel.LEFT_SHAKE)
		_say("%s مشي زعلان" % Content.person_name(guest.who)))
	_shift.guest_sulked.connect(func(_guest: Guest) -> void: _say("زهق من الانتظار، ومفيش بقشيش"))
	_shift.rush_started.connect(func() -> void: _say("ساعة الزحمة!"))
	_shift.power_earned.connect(func() -> void: _say("كسبت قوة!"))
	_shift.event_started.connect(_start_event)
	_shift.event_missed.connect(func(kind: String) -> void:
		_clear_event()
		_cafe.shake(Feel.MISSED_SHAKES.get(kind, 0.0))
		if MISSED_WORDS.has(kind):
			_say(MISSED_WORDS[kind]))
	_shift.finished.connect(_show_result)


## Singers and drummers on an ordinary night.
func _watch_performers(corner: GuestShow) -> void:
	corner.began.connect(func(act: String) -> void:
		_sounds.start_act(act)
		_cafe.cheer(CHEER_TIME)
		_say("دلوقتي.. %s!" % Content.all.acts[act].name))
	corner.ended.connect(func(act: String) -> void:
		_sounds.end_act(act)
		_cafe.cheer(CHEER_TIME))
	_cafe.performer_tapped.connect(func() -> void:
		corner.throw()
		Sounds.play("clap")
		Settings.buzz(Feel.TAP))


func _process(delta: float) -> void:
	if _pause:
		return
	_open_next_panel()
	_is_lesson = _teach()
	var step := minf(delta, LONGEST_STEP) * _pace()
	_shift.step(step)
	# When the night is over the last guests still walk home behind the result, and nobody stops
	# clapping because the player is busy with the candles.
	_cafe.step(minf(delta, LONGEST_STEP) if _shift.result or _show.is_at_its_height() else step)
	_show_state()


## What waited for the player, one thing at a time.
func _open_next_panel() -> void:
	if _panel or _shift.result:
		return
	_to_pour = _to_pour.filter(_shift.can_pour)
	if _drum_is_due:
		_drum_is_due = false
		_open_drum()
	elif _to_pour:
		_open_pour(_to_pour.pop_front())


## Shows what the player has to do now, if they never did it.
func _teach() -> bool:
	if _panel is CashPanel:
		return _teacher.teach("change", _here(_panel.next_note()), _panel.sums())
	if _panel == null and not _shift.result:
		for table in _shift.guests.size():
			var guest := _shift.guests[table]
			if guest and guest.state == Guest.State.PAYING and _teacher.teach("pay", _cafe.table_at(table)):
				return true
			if guest and guest.state == Guest.State.WAITING and _teacher.teach("order", _cafe.table_at(table)):
				return true
		if _shift.powers and _teacher.teach("power", _here(_powers.get_child(0).get_global_rect().get_center())):
			return true
	_teacher.rest()
	return false


## A point of the window on this screen.
func _here(point: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * point


func _use_power(power: int) -> void:
	_teacher.learned("power")
	_sounds.power(power)
	_shift.use_power(power)


func _pace() -> float:
	if _is_lesson or _show.is_at_its_height():
		return 0.0
	if _panel == null:
		return 1.0
	# Nothing may be served before the player had the chance to pour it.
	return PACE_AT_THE_TILL if _panel is CashPanel and _to_pour.is_empty() else 0.0


func _show_state() -> void:
	_hud.visible = not _show.is_at_its_height()
	_message.visible = _hud.visible and not _show.is_reciting()
	if _event.visible:
		var spot := _cafe.intruder_at() if _cafe.has_intruder() else _cafe.event_at(_shift.event)
		_event.position = spot - _event.size / 2.0
	var goal := _shift.goal()
	_money.text = "%d ج" % _shift.money
	_goal.text = "%s %d / %d" % [GOAL_WORDS[_shift.setup.goal_kind], goal[0], goal[1]]
	var seconds := _shift.seconds_left()
	_clock.text = "%d:%02d" % [seconds / 60, seconds % 60]
	_time.value = 1.0 - _shift.time / _shift.setup.seconds
	_drum.visible = _drum_was_played and not goal[2] and _shift.setup.goal_kind == "drum"
	for button: Button in _powers.get_children():
		button.disabled = _shift.powers == 0
	%PowerCount.text = "قوة: %d" % _shift.powers


func _tap(table: int) -> void:
	var guest := _shift.guests[table]
	if _panel or _pause or _show.is_at_its_height() or guest == null:
		return
	Sounds.play("tap")
	Settings.buzz(Feel.TAP)
	if guest.state == Guest.State.WAITING:
		_teacher.learned("order")
	if _shift.tap(table):
		_teacher.learned("pay")
		_open_cash(table)


func _open_cash(table: int) -> void:
	var guest := _shift.guests[table]
	_shift.table_at_till = table
	var panel: CashPanel = CASH.instantiate()
	panel.guest = guest
	_open(panel)
	panel.paid.connect(func(tip_share: float) -> void:
		_teacher.learned("change")
		_close_panel()
		_shift.pay(table, tip_share))


func _open_pour(order: DrinkOrder) -> void:
	var panel: PourPanel = POUR.instantiate()
	panel.drink = order.drinks[0]
	_open(panel)
	panel.poured.connect(func(is_perfect: bool) -> void:
		_close_panel()
		_sounds.poured(is_perfect)
		_shift.pour(order, is_perfect))


func _open_drum() -> void:
	var panel: DrumPanel = DRUM.instantiate()
	_open(panel)
	panel.played.connect(func(hits: int) -> void:
		_close_panel()
		_drum_was_played = true
		_cafe.cheer(CHEER_TIME)
		_cafe.shake(Feel.DRUM_SHAKE)
		_sounds.drummed(hits)
		if _shift.event == "drum":
			_shift.end_event(true, hits)
		else:
			_shift.drum(hits)
		_say("نقوط %s ج" % signed(hits * Shift.DRUM_TIP)))


func _show_result(result: ShiftResult) -> void:
	_close_panel()
	_clear_event()
	_to_pour.clear()
	_drum_is_due = false
	var panel: ResultPanel = RESULT.instantiate()
	panel.result = result
	panel.goal = _shift.setup.goal_sentence()
	if plan:
		panel.party = Content.all.parties[plan.id]
	elif result.is_won and not Progress.stars.has(night.id):
		panel.arrivals = Content.all.arrivals(Progress.stars.size() + 1)
	panel.lines = Progress.settle(night, _shift.setup, result)
	_open(panel)
	panel.closed.connect(left.emit)
	panel.again.connect(again.emit)


func _open(panel: Control) -> void:
	_panel = panel
	_dim.visible = true
	_panels.add_child(panel)


func _close_panel() -> void:
	if _panel:
		_panel.queue_free()
	_panel = null
	_dim.visible = false


func _start_event(kind: String) -> void:
	_cafe.shake(Feel.SHAKES.get(kind, 0.0))
	if kind == "drum":
		_drum_is_due = true
		return
	_event_taps = 0
	_cafe.is_dark = kind == "dark"
	_cafe.is_coal_out = kind == "coal"
	if kind == "wind":
		_mood.kind = "sand"
	_cafe.let_in(kind, Shift.EVENT_TIMES.get(kind, 1.0))
	if kind == "quarrel":
		_cafe.stage.quarrel(true)
	_event.texture_normal = EVENT_PICTURES.get(kind)
	%Ring.visible = _event.texture_normal == null
	_event.size = Vector2.ONE * EVENT_SIZE
	# There is nothing to do about a bus, except work.
	_event.visible = kind != "bus"
	_say(EVENT_WORDS[kind])


func _deal_with_event() -> void:
	var kind := _shift.event
	_event_taps += 1
	var left_to_do: int = EVENT_TAPS.get(kind, 1) - _event_taps
	if kind == "quarrel" and _shift.party.has("is_calm"):
		left_to_do = 0
	if left_to_do > 0:
		_say("%d كمان" % left_to_do)
		return
	if DONE_WORDS.has(kind):
		_say(DONE_WORDS[kind])
	if kind == "hawi":
		_cafe.cheer(CHEER_TIME)
	_clear_event()
	_shift.end_event(true)


func _clear_event() -> void:
	_event.visible = false
	_cafe.let_in("")
	_cafe.is_dark = false
	_cafe.is_coal_out = false
	if plan:
		_cafe.stage.quarrel(false)
	_mood.kind = _weather()


## A dark night is dark in the café itself.
func _weather() -> String:
	var kind: String = night.get("mood", "")
	return "" if kind == "dark" or plan else kind


func _say(words: String) -> void:
	_message.text = words
	_message.modulate.a = 1.0
	if _fade:
		# It belongs to what was said before.
		_fade.kill()
	_fade = create_tween()
	_fade.tween_interval(MESSAGE_TIME)
	_fade.tween_property(_message, "modulate:a", 0.0, 0.5)
