extends SceneTree
## 単独ランナー。テスト中のエンジンエラー、途中終了、空ケースも失敗に含める。

class ErrorLog extends Logger:
	var errors: int = 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var log_errors := ErrorLog.new()
	OS.add_logger(log_errors)
	var script: Script = load("res://tests/test_campaign.gd")
	var cases: int = 0
	var failures: int = 0
	var checks: int = 0
	if script and script.can_instantiate() and log_errors.errors == 0:
		var suite: RefCounted = script.new()
		for method: Dictionary in script.get_script_method_list():
			var test: String = method.name
			if not test.begins_with("test_"):
				continue
			cases += 1
			var before: int = suite.get("checks")
			var failed: int = suite.get("failures") + log_errors.errors
			var complete: Variant = suite.call(test)
			var ok: bool = complete == true and suite.get("checks") > before
			if not ok:
				failures += 1
				printerr("Incomplete or empty case: ", test)
			ok = ok and failed == suite.get("failures") + log_errors.errors
			print("  ", "PASS" if ok else "FAIL", "  ", test)
		failures += suite.get("failures")
		checks = suite.get("checks")
	OS.remove_logger(log_errors)
	if cases == 0:
		failures += 1
	print("TOTAL  %d cases  %d checks  %d failures  %d errors" % [cases, checks, failures, log_errors.errors])
	quit(0 if failures + log_errors.errors == 0 else 1)
