extends TestCase
## The radio: what it can be tuned to, what the player brings along, and live stations.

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


func _wait_for(what: Callable, seconds := 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not what.call():
		await get_tree().process_frame
	return what.call()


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
	is_true(await _wait_for(func() -> bool:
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


func _station(answer: Callable) -> Array:
	var server := FileServer.new()
	add_child(server)
	server.start()
	var sound := FileAccess.get_file_as_bytes(SWEEP).slice(200)
	server.files["live"] = sound + sound + sound
	server.notes["live"] = "Content-Type: audio/mpeg\r\n"
	answer.call(server)
	var live := LiveRadio.new()
	live.is_heard = true
	add_child(live)
	return [server, live]


func test_a_station_plays_wherever_it_has_moved() -> void:
	for is_endless in [false, true]:
		var made := _station(func(server: FileServer) -> void:
			server.files["old"] = PackedByteArray()
			server.notes["old"] = "Location: %slive\r\n" % server.url()
			if is_endless:
				server.endless.append("live"))
		var live: LiveRadio = made[1]
		live.tune(made[0].url() + "old")
		equal(live.state, LiveRadio.State.CALLING)
		is_true(await _wait_for(func() -> bool: return live.state == LiveRadio.State.PLAYING), "it plays, endless: %s" % is_endless)
		equal(live.stream.mix_rate, 44100.0)
		live.hang_up()
		equal([live.state, live.playing], [LiveRadio.State.OFF, false])


func test_a_station_may_move_within_its_house() -> void:
	var made := _station(func(server: FileServer) -> void:
		server.files["old"] = PackedByteArray()
		server.notes["old"] = "Location: /live\r\n")
	made[1].tune(made[0].url() + "old")
	is_true(await _wait_for(func() -> bool: return made[1].state == LiveRadio.State.PLAYING), "it plays")


func test_a_station_that_sends_too_much_has_to_wait() -> void:
	var made := _station(func(server: FileServer) -> void:
		for i in 7:
			server.files["live"] += server.files["live"])
	var live: LiveRadio = made[1]
	live.tune(made[0].url() + "live")
	is_true(await _wait_for(func() -> bool: return live._seconds_here() > LiveRadio.MOST), "it fills up")
	var most := 0.0
	for i in 60:
		await get_tree().process_frame
		most = maxf(most, live._seconds_here() + live._frames.waiting())
	is_true(most < LiveRadio.MOST * 2.5, "and then it is enough, %d seconds" % most)


func test_a_station_with_nothing_to_hear_is_lost() -> void:
	var made := _station(func(_server: FileServer) -> void: pass)
	var live: LiveRadio = made[1]
	live.set_process(false)
	live.tune(made[0].url() + "live")
	live._process(0.1)
	live._calling = LiveRadio.LONGEST_CALL
	live._listen(0.1)
	equal(live.state, LiveRadio.State.LOST)


func test_what_is_in_the_speaker_is_heard_to_the_end() -> void:
	var made := _station(func(_server: FileServer) -> void: pass)
	var live: LiveRadio = made[1]
	live.tune(made[0].url() + "live")
	await _wait_for(func() -> bool: return live.state == LiveRadio.State.PLAYING)
	live._call = null
	live._wait = 99.0
	live._at = live._sound.size()
	live._speak()
	is_true(live._is_speaking, "there is still something in it")


func test_a_radio_nobody_can_hear_uses_no_data() -> void:
	Sounds.radio.choose("tape/radio_1")
	Sounds.go_to("map")
	Sounds._levels.radio = 0.0
	Sounds._set_level("radio")
	is_true(Sounds.radio.live.is_heard, "it is on")
	Settings.radio_volume = 0.0
	Sounds._set_level("radio")
	is_true(not Sounds.radio.live.is_heard, "turned down")
	Settings.radio_volume = Settings.RADIO_VOLUME
	Settings.turn("music", false)
	Sounds._set_level("radio")
	is_true(not Sounds.radio.live.is_heard, "no music")
	Settings.turn("music", true)


func test_a_station_that_does_not_answer_is_called_again() -> void:
	var made := _station(func(server: FileServer) -> void: server.notes["page"] = "Content-Type: text/html\r\n")
	var live: LiveRadio = made[1]
	made[0].files["page"] = "log in".to_utf8_buffer()
	for path: String in ["nowhere", "page"]:
		live.hang_up()
		live.tune(made[0].url() + path)
		is_true(await _wait_for(func() -> bool: return live.state == LiveRadio.State.LOST), path)
	var asked: int = made[0].asked.size()
	is_true(await _wait_for(func() -> bool: return made[0].asked.size() > asked), "it calls again")


func test_a_silent_station_costs_nothing() -> void:
	var made := _station(func(_server: FileServer) -> void: pass)
	var live: LiveRadio = made[1]
	live.tune(made[0].url() + "live")
	await _wait_for(func() -> bool: return live.state == LiveRadio.State.PLAYING)
	live.is_heard = false
	live._process(LiveRadio.UNHEARD + 1.0)
	is_true(live._call == null and not live.playing, "it hangs up")
	live._process(1.0)
	is_true(live._call == null, "and does not call")
	live.is_heard = true
	live._process(0.1)
	is_true(live._call != null, "until somebody listens")


func test_only_safe_addresses_are_called() -> void:
	for address: String in ["http://station.invalid/live", "ftp://example.com", "", "https://"]:
		var call := StationCall.new(address)
		equal(call.problem.is_empty(), address.begins_with("http://"), address)
		if call.problem.is_empty():
			call._client.close()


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
