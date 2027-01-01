extends TestCase

const FOLDER := "user://test_packs"

var _server := FileServer.new()
var _store: PackStore
var _downloader: PackDownloader
## What is in the online list.
var _online: Array[Dictionary] = []


func _enter_tree() -> void:
	for file in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		DirAccess.remove_absolute(FOLDER.path_join(file))
	_store = PackStore.new(FOLDER)
	_downloader = PackDownloader.new(_store)
	add_child(_server)
	add_child(_downloader)
	_server.start()
	_downloader.sources = [_server.url()]


## Puts a pack with one place online. [param content] may spoil it.
func _publish(id: String, version: int, engine := 1, content := {"places": {}}) -> void:
	var info := {"id": id, "version": version, "title": id, "engine": engine, "needs": {"cairo": 1}}
	var parts := {"pack": info, "places": {id: {"name": id, "area": "x", "order": 50}}}.merged(content if content.places else {}, true)
	var path := FOLDER.path_join("make.zip")
	var zip := ZIPPacker.new()
	zip.open(path)
	for part: String in parts:
		_put(zip, part + ".json", JSON.stringify(parts[part]).to_utf8_buffer())
	for time in ["day", "night"]:
		_put(zip, "art/places/%s_%s.png" % [id, time], Image.create_empty(2, 2, false, Image.FORMAT_RGB8).save_png_to_buffer())
	zip.close()
	var bytes := FileAccess.get_file_as_bytes(path)
	_server.files["%s-%d.zip" % [id, version]] = bytes
	_online.append(info.merged({"size": bytes.size(), "sha256": FileAccess.get_sha256(path)}))
	_server.files["packs.json"] = JSON.stringify({"packs": _online}).to_utf8_buffer()
	DirAccess.remove_absolute(path)


func _put(zip: ZIPPacker, file: String, bytes: PackedByteArray) -> void:
	zip.start_file(file)
	zip.write_file(bytes)
	zip.close_file()


func _check() -> bool:
	_downloader.check()
	return await _downloader.rested


## Versions of downloaded packs on the device.
func _here() -> Array:
	var names := Array(DirAccess.get_files_at(FOLDER)).filter(func(name: String) -> bool:
		return name.ends_with(".zip") or name.ends_with(".part"))
	names.sort()
	return names


func test_downloads_what_is_missing() -> void:
	_publish("alex", 1)
	_publish("giza", 1)
	var arrived := []
	_downloader.arrived.connect(func(info: PackInfo) -> void: arrived.append(info.id))
	is_true(await _check(), "all went well")
	equal(arrived, ["alex", "giza"], "in the order of the list:")
	equal(_here(), ["alex-1.zip", "giza-1.zip"])
	_server.asked.clear()
	await _check()
	equal(_server.asked, PackedStringArray(["packs.json"]), "nothing is downloaded twice:")


func test_older_game_stays_on_the_last_pack_that_suits_it() -> void:
	_publish("alex", 1, 1)
	_publish("alex", 2, 1)
	_publish("alex", 3, 2)
	_downloader.engine_level = 1
	await _check()
	equal(_here(), ["alex-2.zip"], "engine 1:")
	is_true(not _server.asked.has("alex-3.zip"), "version 3 is not even downloaded")
	equal(versions(PackPicker.pick(_store.packs(), 1)).alex, 2)
	# Now the player updates the game.
	_downloader.engine_level = 2
	await _check()
	var picked := PackPicker.pick(_store.packs(), 2)
	equal(picked.alex.version, 3, "engine 2:")
	_store.remove_older_than(picked)
	equal(_here(), ["alex-3.zip"], "the old one is cleaned up:")


func test_a_pack_only_for_newer_games_is_reported() -> void:
	_publish("alex", 1)
	_publish("moon", 1, 9)
	is_true(await _check(), "that is not a failure")
	equal(_here(), ["alex-1.zip"])
	equal(_downloader.newer_needs_update.map(func(info: PackInfo) -> String: return info.id), ["moon"])


func test_without_internet_it_keeps_what_it_has_and_tries_again() -> void:
	_publish("alex", 1)
	await _check()
	_publish("alex", 2)
	_server.stop()
	is_true(not await _check(), "says it failed")
	equal(_here(), ["alex-1.zip"], "offline:")
	_downloader.retry_waits = [0.1]
	_downloader.check()
	await _downloader.rested
	_server.start(_server.port)
	is_true(await _downloader.rested, "the next try works by itself")
	is_true(_here().has("alex-2.zip"), "version 2 came")


func test_a_damaged_file_is_not_kept() -> void:
	_publish("alex", 1)
	var good := _server.files["alex-1.zip"]
	var bad := good.duplicate()
	bad[bad.size() / 2] ^= 255
	_server.files["alex-1.zip"] = bad
	is_true(not await _check(), "says it failed")
	equal(_here(), [])
	_server.files["alex-1.zip"] = good
	await _check()
	equal(_here(), ["alex-1.zip"], "a good copy is welcome later:")


func test_a_faulty_pack_falls_back_to_the_one_before() -> void:
	_publish("alex", 1)
	_publish("alex", 2, 1, {"places": {"alex": {"name": ""}}})
	await _check()
	equal(_here(), [])
	await _check()
	equal(_here(), ["alex-1.zip"])
	_server.asked.clear()
	await _check()
	is_true(not _server.asked.has("alex-2.zip"), "the faulty one is not fetched again")
	_downloader.engine_level += 1
	await _check()
	is_true(_server.asked.has("alex-2.zip"), "but a newer game gives it another chance")


func test_a_second_source_takes_over() -> void:
	_publish("alex", 1)
	_downloader.sources = ["http://127.0.0.1:9/", _server.url()]
	is_true(await _check(), "second one works")
	equal(_here(), ["alex-1.zip"])


func test_only_secure_addresses_are_used() -> void:
	is_true(PackDownloader.is_safe("https://example.com/packs"), "https")
	for address in ["http://example.com/packs", "ftp://example.com", "http://127.0.0.1.example.com/", "file:///etc"]:
		is_true(not PackDownloader.is_safe(address), address)


func test_junk_in_the_list_is_passed_over() -> void:
	_publish("alex", 1)
	_online.append_array([{"id": "../x", "version": 1, "title": "x"}, {"from": "the future"}])
	_publish("giza", 1)
	await _check()
	equal(_here(), ["alex-1.zip", "giza-1.zip"])
	_server.files["packs.json"] = "not json".to_utf8_buffer()
	is_true(not await _check(), "a broken list is a failure")


func test_a_download_that_hangs_is_given_up() -> void:
	_publish("alex", 1)
	_downloader.stall_limit = 0.4
	_server.stuck = ["alex-1.zip"]
	is_true(not await _check(), "says it failed")
	equal(_here().has("alex-1.zip"), false, "half a pack is not kept:")
	_server.stuck = []
	is_true(await _check(), "the next try is not blocked")
	equal(_here(), ["alex-1.zip"])


func test_a_pack_that_stopped_the_game_twice_is_refused() -> void:
	var info := pack("alex", 1)
	var path := FOLDER.path_join(info.file_name())
	for round in [1, 2]:
		is_true(not _store.is_refused(info, EngineInfo.LEVEL), "may be tried, round %d" % round)
		# The game ends in the middle of the trial, and starts again.
		FileAccess.open(path, FileAccess.WRITE).store_string("x")
		_store._start_trial(info.file_name())
		_store = PackStore.new(FOLDER)
		is_true(not FileAccess.file_exists(path), "is gone after round %d" % round)
	is_true(_store.is_refused(info, EngineInfo.LEVEL), "is not fetched a third time")


func test_a_small_file_that_unpacks_to_a_huge_one_is_not_opened() -> void:
	var path := FOLDER.path_join("bomb.zip")
	var zip := ZIPPacker.new()
	zip.open(path)
	var zeros := PackedByteArray()
	zeros.resize(PackFiles.MOST_BYTES / 2)
	for name in ["a", "b", "c"]:
		_put(zip, name, zeros)
	zip.close()
	is_true(FileAccess.get_file_as_bytes(path).size() < 1 << 20, "it is small on the disk")
	is_true(PackFiles.open(path) == null, "but stays closed")
	is_true(ZipSize.is_within(path, PackFiles.MOST_BYTES * 2), "and would be fine with more room")
	FileAccess.open(path, FileAccess.WRITE).store_string("not a zip, but longer than the end of one")
	is_true(not ZipSize.is_within(path, PackFiles.MOST_BYTES), "junk")


func test_a_zip_with_two_tables_of_contents_is_not_opened() -> void:
	# The first table lies about the size. The zip reader would use the second one.
	var path := FOLDER.path_join("two.zip")
	var zip := ZIPPacker.new()
	zip.open(path)
	_put(zip, "a", "a".repeat(5000).to_utf8_buffer())
	zip.close()
	var bytes := FileAccess.get_file_as_bytes(path)
	is_true(ZipSize.is_within(path, 5000), "a sound one")
	is_true(not ZipSize.is_within(path, 4999), "is measured")
	var end := bytes.size() - ZipSize.END_LENGTH
	var table_start := bytes.decode_u32(end + 16)
	var table := bytes.slice(table_start, end)
	var lie := table.duplicate()
	lie.encode_u32(24, 1)
	var end_record := bytes.slice(end)
	end_record.encode_u32(16, 0)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(lie + bytes.slice(0, table_start) + table + end_record)
	file.close()
	is_true(not ZipSize.is_within(path, 1 << 20), "the lie is noticed")


func test_a_file_that_is_never_right_is_left_alone() -> void:
	_publish("alex", 1)
	_server.files["alex-1.zip"] = "something else".to_utf8_buffer()
	for i in PackDownloader.MOST_MISFITS:
		is_true(not await _check(), "wrong again")
	_server.asked.clear()
	await _check()
	is_true(not _server.asked.has("alex-1.zip"), "no more data is wasted on it")


func test_the_game_knows_where_its_packs_are() -> void:
	var sources: PackedStringArray = ProjectSettings.get_setting(Content.SOURCES_SETTING)
	is_true(not sources.is_empty(), "at least one source")
	for source in sources:
		is_true(source.begins_with("https://"), source)


func test_tests_and_tools_download_nothing() -> void:
	# Every look at the list ends by setting the timer for the next one.
	is_true(not Content.downloader._is_busy and Content.downloader._timer.is_stopped(), "it never looked")
