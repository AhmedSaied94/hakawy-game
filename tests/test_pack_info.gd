extends TestCase


func test_reads_whole_numbers_out_of_json() -> void:
	var info := PackInfo.from_json(JSON.parse_string('{"id": "alex", "version": 2, "title": "إسكندرية", "engine": 3, "needs": {"cairo": 1}}'))
	equal(info.version, 2)
	equal(info.engine, 3)
	equal(info.needs.cairo, 1)
	equal(info.file_name(), "alex-2.zip")


func test_turns_away_what_is_not_a_pack() -> void:
	var good := {"id": "alex", "version": 1, "title": "x"}
	is_true(PackInfo.from_json(good) != null, "the plain one is fine")
	for change: Dictionary in [
		{"id": "../../evil"}, {"id": "a/b"}, {"id": "Alex"}, {"id": ""}, {"id": 5}, {"version": 0}, {"version": 1.5}, {"version": "1"},
		{"title": ""}, {"engine": 0}, {"needs": []}, {"needs": {"../x": 1}}, {"needs": {"cairo": 0}}, {"size": -1}, {"size": 1e12},
	]:
		is_true(PackInfo.from_json(good.merged(change, true)) == null, "should refuse " + str(change))
	for junk: Variant in [null, 5, "text", []]:
		is_true(PackInfo.from_json(junk) == null, "should refuse " + str(junk))
