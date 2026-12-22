extends SceneTree

class ErrorLog extends Logger:
	var errors: int = 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors += 1


const Suite := preload("res://tests/test_suite.gd")
const SUITES: Array[Script] = [
	preload("res://tests/test_grid.gd"),
	preload("res://tests/test_combat.gd"),
	preload("res://tests/test_battle.gd"),
	preload("res://tests/test_ai.gd"),
	preload("res://tests/test_chapter.gd"),
	preload("res://tests/test_prototype.gd"),
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# A GDScript error in a nested call can otherwise return to the test and
	# let the process exit 0. Count engine/script errors as test failures.
	var log_errors: ErrorLog = ErrorLog.new()
	OS.add_logger(log_errors)
	var failures: int = 0
	var cases: int = 0
	var checks: int = 0
	for script: Script in SUITES:
		var suite: Suite = script.new()
		print(script.resource_path)
		for method: Dictionary in script.get_script_method_list():
			var test: String = method.name
			if not test.begins_with("test_"):
				continue
			cases += 1
			var count: int = suite.checks
			var failed: int = suite.failures
			var completed: Variant = await suite.call(test)
			if completed != true or suite.checks == count:
				suite.failures += 1
				printerr("    Incomplete case or no assertions: ", test)
			print("  ", "PASS" if suite.failures == failed else "FAIL", "  ", test)
		checks += suite.checks
		failures += suite.failures
	OS.remove_logger(log_errors)
	failures += log_errors.errors
	print("TOTAL  %d cases  %d checks  %d failures" % [cases, checks, failures])
	quit(0 if failures == 0 and cases > 0 else 1)
