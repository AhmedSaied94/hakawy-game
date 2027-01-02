extends SceneTree
## Runs every test_* function in the test_*.gd files here:
##   godot --headless --path . --script tests/run.gd
## Add names to run only those files:  ... --script tests/run.gd -- test_shift


## Hears about errors, which would otherwise end a test quietly and count as a pass.
class ErrorCatcher extends Logger:
	var errors: PackedStringArray = []

	func _log_error(_function: String, file: String, line: int, code: String, reason: String, _notify: bool, type: int,
			_traces: Array[ScriptBacktrace]) -> void:
		if type != ERROR_TYPE_WARNING:
			errors.append("%s:%d %s" % [file, line, reason if reason else code])


var _catcher := ErrorCatcher.new()


func _initialize() -> void:
	OS.add_logger(_catcher)
	_run()


func _run() -> void:
	await process_frame
	var only := OS.get_cmdline_user_args()
	var count := 0
	var failures := 0
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or file == "test_case.gd" or file.get_extension() != "gd" or (only and file.get_basename() not in only):
			continue
		var script: GDScript = load("res://tests/" + file)
		for method in script.get_script_method_list():
			if not method.name.begins_with("test_"):
				continue
			var test: TestCase = script.new()
			# What goes wrong while the test gets ready counts too.
			_catcher.errors.clear()
			root.add_child(test)
			await test.call(method.name)
			if not test.expects_errors:
				test.problems.append_array(_catcher.errors)
			count += 1
			for problem in test.problems:
				failures += 1
				printerr("FAIL %s.%s: %s" % [file.get_basename(), method.name, problem])
			# The test may still be inside a signal of one of its own nodes.
			await process_frame
			test.free()
	print("%d tests, %d failures" % [count, failures])
	quit(mini(failures, 1))
