class_name FarTableScreen
extends TableScreen
## A table where somebody far away sits across: how long each may think, what the two say to each other,
## and what happens when the line is cut.

## How large the number beside the glass may be away from it, on the screen.
const BESIDE_GLASS := Vector2(38, -20)
const LATE := 0.3
const LATE_INK := Color("f0a58f")
const INK := Color("f6d98c")

var line: FarLine

var _talked: Tween


func _ready() -> void:
	super()
	%FarName.text = line.other.full()
	%GiveUp.pressed.connect(_stand_up)
	for i in FarTalk.LINES[line.me.who()].size():
		var key := Button.new()
		key.text = FarTalk.line(line.me.who(), i)
		key.theme_type_variation = &"SayKey"
		key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		key.pressed.connect(_say_mine.bind(i))
		%Lines.add_child(key)


## The score between the two, as it is now.
func score_between() -> PackedInt32Array:
	return FarBook.ours().score_with(line.other_id)


func go_back() -> void:
	if %Tray.visible:
		%Tray.hide()
	else:
		super()


func _sit_down() -> Sitting:
	var far := FarDominoSitting.new()
	far.line = line
	return far


func _listen() -> void:
	super()
	var far: FarDominoSitting = sitting
	far.timed.connect(_show_time)
	far.line_cut.connect(_show_cut)
	far.line_mended.connect(%CutOver.hide)
	far.spoke.connect(func(words: String) -> void: _speak(words, line.other.who()))
	far.wants_to_talk.connect(_turn_tray)
	_view.touched.connect(%Tray.hide.unbind(1))


func _kept_match() -> Dictionary:
	return {}


func _keep() -> void:
	pass


## There is no money in it. Whoever loses pays for the tea, and that is written down.
func _settle(is_won: bool) -> void:
	line.matches += 1
	FarBook.ours().write_down(line.other_id, is_won)
	%CutOver.hide()
	%Tray.hide()
	%Clock.hide()


## Only what the other one has chosen is heard, and a greeting.
func _say(moment: String, who: String) -> void:
	if moment == TableTalk.START:
		_speak(FarTalk.line(who, 0), who)


func _turn_tray() -> void:
	%Tray.visible = not %Tray.visible
	%MyTalk.hide()


func _say_mine(number: int) -> void:
	%Tray.hide()
	var far: FarDominoSitting = sitting
	far.say(number)
	var words := FarTalk.line(line.me.who(), number)
	%MyTalkText.text = "«%s»" % words
	%MyTalk.show()
	var recording := Content.line(line.me.who(), words)
	Sounds.speech.say(recording, line.me.who(), Speech.Urgency.ANSWER)
	if _talked:
		_talked.kill()
	_talked = create_tween()
	_talked.tween_callback(%MyTalk.hide).set_delay(maxf(READ, recording.get_length() if recording else 0.0))


func _show_time(part: float, seconds: int, _is_mine: bool) -> void:
	var far: FarDominoSitting = sitting
	%Clock.visible = true
	%ClockText.text = str(seconds)
	%ClockText.modulate = LATE_INK if part < LATE else Color.WHITE
	%Clock.reset_size()
	%Clock.global_position = _view.global_position + _view.on_screen(far.glass_at()) + BESIDE_GLASS


func _show_cut(seconds: int) -> void:
	%LeaveOver.hide()
	%Tray.hide()
	%CutOver.show()
	if seconds < 0:
		%CutNote.text = "النت عندك قطع. بنحاول نرجّعه.."
		return
	var hears := "مش سامعانا. مستنيينها ترجع" if line.other.is_woman() else "مش سامعنا. مستنيينه يرجع"
	var back := "مارجعتش" if line.other.is_woman() else "مارجعش"
	@warning_ignore("integer_division")
	%CutNote.text = "%s %s، فاضل %d:%02d. لو %s، العشرة ليك." % [line.other.full(), hears, seconds / 60, seconds % 60, back]
