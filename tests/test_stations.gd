extends TestCase
## Live stations: calling them, hearing them, and hanging up.

const SWEEP := "res://tests/data/sweep.mp3"


func _enter_tree() -> void:
	Settings._file = "user://test_stations.json"
	Settings.radio_volume = Settings.RADIO_VOLUME


func _exit_tree() -> void:
	Settings.radio_choice = ""
	Sounds.radio.refresh()
	Sounds.go_to("map")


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
		is_true(await wait_for(func() -> bool: return live.state == LiveRadio.State.PLAYING), "it plays, endless: %s" % is_endless)
		equal(live.stream.mix_rate, 44100.0)
		live.hang_up()
		equal([live.state, live.playing], [LiveRadio.State.OFF, false])


func test_a_station_may_move_within_its_house() -> void:
	var made := _station(func(server: FileServer) -> void:
		server.files["old"] = PackedByteArray()
		server.notes["old"] = "Location: /live\r\n")
	made[1].tune(made[0].url() + "old")
	is_true(await wait_for(func() -> bool: return made[1].state == LiveRadio.State.PLAYING), "it plays")


func test_a_station_that_sends_too_much_has_to_wait() -> void:
	var made := _station(func(server: FileServer) -> void:
		for i in 7:
			server.files["live"] += server.files["live"])
	var live: LiveRadio = made[1]
	live.tune(made[0].url() + "live")
	is_true(await wait_for(func() -> bool: return live._seconds_here() > LiveRadio.MOST), "it fills up")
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
	await wait_for(func() -> bool: return live.state == LiveRadio.State.PLAYING)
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
		is_true(await wait_for(func() -> bool: return live.state == LiveRadio.State.LOST), path)
	var asked: int = made[0].asked.size()
	is_true(await wait_for(func() -> bool: return made[0].asked.size() > asked), "it calls again")


func test_a_silent_station_costs_nothing() -> void:
	var made := _station(func(_server: FileServer) -> void: pass)
	var live: LiveRadio = made[1]
	live.tune(made[0].url() + "live")
	await wait_for(func() -> bool: return live.state == LiveRadio.State.PLAYING)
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
