extends TestCase


func _exists(sound: String) -> bool:
	return ResourceLoader.exists(Sounds.FOLDER % sound)


func test_every_event_has_a_sound_and_somebody_to_talk_about_it() -> void:
	for feature: String in EngineInfo.FEATURES:
		if feature.begins_with("event."):
			is_true(ShiftSounds.EVENTS.has(feature.trim_prefix("event.")), feature)
	for table: Dictionary[String, Array] in [ShiftSounds.EVENTS, ShiftSounds.SOLVED, ShiftSounds.MISSED]:
		for kind in table:
			is_true(_exists(table[kind][0]), "sound of " + kind)
			is_true(table[kind][1] == "" or not Content.sayings(table[kind][1], table[kind][2]).is_empty(), "words for " + kind)


## Every name given to Sounds.play or Sounds.hold anywhere in the game.
func test_every_sound_the_game_asks_for_exists() -> void:
	var asks := RegEx.create_from_string("Sounds\\.(?:play|hold)(?:\\.bind)?\\(\"(\\w+)\"(?: if [^,)]+ else \"(\\w+)\")?")
	var names: Dictionary[String, bool] = {"tap": true, "paper": true}
	for folder: String in ["res://game", "res://game/panels", "res://ui"]:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				for found in asks.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
					names[found.get_string(1)] = true
					if found.get_string(2):
						names[found.get_string(2)] = true
	is_true(names.size() > 12, "the search finds them, not just %d" % names.size())
	for sound: String in names.keys() + Array(Sounds.THEME + Sounds.RADIO + Sounds.PARTY) + ["murmur_day", "murmur_night"]:
		is_true(_exists(sound), sound)


## Whoever can come in Cairo says something at every moment of their visit.
func test_the_people_of_cairo_have_a_voice() -> void:
	for who in ["miser", "hurry", "regular", "dither", "guest", "dj", "seller", "groom", "n1", "n2", "n3", "n4", "n5", "n6", "amthal"]:
		for moment in ["ask", "ok", "bad", "again", "wait", "tip"]:
			is_true(not Content.sayings(who, moment).is_empty(), "%s: %s" % [who, moment])
	for who_and_moment in ["boss start", "boss ready", "boss perfect", "boss pour", "boss rush", "boss win", "boss lose",
			"coal intro", "waiter combo", "waiter givem", "waiter givef", "waiter order_tea", "waiter order_shisha",
			"waiter fast", "waiter calm", "waiter big", "guest hi"]:
		is_true(not Content.sayings(who_and_moment.get_slice(" ", 0), who_and_moment.get_slice(" ", 1)).is_empty(), who_and_moment)
	equal(Content.sayings("boss", "nothing").size(), 0)


func test_a_button_is_heard_even_if_it_moves() -> void:
	var button := Button.new()
	add_child(button)
	remove_child(button)
	add_child(button)
	equal(button.pressed.get_connections().size(), 1, "sounds of one press:")
	button.pressed.emit()
	is_true(Sounds._players.any(func(player: AudioStreamPlayer) -> bool: return player.stream != null), "something plays")


func test_many_sounds_at_once_need_no_more_players() -> void:
	var before := Sounds.get_child_count()
	for i in Sounds.PLAYERS * 3:
		Sounds.play("tap")
	equal(Sounds.get_child_count(), before, "players:")


func test_the_same_sound_needs_a_moment() -> void:
	Sounds._clock += 1.0
	var before: int = Sounds._next
	Sounds.play("coins")
	Sounds.play("coins")
	equal(Sounds._next, (before + 1) % Sounds.PLAYERS, "only one of them:")
	Sounds._clock += 1.0
	Sounds.play("coins")
	equal(Sounds._next, (before + 2) % Sounds.PLAYERS, "a second later:")


func _hear(place: String, seconds := 2.0) -> void:
	Sounds.go_to(place)
	for i in int(seconds / 0.05):
		Sounds._process(0.05)


func test_each_place_has_its_music() -> void:
	Sounds.open_cafe(true, false)
	_hear("map")
	Sounds._theme._process(1.0)
	is_true(Sounds._theme.stream != null and Sounds._theme.is_processing(), "the theme plays")
	equal([Sounds._levels.theme, Sounds._levels.radio, Sounds._levels.murmur], [0.0, Sounds.SILENT, Sounds.SILENT], "map:")
	_hear("shift")
	Sounds.radio._process(1.0)
	is_true(Sounds.radio.stream != null and Sounds.radio.is_processing(), "the radio plays")
	equal([Sounds._levels.theme, Sounds._levels.radio, Sounds._levels.murmur], [Sounds.SILENT, 0.0, 0.0], "café:")
	is_true(Sounds._theme.stream_paused and not Sounds.radio.stream_paused, "the theme waits")
	for place in ["map", "story"]:
		_hear(place)
		is_true(not Sounds.radio.is_processing(), "no new song in the closed café: " + place)
	is_true(not Sounds._theme.is_processing(), "and none of the map in a story")
	_hear("map")


func test_a_held_sound_can_be_heard_until_it_is_let_go() -> void:
	Sounds.hold("pour")
	equal(Sounds._held.volume_db, 0.0, "as loud as it was made:")
	is_true(Sounds._held.stream.loop, "again and again")
	Sounds.let_go()
	is_true(not Sounds._held.playing, "and it stops")


func test_recordings_are_looked_up_once() -> void:
	is_true(is_same(Content.sayings("boss", "win"), Content.sayings("boss", "win")), "found")
	is_true(is_same(Content.sayings("boss", "nothing"), Content.sayings("boss", "nothing")), "not there")


func test_the_radio_needs_power() -> void:
	Sounds.open_cafe(true, false)
	_hear("shift")
	Sounds.has_power = false
	Sounds._process(0.01)
	equal(Sounds._levels.radio, Sounds.SILENT, "at once:")
	equal(Sounds._levels.murmur, 0.0, "people go on talking:")
	Sounds.has_power = true
	_hear("shift")
	equal(Sounds._levels.radio, 0.0, "and back:")
	_hear("map")


func test_everything_steps_aside_for_a_voice() -> void:
	Sounds.open_cafe(false, false)
	_hear("shift")
	Sounds.speech._now = Speech.Line.new()
	Sounds.speech._left = 100.0
	for i in 20:
		Sounds._process(0.05)
	equal(Sounds.radio.volume_db, Sounds.ASIDE.radio, "the radio:")
	Sounds.speech._left = 0.0
	Sounds.speech._now = null
	Sounds._process(0.1)
	is_true(Sounds.radio.volume_db < 0.0, "it comes back slowly")
	_hear("map")


func test_nothing_plays_before_the_game_asks() -> void:
	var sounds: Node = load("res://game/sounds.gd").new()
	add_child(sounds)
	sounds.radio.refresh()
	is_true(not sounds._theme.is_processing() and not sounds.radio.is_processing(), "tools stay silent")
	sounds.go_to("map")
	is_true(sounds._theme.is_processing(), "the game does not")
	sounds.go_to("")


func test_a_playlist_rests_between_songs() -> void:
	var list := Playlist.new()
	add_child(list)
	list.set_process(false)
	list.tune(PackedStringArray(["tap", "coins"]), Vector2(5, 5))
	list._process(0.1)
	var first := list._at
	is_true(list.stream != null, "a song")
	list.stop()
	list.finished.emit()
	list._process(4.0)
	equal(list._at, first, "not yet:")
	list._process(1.1)
	is_true(list._at != first, "the other one")


func test_the_drum_makes_no_second_sound() -> void:
	for path: String in ["drum_panel.tscn::%Drum", "pour_panel.tscn::%Pour"]:
		var panel: Control = load("res://game/panels/" + path.get_slice("::", 0)).instantiate()
		if panel is PourPanel:
			panel.drink = "tea"
		add_child(panel)
		var button: BaseButton = panel.get_node(path.get_slice("::", 1))
		equal(button.pressed.get_connections().size(), 0, path)
