class_name RadioScreen
extends Control
## The radio of the café, close up: what is on, the keys, the volume, and everything it can play.

signal left

const ROWS := 2
const ROW_HEIGHT := 52.0
const HEADINGS: Dictionary[Programme.Kind, String] = {Programme.Kind.TAPE: "شرايط القهوة", Programme.Kind.STATION: "محطات لايف (بتصرف نت)",
	Programme.Kind.SONG: "أغانيك"}
const TAPES_ON_DIAL := "شرايط"
const SONGS_ON_DIAL := "أغانيك"
const COMMON_WORDS: PackedStringArray = ["راديو", "إف إم", "الكريم"]

var _buttons: Dictionary[String, Button] = {}

@onready var _view: RadioView = %View
@onready var _scroll: ScrollContainer = %Scroll
@onready var _lists: VBoxContainer = %Lists
@onready var _message: Label = %Message


func _ready() -> void:
	%Leave.pressed.connect(left.emit)
	%Before.pressed.connect(_turn.bind(-1))
	%After.pressed.connect(_turn.bind(1))
	%Power.pressed.connect(_press_power)
	_view.tapped.connect(_press_power)
	%Volume.value = Settings.radio_volume
	%Volume.value_changed.connect(func(value: float) -> void: Settings.radio_volume = value)
	%Volume.drag_ended.connect(func(_is_changed: bool) -> void: Settings.save())
	Sounds.radio.changed.connect(_show_what_is_on)
	_write_dial()
	_fill_lists()
	# The rows have no place before the next frame.
	await get_tree().process_frame
	_scroll_to_picked()


func _turn(by: int) -> void:
	Sounds.radio.turn(by)
	_scroll_to_picked()


## It covers the whole screen. What is behind it need not be drawn meanwhile.
func _enter_tree() -> void:
	get_viewport().disable_3d = true


func _exit_tree() -> void:
	get_viewport().disable_3d = false


func _press_power() -> void:
	Sounds.radio.switch(not Settings.has_radio)


func _show_what_is_on() -> void:
	var now := Sounds.radio.now()
	%Name.text = now.title if now else ""
	%Status.text = Sounds.radio.status()
	%Power.text = "اقفل" if Settings.has_radio else "شغّل"
	_view.radio.is_on = Settings.has_radio
	if now and not is_equal_approx(_view.radio.tuned, now.on_dial):
		_view.radio.tuned = now.on_dial
	for id in _buttons:
		_buttons[id].theme_type_variation = &"PickedKey" if now and id == now.id else &"ListKey"


func _scroll_to_picked() -> void:
	var now := Sounds.radio.now()
	if now and _buttons.has(now.id):
		_scroll.ensure_control_visible(_buttons[now.id])


func _write_dial() -> void:
	var names: Dictionary[String, float] = {TAPES_ON_DIAL: Programme.middle(Programme.Kind.TAPE),
		SONGS_ON_DIAL: Programme.middle(Programme.Kind.SONG)}
	for programme in Sounds.radio.programmes():
		if programme.kind == Programme.Kind.STATION:
			names[_short(programme.title)] = programme.on_dial
	_view.radio.write(names)


## There is little room on the dial, and everybody knows that it is a radio.
static func _short(title: String) -> String:
	var short := title
	for word in COMMON_WORDS:
		short = short.replace(word, "")
	return short.strip_edges() if short.strip_edges() else title


func _fill_lists() -> void:
	_buttons.clear()
	for old in _lists.get_children():
		old.queue_free()
	for kind in HEADINGS:
		var programmes := Sounds.radio.programmes().filter(func(programme: Programme) -> bool: return programme.kind == kind)
		var can_add := kind == Programme.Kind.SONG and MySongs.can_pick()
		if programmes.is_empty() and not can_add:
			continue
		_add_heading(HEADINGS[kind])
		var grid := GridContainer.new()
		grid.columns = 1 if kind == Programme.Kind.SONG else ROWS
		_lists.add_child(grid)
		for programme: Programme in programmes:
			grid.add_child(_row(programme))
		if can_add:
			grid.add_child(_add_button())
	_show_what_is_on()


func _add_heading(words: String) -> void:
	var heading := Label.new()
	heading.text = words
	heading.theme_type_variation = &"Heading"
	heading.add_theme_font_size_override(&"font_size", 24)
	_lists.add_child(heading)


func _row(programme: Programme) -> Control:
	var button := _key(programme.title)
	button.pressed.connect(Sounds.radio.choose.bind(programme.id))
	_buttons[programme.id] = button
	if programme.kind != Programme.Kind.SONG:
		return button
	var row := HBoxContainer.new()
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(button)
	var away := SignButton.new()
	away.text = "شيلها"
	away.theme_type_variation = &"BuyButton"
	away.pressed.connect(_remove.bind(programme))
	row.add_child(away)
	return row


func _add_button() -> Button:
	var button := _key("ضيف أغنية من عندك")
	button.theme_type_variation = &"BuyButton"
	button.pressed.connect(_pick_song)
	return button


func _key(words: String) -> Button:
	var button := SignButton.new()
	button.text = words
	button.theme_type_variation = &"ListKey"
	button.custom_minimum_size.y = ROW_HEIGHT
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return button


func _pick_song() -> void:
	var error := DisplayServer.file_dialog_show("اختار أغنية", OS.get_system_dir(OS.SYSTEM_DIR_MUSIC), "", false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, MySongs.FILTERS, _take_picked)
	if error != OK:
		_say("مش عارفين نفتح الملفات على الجهاز ده")


func _take_picked(is_picked: bool, paths: PackedStringArray, _filter: int) -> void:
	if is_picked and paths:
		_add_song.call_deferred(paths[0])


func _add_song(path: String) -> void:
	var before := MySongs.paths()
	var problem := MySongs.add(path)
	_say(problem)
	if problem:
		return
	Sounds.radio.refresh()
	_fill_lists()
	for song in MySongs.paths():
		if song not in before:
			Sounds.radio.choose("%s/%s" % [Programme.NAMES[Programme.Kind.SONG], song.get_file()])


func _remove(song: Programme) -> void:
	var is_on := Sounds.radio.now() == song
	MySongs.remove(song.source)
	Sounds.radio.refresh()
	if is_on or Settings.radio_choice == song.id:
		# Back to what the café plays by itself.
		Settings.radio_choice = ""
		Sounds.radio.switch(Settings.has_radio)
	_fill_lists()


func _say(words: String) -> void:
	_message.text = words
	_message.visible = not words.is_empty()
