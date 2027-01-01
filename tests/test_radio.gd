extends TestCase
## The radio: what it can be tuned to, what the player brings along, and its screen.

const SWEEP := "res://tests/data/sweep.mp3"
const HALF := "res://tests/data/half.mp3"

var _radio: Radio


func _enter_tree() -> void:
	Settings._file = "user://test_radio.json"
	Settings.has_radio = true
	Settings.radio_choice = ""
	Settings.radio_volume = Settings.RADIO_VOLUME
	MySongs.folder = "user://test_songs"
	for song in MySongs.paths():
		MySongs.remove(song)
	_radio = Radio.new()
	add_child(_radio)
	_radio.set_process(false)


func _exit_tree() -> void:
	MySongs.folder = "user://songs"
	Settings.radio_choice = ""
	Sounds.radio.refresh()
	Sounds.go_to("map")


func _first(kind: Programme.Kind) -> Programme:
	return _radio.programmes().filter(func(programme: Programme) -> bool: return programme.kind == kind)[0]


func test_it_has_tapes_and_stations() -> void:
	for name in Programme.TAPES:
		is_true(name in Sounds.RADIO, "%s is a recording of the café" % name)
	equal(Programme.TAPES.size(), Sounds.RADIO.size())
	var ids: Dictionary[String, bool] = {}
	var last := -1.0
	for programme in _radio.programmes():
		ids[programme.id] = true
		is_true(programme.on_dial > 0.0 and programme.on_dial < 1.0 and programme.title, programme.id)
		if programme.kind == Programme.Kind.STATION:
			is_true(programme.on_dial > last, "each has a place of its own on the dial")
			last = programme.on_dial
	equal(ids.size(), _radio.programmes().size(), "every name only once:")


func test_without_a_choice_it_belongs_to_the_cafe() -> void:
	_radio.open(["radio_1"], Vector2.ONE)
	is_true(not _radio.is_everywhere(), "nothing at home")
	_radio._process(0.1)
	equal(_radio.now().title, Programme.TAPES.radio_1)
	equal(_radio.status(), "شغّال")


func test_a_tape_is_followed_by_the_next_one() -> void:
	var tapes := _radio.programmes().filter(func(programme: Programme) -> bool: return programme.kind == Programme.Kind.TAPE)
	_radio.choose(tapes[-2].id)
	is_true(_radio.is_everywhere(), "what the player chose is heard at home too")
	_radio._process(0.1)
	equal(_radio.now().id, tapes[-2].id)
	_radio.stop()
	_radio.finished.emit()
	_radio._process(Radio.REST_OF_CHOSEN.y + 0.1)
	equal(_radio.now().id, tapes[-1].id)
	_radio.open(["radio_1"], Vector2.ONE)
	equal(_radio.now().id, tapes[-1].id, "the café opens, and it goes on:")


func test_the_keys_go_round() -> void:
	var all := _radio.programmes()
	_radio.choose(all[0].id)
	_radio.turn(-1)
	equal(Settings.radio_choice, all[-1].id)
	_radio.turn(1)
	equal(Settings.radio_choice, all[0].id)
	_radio.switch(false)
	is_true(not _radio.is_everywhere() and _radio.playing_now() == null, "silent")
	equal(_radio.status(), "مقفول")


func test_a_big_night_has_its_own_song() -> void:
	_radio.choose(_first(Programme.Kind.TAPE).id)
	_radio.open_party(null, Vector2.ONE)
	is_true(not _radio.is_everywhere() and _radio.playing_now() == null, "no radio")
	_radio.end_party()
	is_true(_radio.is_everywhere() and _radio.playing_now() != null, "and then it is back")


func test_the_choice_survives_a_restart() -> void:
	_radio.choose("tape/radio_2")
	Settings.radio_volume = 0.25
	Settings.save()
	Settings.radio_choice = ""
	Settings.radio_volume = 1.0
	Settings.restore()
	equal([Settings.radio_choice, Settings.radio_volume, Settings.has_radio], ["tape/radio_2", 0.25, true])


func test_turning_it_on_turns_on_the_music() -> void:
	Settings.turn("music", false)
	_radio.choose("tape/radio_1")
	is_true(Settings.is_on("music"), "whoever turns on the radio wants to hear it")


func test_it_is_heard_instead_of_the_theme() -> void:
	Sounds.radio.choose("tape/radio_1")
	for place: String in ["map", "street", "card"]:
		Sounds.go_to(place)
		equal(Sounds._level_here("theme"), Sounds.SILENT, place)
		is_true(Sounds._level_here("radio") > Sounds.SILENT and Sounds.radio.is_processing(), "the radio, " + place)
	Sounds.go_to("story")
	equal(Sounds._level_here("radio"), Sounds.SILENT, "nobody talks against it in a story:")
	Sounds.radio.switch(false)
	Sounds.go_to("map")
	equal(Sounds._level_here("theme"), 0.0)


func test_songs_of_the_player() -> void:
	equal(MySongs.add(SWEEP), "")
	equal(MySongs.add(SWEEP), "")
	equal(MySongs.paths().map(MySongs.title), ["نغمة", "نغمة 2"], "the name that is written in the file:")
	equal(MySongs.add(HALF), "")
	is_true(MySongs.paths().has("user://test_songs/half.mp3"), "or the name of the file")
	_radio.refresh()
	_radio.choose("song/half.mp3")
	_radio._process(0.1)
	is_true(await wait_for(func() -> bool:
		_radio._process(0.1)
		return _radio.stream is AudioStreamMP3), "it plays")
	equal(_radio.now().title, "half")
	MySongs.remove("user://test_songs/half.mp3")
	equal(MySongs.paths().size(), 2)


func test_what_is_no_song_is_refused() -> void:
	expects_errors = true
	var file := "user://no_song.mp3"
	for bytes: PackedByteArray in ["hello".to_utf8_buffer(), PackedByteArray(), PackedByteArray([0xFF, 0xFB, 1, 2, 3]),
			"OggS1234".to_utf8_buffer(), "RIFF1234".to_utf8_buffer()]:
		var writer := FileAccess.open(file, FileAccess.WRITE)
		writer.store_buffer(bytes)
		writer.close()
		is_true(not MySongs.add(file).is_empty(), str(bytes.slice(0, 6)))
	is_true(not MySongs.add("user://nowhere.mp3").is_empty(), "not there")
	equal(MySongs.paths().size(), 0)


func test_a_name_is_safe_for_a_file() -> void:
	for pair: Array in [["../../a:b?.mp3", "b_"], ["..hidden.mp3", "hidden"], ["content://x/document/primary%3AMusic%2Fsong.mp3", "song"],
			["content://x/document/audio%3A1234", "أغنية 1"]]:
		equal(MySongs._name_for(pair[0], []), pair[1], pair[0])


func test_a_damaged_title_is_no_title() -> void:
	var song := FileAccess.get_file_as_bytes(SWEEP)
	equal(Id3.title(song), "نغمة")
	for length in [0, 5, 11, 20, 24]:
		equal(Id3.title(song.slice(0, length)), "", "cut after %d:" % length)
	song[13] = 255
	equal(Id3.title(song), "", "an unknown frame that is too long:")


func test_pieces_sound_like_the_whole() -> void:
	for file: String in [SWEEP, HALF]:
		var bytes := FileAccess.get_file_as_bytes(file)
		var whole := Mp3Frames.Piece.new()
		whole.bytes = bytes
		whole.rate = 44100 if file == SWEEP else 22050
		whole.samples = 1 << 30
		var all := whole.decode()
		var frames := Mp3Frames.new()
		var joined: PackedVector2Array = []
		for at in range(0, bytes.size(), 700):
			frames.add(bytes.slice(at, at + 700))
			var piece := frames.take()
			if piece:
				equal(piece.rate, whole.rate, file)
				var sound := piece.decode()
				equal(sound.size(), piece.samples, "every sample is there:")
				joined.append_array(sound)
		is_true(joined.size() > whole.rate, "more than a second of " + file)
		is_true(not frames.is_rubbish, "it is mp3")
		var worst := 0.0
		for i in joined.size():
			worst = maxf(worst, joined[i].distance_to(all[i]))
		is_true(worst < 0.001, "the joints of %s are off by %s" % [file, worst])


func test_something_else_is_no_mp3() -> void:
	var frames := Mp3Frames.new()
	var page := "<html>please log in</html>".repeat(3000).to_utf8_buffer()
	frames.add(page)
	is_true(frames.is_rubbish and frames.take() == null, "a page of the hotel")


func test_tapes_help_out_for_a_lost_station() -> void:
	_radio.open(["radio_3"], Vector2.ONE)
	_radio.choose(_first(Programme.Kind.STATION).id)
	equal(_radio.playing_now(), null)
	_radio.live.state = LiveRadio.State.LOST
	_radio._process(0.1)
	equal(_radio.now().title, Programme.TAPES.radio_3)
	_radio.live.state = LiveRadio.State.PLAYING
	equal(_radio.now().id, _first(Programme.Kind.STATION).id)
	equal(_radio.playing_now(), null, "and stop when it is back:")


func test_the_screen_shows_what_is_on() -> void:
	var screen: RadioScreen = load("res://game/radio/radio_screen.tscn").instantiate()
	add_child(screen)
	var id := "tape/radio_2"
	screen._buttons[id].pressed.emit()
	equal(screen._buttons[id].theme_type_variation, &"PickedKey")
	equal(screen.get_node("%Name").text, Programme.TAPES.radio_2)
	screen.get_node("%After").pressed.emit()
	equal(screen.get_node("%Name").text, Programme.TAPES.radio_3)
	screen.get_node("%Power").pressed.emit()
	equal([screen.get_node("%Power").text, screen._view.radio.is_on], ["شغّل", false])
	screen.get_node("%Volume").value = 0.3
	equal(Settings.radio_volume, 0.3)
	screen._add_song(SWEEP)
	equal(Settings.radio_choice, "song/نغمة.mp3", "a new song plays at once:")
	screen._remove(Sounds.radio.chosen())
	equal([Settings.radio_choice, MySongs.paths().size()], ["", 0])
	screen._add_song("user://nowhere.mp3")
	is_true(screen._message.visible, "and says what is wrong")
